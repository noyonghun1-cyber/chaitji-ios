import Foundation
import FirebaseFunctions

/// functions/rewards.js (asia-northeast3, App Check 필수) 호출. 안드로이드 RewardsRepository 와 같은 필드.
struct RewardEntry: Identifiable, Hashable { var id: String; var title: String; var amount: Int64; var time: Date }
struct StepTier: Hashable { var steps: Int; var points: Int64; var claimed: Bool }
struct StepSlot: Identifiable, Hashable {
    var id: String; var points: Int64; var claimed: Bool
    /// 하루 중 분 (예: 7시 30분 = 450)
    var startMinute: Int, endMinute: Int
    /// 받은 뒤 광고를 보면 더 받는 포인트 (하루3번 10P + 광고 10P)
    var adPoints: Int64 = 0
    var adClaimed = false
    var adLeft: Bool { claimed && !adClaimed && adPoints > 0 }
    func isOpen(_ m: Int) -> Bool { m >= startMinute && m < endMinute }
    var startText: String { Self.clock(startMinute) }
    var rangeText: String { "\(Self.clock(startMinute))~\(Self.clock(endMinute))" }
    static func clock(_ m: Int) -> String { m % 60 == 0 ? "\(m / 60)시" : "\(m / 60)시 \(m % 60)분" }
    /// 지금 한국 시각 (하루 중 분)
    static var nowMinute: Int {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let d = c.dateComponents([.hour, .minute], from: Date()); return (d.hour ?? 0) * 60 + (d.minute ?? 0)
    }
}
struct PendingTrip: Identifiable, Hashable {
    var id: String; var distanceMeters: Int; var durationSec: Int
    var endedAt: Date; var points: Int64; var expiresAt: Date
    /// 1~4등급, 0 = 운전 점수 없이 기록된 주행
    var grade = 0; var score: Int?; var harshAccel: Int?; var harshBrake: Int?
    /// 광고를 보면 더 받는 포인트 (서버가 정함, 최대 20P). 0이면 광고 버튼을 숨겨요.
    var adBonus: Int64 = 0
    var km: Double { Double(distanceMeters) / 1000 }
}

/// 주행기록 탭 (rewardsListTrips, 최근 30개). status: pending · claimed · capped · expired
struct TripLog: Identifiable, Hashable {
    var id: String; var distanceMeters: Int; var durationSec: Int
    var startedAt: Date?; var endedAt: Date; var points: Int64; var status: String; var doubled: Bool
    var grade: Int; var score: Int?; var harshAccel: Int?; var harshBrake: Int?; var expiresAt: Date
    var bonusPoints: Int64 = 0
    var km: Double { Double(distanceMeters) / 1000 }
    var claimedPoints: Int64 { points + bonusPoints }
    var pending: PendingTrip {
        PendingTrip(id: id, distanceMeters: distanceMeters, durationSec: durationSec, endedAt: endedAt, points: points,
                    expiresAt: expiresAt, grade: grade, score: score, harshAccel: harshAccel, harshBrake: harshBrake)
    }
}

struct RewardAccount {
    var balance: Int64 = 0
    var day = ""
    var serverHour = 0
    // 출석
    var attendanceEnabled = false, claimed = false
    var attendancePoints: Int64 = 0, attendanceStreak = 0, attendanceCycleDay = 0
    var streakBonuses: [Int: Int64] = [:]
    var attendanceBrokenStreak = 0
    // 걸음
    var stepsEnabled = false
    var stepTiers: [StepTier] = []
    var stepSlots: [StepSlot] = []
    // 광고
    var adsEnabled = false, adPoints: Int64 = 0, adDailyLimit = 0, adCount = 0, adMinIntervalSeconds = 0
    // 룰렛
    var rouletteEnabled = false, roulettePrizes: [Int64] = [], rouletteSpun = false, rouletteAmount: Int64 = 0
    var rouletteBonusEnabled = false, rouletteBonusSpun = false, rouletteBonusAmount: Int64 = 0
    /// 룰렛 확률표 (서버 값 그대로)
    var rouletteOdds: [ScratchState.Odds] = []
    // 주행
    var drivingEnabled = false, driveMetersToday = 0, drivePointsPer22km: Int64 = 16, driveDailyCap: Int64 = 50
    var pendingTrips: [PendingTrip] = []
    // 기타
    var welcomeAmount: Int64 = 0
    var warmSupported = false
    var entries: [RewardEntry] = []
    var nextCursor: String?

