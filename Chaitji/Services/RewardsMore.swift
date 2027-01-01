import Foundation
import CryptoKit
import Security

/// 안드로이드 ScratchRepository · RewardsRepository.shopping · InquiryScreen 과 같은 서버 호출
struct ScratchState {
    struct Odds: Hashable { let points: Int64; let percent: Double }
    struct Winner: Hashable { let name: String; let amount: Int64 }
    var free = false, extra = 0, adAvailable = false, code = ""
    var odds: [Odds] = [], winners: [Winner] = []
    var tickets: Int { (free ? 1 : 0) + extra }
}

struct InviteState {
    /// functions/rewards/scratch.js 의 SEATS 와 같아야 해요
    static let seatCount = 10
    struct Seat: Hashable { let name: String; let opened: Bool; let amount: Int64 }
    struct Box: Hashable, Identifiable { let id, kind: String; let friendName: String?; let opened: Bool }
    struct Tier: Hashable { let min, max: Int64; let percent: Double }
    var code = "", totalPoints: Int64 = 0, cars = 0, riders = 0, maxInvites = 30
    var seats: [Seat] = [], waiting: [String] = [], unopened: [Box] = [], friendBox: Box?
    var boxOdds: [Tier] = [], fullOdds: [Tier] = []
}

struct ShopHistory {
    struct Row: Identifiable { let id, merchantId, product: String; let price, points: Int64; let state, day: String }
    var pending: Int64 = 0, confirmed: Int64 = 0, rows: [Row] = []
}

struct Inquiry: Identifiable { let id: String; let kind, text: String; let reply: String?; let date: Date }

extension RewardsAPI {
    // MARK: 복권
    func scratchState() async throws -> ScratchState {
        let d = JSON(try await call("rewardsScratchState", ["deviceHash": Self.deviceHash]))
        var s = ScratchState()
        s.free = d.bool("freeAvailable"); s.extra = d.int("extra"); s.adAvailable = d.bool("adAvailable"); s.code = d.str("code")
        s.odds = d.objects("odds").map { .init(points: $0.i64("points"), percent: $0.double("percent")) }
        s.winners = d.objects("winners").map { .init(name: $0.str("name", "차있지 회원"), amount: $0.i64("amount")) }
        return s
    }
    /// 결과 금액, 새 잔액, 남은 무료·추가 장수
    func scratchDraw() async throws -> (amount: Int64, balance: Int64, free: Bool, extra: Int) {
        let d = JSON(try await call("rewardsScratchDraw"))
        guard d.has("amount") else { throw RewardsError(message: "복권 결과를 확인하지 못했어요.") }
        return (d.i64("amount"), d.i64("balance"), d.bool("freeAvailable"), d.int("extra"))
    }
    /// 광고를 본 뒤 하루 한 번 한 장 더
    func scratchAdTicket() async throws -> Int { JSON(try await call("rewardsScratchAd")).int("extra") }

    // MARK: 친구초대
    func inviteState() async throws -> InviteState {
        let d = JSON(try await call("rewardsInviteState", ["seats10": true]))
        func box(_ j: JSON) -> InviteState.Box? {
            j.str("id").isEmpty ? nil : .init(id: j.str("id"), kind: j.str("kind"), friendName: j.str("friendName").isEmpty ? nil : j.str("friendName"), opened: j.bool("opened"))
        }
        func tiers(_ k: String) -> [InviteState.Tier] {
            JSON(d.raw["odds"] as? [String: Any] ?? [:]).objects(k).map { .init(min: $0.i64("min"), max: $0.i64("max"), percent: $0.double("percent")) }
        }
        var s = InviteState()
        s.code = d.str("code"); s.totalPoints = d.i64("totalPoints"); s.cars = d.int("cars"); s.riders = d.int("riders")
        if d.has("maxInvites") { s.maxInvites = d.int("maxInvites") }
        s.seats = d.objects("seats").prefix(InviteState.seatCount).map { .init(name: $0.str("name", "친구"), opened: $0.bool("opened"), amount: $0.i64("amount")) }
        s.waiting = d.objects("waiting").map { $0.str("name", "친구") }
        s.unopened = d.objects("unopened").compactMap(box)
        s.friendBox = (d.raw["friendBox"] as? [String: Any]).map(JSON.init).flatMap(box)
        s.boxOdds = tiers("box"); s.fullOdds = tiers("full")
        return s
    }
    func inviteOpenBox(_ id: String) async throws -> (amount: Int64, balance: Int64) {
        let d = JSON(try await call("rewardsInviteOpenBox", ["boxId": id]))
        return (d.i64("amount"), d.i64("balance"))
    }
    func inviteRedeem(_ code: String) async throws { _ = try await call("rewardsInviteRedeem", ["code": code, "deviceHash": Self.deviceHash]) }
    func inviteJoin(_ code: String) async throws { _ = try await call("rewardsInviteJoin", ["code": code]) }

