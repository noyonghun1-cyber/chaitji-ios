import Foundation
import AuthenticationServices
import UIKit

/// 네이버 로그인 (OAuth 2.0 웹 인증). 네이버 개발자센터에 iOS 환경 + URL Scheme "chaitji" 등록 필요.
@MainActor
final class NaverLogin: NSObject {
    static let shared = NaverLogin()
    private let scheme = "chaitji"
    private var session: ASWebAuthenticationSession?
    private var anchor = AnchorProvider(UIWindow())

    private var clientID: String { Bundle.main.object(forInfoDictionaryKey: "NAVER_LOGIN_CLIENT_ID") as? String ?? "" }
    private var clientSecret: String { Bundle.main.object(forInfoDictionaryKey: "NAVER_LOGIN_CLIENT_SECRET") as? String ?? "" }

    func login() async throws -> String {
        guard !clientID.isEmpty else { throw LoginError.message("네이버 로그인 설정을 확인해주세요.") }
        let state = UUID().uuidString
        let redirect = "\(scheme)://naver-login"
        var c = URLComponents(string: "https://nid.naver.com/oauth2.0/authorize")!
        c.queryItems = [.init(name: "response_type", value: "code"), .init(name: "client_id", value: clientID),
                        .init(name: "redirect_uri", value: redirect), .init(name: "state", value: state)]
        anchor = AnchorProvider(UIApplication.shared.topViewController?.view.window ?? UIWindow())
        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let s = ASWebAuthenticationSession(url: c.url!, callbackURLScheme: scheme) { url, error in
                if let url { cont.resume(returning: url) } else { cont.resume(throwing: LoginError.cancelled) }
            }
            s.presentationContextProvider = anchor
            session = s
            s.start()
        }
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else { throw LoginError.cancelled }

        var t = URLComponents(string: "https://nid.naver.com/oauth2.0/token")!
        t.queryItems = [.init(name: "grant_type", value: "authorization_code"), .init(name: "client_id", value: clientID),
                        .init(name: "client_secret", value: clientSecret), .init(name: "code", value: code),
                        .init(name: "state", value: state)]
        let (data, _) = try await URLSession.shared.data(from: t.url!)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String else { throw LoginError.message("네이버 로그인 토큰을 가져오지 못했습니다.") }
        return token
    }

}

final class AnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let window: UIWindow
    init(_ window: UIWindow) { self.window = window }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
}