    init() {}
    init(_ d: [String: Any]) {
        let j = JSON(d)
        balance = j.i64("balance"); day = j.str("day"); serverHour = j.int("serverHour")
        attendanceEnabled = j.bool("attendanceEnabled"); claimed = j.bool("claimed")
        attendancePoints = j.i64("attendancePoints"); attendanceStreak = j.int("attendanceStreak")
        attendanceCycleDay = j.int("attendanceCycleDay"); attendanceBrokenStreak = j.int("attendanceBrokenStreak")
        streakBonuses = ((d["streakBonuses"] as? [String: Any]) ?? [:]).reduce(into: [:]) { r, kv in
            if let day = Int(kv.key), let p = kv.value as? NSNumber { r[day] = p.int64Value }
        }
        stepTiers = j.objects("stepTiers").map { StepTier(steps: $0.int("steps"), points: $0.i64("points"), claimed: $0.bool("claimed")) }
        stepsEnabled = j.bool("stepsEnabled") && !stepTiers.isEmpty
        stepSlots = j.objects("stepSlots").map { StepSlot(id: $0.str("id"), points: $0.i64("points"), claimed: $0.bool("claimed"),
                                                              startMinute: $0.has("startMinute") ? $0.int("startMinute") : $0.int("start") * 60,
                                                              endMinute: $0.has("endMinute") ? $0.int("endMinute") : $0.int("end") * 60,
                                                              adPoints: $0.i64("adPoints"), adClaimed: $0.bool("adClaimed")) }
        adsEnabled = j.bool("adsEnabled"); adPoints = j.i64("adPoints"); adDailyLimit = j.int("adDailyLimit")
        adCount = j.int("adCount"); adMinIntervalSeconds = j.int("adMinIntervalSeconds")
        rouletteEnabled = j.bool("rouletteEnabled"); roulettePrizes = ((d["roulettePrizes"] as? [NSNumber]) ?? []).map(\.int64Value)
        rouletteSpun = j.bool("rouletteSpun"); rouletteAmount = j.i64("rouletteAmount")
        rouletteBonusEnabled = j.bool("rouletteBonusEnabled"); rouletteBonusSpun = j.bool("rouletteBonusSpun")
        rouletteBonusAmount = j.i64("rouletteBonusAmount")
        rouletteOdds = j.objects("rouletteOdds").map { .init(points: $0.i64("points"), percent: $0.double("percent")) }
        drivingEnabled = j.bool("drivingEnabled"); driveMetersToday = j.int("driveMetersToday")
        if j.has("drivePointsPer22km") { drivePointsPer22km = j.i64("drivePointsPer22km") }
        if j.has("driveDailyCap") { driveDailyCap = j.i64("driveDailyCap") }
        pendingTrips = j.objects("pendingTrips").map {
            PendingTrip(id: $0.str("id"), distanceMeters: $0.int("distanceMeters"), durationSec: $0.int("durationSec"),
                        endedAt: $0.date("endedAt"), points: $0.i64("points"), expiresAt: $0.date("expiresAt"),
                        grade: $0.int("grade"), score: $0.optInt("score"),
                        harshAccel: $0.optInt("harshAccel"), harshBrake: $0.optInt("harshBrake"), adBonus: $0.i64("adBonus"))
        }
        welcomeAmount = j.i64("welcomeAmount"); warmSupported = j.bool("warmSupported")
        entries = j.objects("transactions").compactMap { t in
            guard t.has("amount"), t.has("createdAtMillis") else { return nil }
            let title = t.str("title")
            return RewardEntry(id: t.str("id"), title: title.isEmpty ? "포인트 적립" : title, amount: t.i64("amount"), time: t.date("createdAtMillis"))
        }
        let c = j.str("nextCursor"); nextCursor = c.isEmpty ? nil : c
    }
}