    // MARK: 쇼핑적립
    func shopping() async throws -> ShopHistory {
        let d = JSON(try await call("rewardsShoppingHistory"))
        return ShopHistory(pending: d.i64("pending"), confirmed: d.i64("confirmed"), rows: d.objects("rows").enumerated().map { i, r in
            .init(id: r.str("id", "\(i)"), merchantId: r.str("merchantId"), product: r.str("productName", "상품"), price: r.i64("price"),
                  points: r.i64("points"), state: r.str("state", "pending"), day: r.str("orderDay"))
        })
    }

    // MARK: 의견·문의
    func sendInquiry(kind: String, text: String, version: String, device: String) async throws {
        _ = try await call("inquirySend", ["kind": kind, "text": text, "version": version, "device": device])
    }
    func inquiries() async throws -> [Inquiry] {
        JSON(try await call("inquiryList")).objects("items").enumerated().map { i, r in
            Inquiry(id: r.str("id", "\(i)"), kind: r.str("kind", "기타"), text: r.str("text"),
                    reply: r.str("reply").isEmpty ? nil : r.str("reply"), date: r.date("createdAtMillis"))
        }
    }

    /// 같은 휴대폰 중복 초대 보상을 막는 값. 앱을 지웠다 깔아도 남도록 키체인에 임의 값을 두고, 해시만 보내요.
    static let deviceHash: String = {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.chaitji.app.device", kSecAttrAccount as String: "id"]
        var out: AnyObject?
        var id = ""
        if SecItemCopyMatching(q.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &out) == errSecSuccess,
           let d = out as? Data, let s = String(data: d, encoding: .utf8) { id = s }
        if id.isEmpty {
            id = UUID().uuidString
            SecItemAdd(q.merging([kSecValueData as String: Data(id.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]) { $1 } as CFDictionary, nil)
        }
        return SHA256.hash(data: Data("chaitji:\(id)".utf8)).map { String(format: "%02x", $0) }.joined()
    }()
}

/// 저장해 둔 초대 코드 (초대 링크로 앱을 열었거나 직접 입력한 코드)
enum InviteCode {
    private static let d = UserDefaults.standard
    static var pending: String? {
        get { d.string(forKey: "invite_pending") }
        set { d.set(newValue, forKey: "invite_pending") }
    }
    /// chaitji://invite?code=ABC123
    static func handle(_ url: URL) -> Bool {
        guard url.scheme == "chaitji", url.host == "invite" else { return false }
        let c = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "code" }?.value ?? ""
        if c.range(of: "^[A-Za-z0-9]{6}$", options: .regularExpression) != nil { pending = c.uppercased() }
        return true
    }
    /// 다시 해도 안 되는 실패면 지워요
    static func clearIfFinal(_ message: String) {
        if ["이미", "없는", "내 초대", "휴대폰", "가입 후", "나를 초대한"].contains(where: message.contains) { pending = nil }
    }
    /// 가입 직후(첫 출석 전) 초대한 친구 화면에 "출석 전"으로 보이게 한 번 알려요
    static func announce() async {
        guard let c = pending, d.string(forKey: "invite_joined") != c else { return }
        if (try? await RewardsAPI().inviteJoin(c)) != nil { d.set(c, forKey: "invite_joined") }
    }
    /// 첫 출석 뒤 조용히 등록. 성공하면 true
    static func redeemPending() async -> Bool {
        guard let c = pending else { return false }
        do { try await RewardsAPI().inviteRedeem(c); pending = nil; return true }
        catch { clearIfFinal(error.localizedDescription); return false }
    }
}

#if DEBUG
/// 시뮬레이터 화면 확인용 (-demo). 출시 앱에는 들어가지 않아요.
extension AppRouter { static let demo = ProcessInfo.processInfo.arguments.contains("-demo") }
extension ScratchState {
    static var demo: ScratchState {
        var s = ScratchState(); s.free = true; s.adAvailable = true; s.code = "ABC123"
        s.odds = [.init(points: 10, percent: 85), .init(points: 10000, percent: 0.01)]; s.winners = [.init(name: "김*", amount: 1000)]; return s
    }
}
extension InviteState {
    static var demo: InviteState {
        var s = InviteState(); s.code = "ABC123"; s.totalPoints = 320; s.seats = [.init(name: "민지", opened: true, amount: 120), .init(name: "준호", opened: true, amount: 200)]
        s.boxOdds = [.init(min: 100, max: 199, percent: 80)]; return s
    }
}
#endif
