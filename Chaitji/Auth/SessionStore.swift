import SwiftUI
import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import FirebaseFunctions
import GoogleSignIn
import KakaoSDKUser
import KakaoSDKAuth

/// 로그인 상태 관리. 안드로이드 LoginActivity 와 같은 방식:
/// 이메일 · 구글 · 애플(Firebase OAuth) · 카카오/네이버(서버 함수 → 커스텀 토큰)
@MainActor
final class SessionStore: NSObject, ObservableObject {
    @Published var user: FirebaseAuth.User?
    @Published var showLogin = false
    @Published var busy = false
    @Published var error: String?

    private let functions = Functions.functions(region: "asia-northeast3")
    private var listener: AuthStateDidChangeListenerHandle?
    private var appleNonce: String?

    override init() {
        super.init()
        user = Auth.auth().currentUser
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in self?.user = user }
        }
    }

    var isLoggedIn: Bool { user != nil }

    func requireLogin() -> Bool {
        if isLoggedIn { return true }
        showLogin = true
        return false
    }

    // MARK: 이메일
    func signInEmail(_ email: String, _ password: String) async {
        await run { _ = try await Auth.auth().signIn(withEmail: email, password: password) }
    }

    func createEmail(_ email: String, _ password: String) async {
        await run { _ = try await Auth.auth().createUser(withEmail: email, password: password) }
    }

    // MARK: 구글
    func signInGoogle() async {
        await run {
            guard let clientID = FirebaseApp.app()?.options.clientID,
                  let root = UIApplication.shared.topViewController else { throw LoginError.message("구글 로그인 설정을 확인해주세요.") }
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: root)
            guard let idToken = result.user.idToken?.tokenString else { throw LoginError.message("구글 토큰을 가져오지 못했습니다.") }
            let credential = GoogleAuthProvider.credential(withIDToken: idToken,
                                                           accessToken: result.user.accessToken.tokenString)
            _ = try await Auth.auth().signIn(with: credential)
        }
    }

    // MARK: 애플 (App Store 심사 4.8 필수)
    func prepareApple(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        appleNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func finishApple(_ result: Result<ASAuthorization, Error>) async {
        await run {
            let auth = try result.get()
            guard let apple = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = apple.identityToken,
                  let token = String(data: tokenData, encoding: .utf8),
                  let nonce = self.appleNonce else { throw LoginError.message("애플 로그인 정보를 확인하지 못했습니다.") }
            let credential = OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: apple.fullName)
            _ = try await Auth.auth().signIn(with: credential)
        }
    }

    // MARK: 카카오 → kakaoFirebaseLogin
    func signInKakao() async {
        await run {
            let token: OAuthToken = try await withCheckedThrowingContinuation { cont in
                let done: (OAuthToken?, Error?) -> Void = { token, error in
                    if let token { cont.resume(returning: token) }
                    else { cont.resume(throwing: error ?? LoginError.cancelled) }
                }
                if UserApi.isKakaoTalkLoginAvailable() { UserApi.shared.loginWithKakaoTalk(completion: done) }
                else { UserApi.shared.loginWithKakaoAccount(completion: done) }
            }
            try await self.exchange("kakaoFirebaseLogin", token.accessToken)
        }
    }

    // MARK: 네이버 → naverFirebaseLogin
    func signInNaver() async {
        await run {
            let accessToken = try await NaverLogin.shared.login()
            try await self.exchange("naverFirebaseLogin", accessToken)
        }
    }

    private func exchange(_ function: String, _ accessToken: String) async throws {
        let result = try await functions.httpsCallable(function).call(["accessToken": accessToken])
        guard let token = (result.data as? [String: Any])?["customToken"] as? String, !token.isEmpty else {
            throw LoginError.message("로그인 정보를 Firebase에 연결하지 못했습니다.")
        }
        _ = try await Auth.auth().signIn(withCustomToken: token)
    }

    // MARK: 로그아웃 / 탈퇴 (App Store 5.1.1(v) 필수)
    func signOut() {
        PushCenter.shared.onLogout()
        try? Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
        UserApi.shared.logout { _ in }
    }

    func deleteAccount() async {
        await run {
            try await MyRepository().deleteMyData()
            try await Auth.auth().currentUser?.delete()
            PushCenter.shared.onLogout()
        }
    }

    private func run(_ work: @escaping () async throws -> Void) async {
        busy = true; error = nil
        defer { busy = false }
        do {
            try await work()
            showLogin = false
        } catch LoginError.cancelled {
        } catch let e as NSError where e.domain == ASAuthorizationError.errorDomain && e.code == ASAuthorizationError.canceled.rawValue {
        } catch {
            self.error = (error as? LoginError)?.text ?? Self.korean(error)
        }
    }

    private static func korean(_ error: Error) -> String {
        let code = AuthErrorCode(rawValue: (error as NSError).code)
        switch code {
        case .wrongPassword, .invalidCredential: return "이메일 또는 비밀번호가 맞지 않습니다."
        case .userNotFound: return "가입되지 않은 이메일입니다."
        case .emailAlreadyInUse: return "이미 가입된 이메일입니다."
        case .weakPassword: return "비밀번호는 6자 이상으로 입력해주세요."
        case .networkError: return "네트워크 연결을 확인해주세요."
        case .requiresRecentLogin: return "보안을 위해 다시 로그인한 뒤 탈퇴해주세요."
        default: return error.localizedDescription
        }
    }

    private static func randomNonce(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String((0..<length).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

enum LoginError: Error {
    case cancelled
    case message(String)
    var text: String? { if case .message(let m) = self { return m }; return nil }
}

extension UIApplication {
    var topViewController: UIViewController? {
        var vc = connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let presented = vc?.presentedViewController { vc = presented }
        return vc
    }
}