struct CatalogItem: Identifiable, Hashable {
    var id, category, brand, title: String
    var points, faceValue: Int64
    var soldOut: Bool
    var imageUrl: URL?
}
struct RewardOrder: Identifiable, Hashable {
    var id, brand, title, status: String
    var points: Int64; var code: String?; var createdAt: Date
}
struct Catalog {
    var enabled = false, dailyLimit = 3, monthlyLimit = 10, minAccountDays = 3
    var items: [CatalogItem] = []; var balance: Int64 = 0; var orders: [RewardOrder] = []
}

struct RewardsAPI {
    private let functions = Functions.functions(region: "asia-northeast3")

    func call(_ name: String, _ data: [String: Any] = [:]) async throws -> [String: Any] {
        do {
            let r = try await functions.httpsCallable(name).call(data)
            return r.data as? [String: Any] ?? [:]
        } catch let e as NSError where e.domain == FunctionsErrorDomain {
            throw RewardsError(message: Self.message(e))
        }
    }

    /// 콜드스타트 줄이기 ({warm:true}는 아무것도 적립하지 않음)
    func warm(_ account: RewardAccount) {
        guard account.warmSupported else { return }
        for n in ["rewardsClaimAttendance", "rewardsSpinRoulette", "rewardsClaimSteps", "rewardsClaimStepSlot", "rewardsClaimTrip", "rewardsClaimAd"] {
            Task.detached { _ = try? await functions.httpsCallable(n).call(["warm": true]) }
        }
    }

    func account(cursor: String? = nil) async throws -> RewardAccount {
        var data: [String: Any] = ["split": true]
        if let cursor { data["cursor"] = cursor }
        return RewardAccount(try await call("rewardsGetAccount", data))
    }
    func claimAttendance(restore: Bool = false) async throws -> [String: Any] {
        try await call("rewardsClaimAttendance", restore ? ["restore": true] : [:])
    }
    func claimSteps(tier: Int, steps: Int) async throws -> [String: Any] {
        try await call("rewardsClaimSteps", ["tier": tier, "steps": steps])
    }
    /// restore·ad 는 보상형 광고를 끝까지 본 뒤에만 true
    func claimStepSlot(_ slot: String, restore: Bool = false, ad: Bool = false) async throws -> [String: Any] {
        try await call("rewardsClaimStepSlot", ["slot": slot, "restore": restore, "split": true, "ad": ad])
    }
    func claimAd() async throws -> [String: Any] { try await call("rewardsClaimAd") }
    func spinRoulette(bonus: Bool = false) async throws -> [String: Any] {
        try await call("rewardsSpinRoulette", bonus ? ["bonus": true] : [:])
    }
    func recordTrip(id: String, meters: Int, seconds: Int, startedAt: Date, endedAt: Date,
                    harshAccel: Int, harshBrake: Int) async throws -> [String: Any] {
        try await call("rewardsRecordTrip", ["tripId": id, "distanceMeters": meters, "durationSec": seconds,
                                             "startedAt": Int64(startedAt.timeIntervalSince1970 * 1000),
                                             "endedAt": Int64(endedAt.timeIntervalSince1970 * 1000),
                                             "harshAccel": harshAccel, "harshBrake": harshBrake])
    }
    /// adBonus: 보상형 광고를 끝까지 본 뒤에만 true (서버가 추가분을 더해 적립)
    func claimTrip(_ id: String, adBonus: Bool = false) async throws -> [String: Any] {
        try await call("rewardsClaimTrip", adBonus ? ["tripId": id, "adBonus": true] : ["tripId": id])
    }

