import Foundation
import FirebaseAuth
import FirebaseFirestore

/// 차있지는 게시판이 없어서 사용자가 직접 쓰는 문서는 users/{uid} (닉네임) 하나뿐입니다.
/// 포인트·주행·주문은 서버 함수가 관리합니다. (안드로이드 차있지 MyRepository 와 같은 규칙)
struct MyRepository {
    private let db = Firestore.firestore()

    static func fallbackName(_ u: User) -> String {
        if let n = u.displayName, !n.isEmpty { return n }
        if let e = u.email?.split(separator: "@").first, !e.isEmpty { return String(e) }
        return "차있지 드라이버"
    }

    func loadNickname(_ uid: String) async -> String? {
        let n = (try? await db.collection("users").document(uid).getDocument())?.get("nickname") as? String
        return n.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
    }

    func saveNickname(_ u: User, _ nickname: String) async throws {
        try await db.collection("users").document(u.uid).setData(
            ["nickname": nickname, "nicknameCustomized": true, "updatedAt": FieldValue.serverTimestamp()], merge: true)
    }

    /// 로그인 직후 프로필 기본값 저장 (안드로이드 saveUserProfile 과 같은 필드)
    func saveUserProfile(_ u: User) async {
        var data: [String: Any] = ["uid": u.uid, "provider": u.providerData.last?.providerID ?? "password",
                                   "updatedAt": FieldValue.serverTimestamp()]
        if let url = u.photoURL?.absoluteString { data["photoUrl"] = url }
        try? await db.collection("users").document(u.uid).setData(data, merge: true)
    }

    func deleteMyData() async throws {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        try await db.collection("users").document(uid).delete()
    }
}

/// 홈·마이에 보이는 이름 (닉네임 → 로그인 이름 → 이메일 앞부분)
@MainActor
final class ProfileStore: ObservableObject {
    static let shared = ProfileStore()
    @Published private(set) var nickname: String?
    private var loadedFor: String?

    func displayName(_ u: User?) -> String? {
        guard let u else { return nil }
        return nickname ?? MyRepository.fallbackName(u)
    }

    func load(_ u: User?) async {
        guard let u else { nickname = nil; loadedFor = nil; return }
        if loadedFor == u.uid { return }
        loadedFor = u.uid
        await MyRepository().saveUserProfile(u)
        nickname = await MyRepository().loadNickname(u.uid)
    }

    func save(_ u: User, _ name: String) async throws {
        try await MyRepository().saveNickname(u, name)
        nickname = name
    }
}