    func listTrips() async throws -> [TripLog] {
        let d = try await call("rewardsListTrips")
        guard d["trips"] is [Any] else { throw RewardsError(message: "주행기록을 불러오지 못했습니다.") }
        return JSON(d).objects("trips").compactMap {
            let id = $0.str("id"); guard !id.isEmpty else { return nil }
            let started = $0.i64("startedAt")
            let status = $0.str("status")
            return TripLog(id: id, distanceMeters: $0.int("distanceMeters"), durationSec: $0.int("durationSec"),
                           startedAt: started > 0 ? $0.date("startedAt") : nil, endedAt: $0.date("endedAt"),
                           points: $0.i64("points"), status: status.isEmpty ? "pending" : status, doubled: $0.bool("doubled"),
                           grade: $0.int("grade"), score: $0.optInt("score"),
                           harshAccel: $0.optInt("harshAccel"), harshBrake: $0.optInt("harshBrake"), expiresAt: $0.date("expiresAt"),
                           bonusPoints: $0.has("bonusPoints") ? $0.i64("bonusPoints") : $0.bool("doubled") ? $0.i64("points") : 0)
        }
    }

    func catalog() async throws -> Catalog {
        let d = JSON(try await call("rewardsGetCatalog"))
        var c = Catalog()
        c.enabled = d.bool("enabled"); c.balance = d.i64("balance")
        if d.has("dailyLimit") { c.dailyLimit = d.int("dailyLimit") }
        if d.has("monthlyLimit") { c.monthlyLimit = d.int("monthlyLimit") }
        if d.has("minAccountDays") { c.minAccountDays = d.int("minAccountDays") }
        c.items = d.objects("items").map {
            CatalogItem(id: $0.str("id"), category: $0.str("category"), brand: $0.str("brand"), title: $0.str("title"),
                        points: $0.i64("points"), faceValue: $0.i64("faceValue"), soldOut: $0.bool("soldOut"),
                        imageUrl: URL(string: $0.str("imageUrl")).flatMap { $0.scheme == "https" ? $0 : nil })
        }
        c.orders = d.objects("orders").map {
            let code = $0.str("code")
            return RewardOrder(id: $0.str("id"), brand: $0.str("brand"), title: $0.str("title"), status: $0.str("status"),
                               points: $0.i64("points"), code: code.isEmpty ? nil : code, createdAt: $0.date("createdAtMillis"))
        }
        return c
    }

    func redeem(itemId: String, requestId: String = UUID().uuidString) async throws -> [String: Any] {
        try await call("rewardsRedeem", ["itemId": itemId, "requestId": requestId])
    }

    /// 안드로이드 RewardsRepository.message 와 같은 문구
    static func message(_ e: NSError) -> String {
        let server = e.localizedDescription
        switch FunctionsErrorCode(rawValue: e.code) {
        case .unauthenticated: return "로그인 상태 또는 앱 인증을 확인해 주세요."
        case .permissionDenied: return "계정 인증 또는 이용 상태를 확인해 주세요."
        case .notFound: return "포인트 서버 배포가 필요합니다."
        case .failedPrecondition: return server.isEmpty ? "적립 오픈 전입니다." : server
        case .invalidArgument, .outOfRange: return server.isEmpty ? "요청 내용을 확인해 주세요." : server
        default: return "포인트 서버에 연결하지 못했습니다. 잠시 후 새로고침해 주세요."
        }
    }
}

struct RewardsError: LocalizedError { let message: String; var errorDescription: String? { message } }

extension JSON {
    func i64(_ k: String) -> Int64 { (raw[k] as? NSNumber)?.int64Value ?? Int64(str(k)) ?? 0 }
    func optInt(_ k: String) -> Int? { (raw[k] as? NSNumber)?.intValue }
    func date(_ k: String) -> Date { Date(timeIntervalSince1970: Double(i64(k)) / 1000) }
}
