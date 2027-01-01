import SwiftUI

/// 혜택 탭·홈이 같이 쓰는 포인트 상태 (마지막 잔액은 캐시해서 바로 보여줌)
@MainActor
final class RewardsStore: ObservableObject {
    static let shared = RewardsStore()
    @Published var account = RewardAccount()
    @Published var loaded = false
    @Published var loading = false
    /// 마지막 불러오기가 실패했어요 ("다시 불러오기" 표시)
    @Published var failed = false
    @Published var toast: String?
    /// 화면 가운데 안내 팝업 (포인트 충전소 준비 중 등)
    @Published var notice: RewardPopup?
    @Published var busy: Set<String> = []
    private let api = RewardsAPI()
    private var warmed = false

    init() { account.balance = Int64(UserDefaults.standard.integer(forKey: "cached_balance")) }

    /// 복권·상자에서 서버가 알려준 새 잔액
    func setBalance(_ b: Int64) { account.balance = b; UserDefaults.standard.set(Int(b), forKey: "cached_balance") }

    /// 남은 복권 장수 (홈 미션 줄)
    @Published var scratchTickets = 0
    /// 오늘 무료 복권을 긁었고 남은 복권이 없다 → "완료" / 광고 보고 한 장 더가 남아 있다
    @Published var scratchDone = false
    @Published var scratchAd = false
    func setScratch(_ s: ScratchState) { scratchTickets = s.tickets; scratchDone = !s.free && s.tickets == 0; scratchAd = s.adAvailable }
    private var scratchCheckedAt = Date.distantPast
    /// 1분에 한 번만. 초대 링크로 온 회원이면 초대한 친구에게 알리고, 첫 출석 뒤 상자도 받아 둬요.
    func refreshExtras() async {
        guard Date().timeIntervalSince(scratchCheckedAt) > 60 else { return }
        scratchCheckedAt = Date()
        await InviteCode.announce()
        if account.claimed, await InviteCode.redeemPending() { toast = "친구가 보낸 선물상자가 왔어요! 홈 > 친구초대에서 열어 보세요." }
        if let s = try? await api.scratchState() { setScratch(s) }
    }

    func load() async {
        loading = true; defer { loading = false }
        do {
            account = try await api.account()
            loaded = true; failed = false
            PushCenter.shared.update(slots: account.stepSlots)
            UserDefaults.standard.set(Int(account.balance), forKey: "cached_balance")
            if !warmed { warmed = true; api.warm(account) }
            if account.welcomeAmount > 0 { toast = "가입 축하 \(account.welcomeAmount)P가 적립됐어요!" }
        } catch { failed = true; toast = error.localizedDescription }
    }

    @discardableResult
    private func claim(_ key: String, now: ((inout RewardAccount) -> Void)? = nil, _ work: () async throws -> [String: Any], success: (Int64, [String: Any]) -> String?) async -> [String: Any]? {
        guard !busy.contains(key) else { return nil }
        busy.insert(key); defer { busy.remove(key) }
        // 서버 응답을 기다리지 않고 먼저 "받음"으로 보여 줘요. 실패하면 되돌려요 (안드로이드 applyRewards)
        let before = account
        now?(&account)
        do {
            let d = try await work()
            let balance = (d["balance"] as? NSNumber)?.int64Value ?? account.balance
            let amount = (d["amount"] as? NSNumber)?.int64Value ?? 0
            account.balance = balance
            UserDefaults.standard.set(Int(balance), forKey: "cached_balance")
            if d["alreadyClaimed"] as? Bool == true { toast = "이미 받았어요." }
            else { toast = success(amount, d) }
            // 다시 불러오기는 뒤에서 (기다리면 화면이 몇 초 멈춘 것처럼 보여요)
            Task { await load() }
            return d["alreadyClaimed"] as? Bool == true ? nil : d
        } catch {
            if now != nil { account = before; Task { await load() } }
            toast = error.localizedDescription; return nil
        }
    }

    /// 누르자마자 보여 줄 하루 3번 상태
    private static func markSlot(_ id: String, ad: Bool) -> (inout RewardAccount) -> Void {
        { acc in
            guard let i = acc.stepSlots.firstIndex(where: { $0.id == id }) else { return }
            if ad { acc.balance += acc.stepSlots[i].adPoints; acc.stepSlots[i].adClaimed = true }
            else if !acc.stepSlots[i].claimed { acc.balance += acc.stepSlots[i].points; acc.stepSlots[i].claimed = true }
        }
    }

    /// 누르자마자 보여 줄 걸음 단계 상태
    private static func markTier(_ steps: Int) -> (inout RewardAccount) -> Void {
        { acc in
            guard let i = acc.stepTiers.firstIndex(where: { $0.steps == steps && !$0.claimed }) else { return }
            acc.balance += acc.stepTiers[i].points; acc.stepTiers[i].claimed = true
        }
    }

    /// 출석 결과 (출석 화면의 축하 팝업용)
    struct AttendanceResult { var amount: Int64; var bonus: Int64; var streak: Int; var restored: Bool }

    /// quiet: 출석 화면처럼 축하 팝업을 따로 보여줄 때는 토스트를 띄우지 않음
    @discardableResult
    func attendance(restore: Bool = false, quiet: Bool = false) async -> AttendanceResult? {
        if restore { guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 기록을 지킬 수 있어요."; return nil } }
        guard let d = await claim("attendance", { try await api.claimAttendance(restore: restore) }, success: { amount, d in
            if quiet { return nil }
            let bonus = (d["bonus"] as? NSNumber)?.int64Value ?? 0
            let streak = (d["streak"] as? NSNumber)?.intValue ?? 0
            return bonus > 0 ? "출석 \(amount)P + 연속 보너스 \(bonus)P! (\(streak)일째)" : "출석 \(amount)P 적립! (\(streak)일째)"
        }) else { return nil }
        // 초대 링크로 온 회원: 첫 출석을 하면 바로 상자를 받아 둬요
        Task { if await InviteCode.redeemPending() { toast = "친구가 보낸 선물상자가 왔어요! 홈 > 친구초대에서 열어 보세요." } }
        return AttendanceResult(amount: (d["amount"] as? NSNumber)?.int64Value ?? 0, bonus: (d["bonus"] as? NSNumber)?.int64Value ?? 0,
                                streak: (d["streak"] as? NSNumber)?.intValue ?? 0, restored: restore)
    }

    /// 만보기 "한 번에 받기 (AD)": 광고 끝까지 본 뒤 받을 수 있는 단계를 차례로 적립 (차가 한 칸씩 이동)
    func claimAllTiers(_ tiers: [StepTier], steps: Int) async {
        guard !tiers.isEmpty else { return }
        guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 한 번에 받을 수 있어요."; return }
        var total: Int64 = 0
        for t in tiers {
            if let d = await claim("tier-\(t.steps)", now: Self.markTier(t.steps), { try await api.claimSteps(tier: t.steps, steps: steps) }, success: { _, _ in nil }) {
                total += (d["amount"] as? NSNumber)?.int64Value ?? 0
            }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
        }
        if total > 0 { toast = "걸음 \(total)P 한 번에 적립!" }
    }

    func stepSlot(_ slot: StepSlot, restore: Bool) async {
        if restore { guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 받을 수 있어요."; return } }
        guard await claim("slot-\(slot.id)", now: Self.markSlot(slot.id, ad: false), { try await api.claimStepSlot(slot.id, restore: restore) }, success: { a, _ in "걸음 \(a)P 적립!" }) != nil,
              !restore, let now = account.stepSlots.first(where: { $0.id == slot.id }), now.adLeft else { return }
        // 받은 직후 "광고 보고 더 받기"를 한 번 권해요 (안드로이드 claimStepSlot 과 같음)
        slotOffer = RewardPopup(title: "\(now.points)P를 받았어요!", art: .emo("bolt"), note: "광고를 보면 \(now.adPoints)P를 더 받을 수 있어요",
                                primary: "광고 보고 \(now.adPoints)P 더 받기", onPrimary: { Task { await self.stepSlotAd(now) } }, secondary: "괜찮아요")
    }

    /// 만보기 화면에 띄우는 "광고 보고 더 받기" 팝업
    @Published var slotOffer: RewardPopup?

    /// 하루 3번: 받은 시간대의 추가분 (광고를 끝까지 본 뒤에만)
    func stepSlotAd(_ slot: StepSlot) async {
        guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 \(slot.adPoints)P를 더 받을 수 있어요."; return }
        await claim("slot-\(slot.id)", now: Self.markSlot(slot.id, ad: true), { try await api.claimStepSlot(slot.id, ad: true) }) { a, _ in "광고 보너스 \(a)P가 적립됐어요." }
    }

    func stepTier(_ tier: StepTier, steps: Int) async {
        await claim("tier-\(tier.steps)", now: Self.markTier(tier.steps), { try await api.claimSteps(tier: tier.steps, steps: steps) }) { a, _ in "\(tier.steps.ko)걸음 \(a)P 적립!" }
    }

    func watchAd() async {
        guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 포인트를 드려요."; return }
        await claim("ad", { try await api.claimAd() }) { a, _ in "광고 시청 \(a)P 적립!" }
    }

    func spin(bonus: Bool) async -> (index: Int, amount: Int64)? {
        if bonus { guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 한 번 더 돌릴 수 있어요."; return nil } }
        busy.insert("roulette"); defer { busy.remove("roulette") }
        do {
            let d = try await api.spinRoulette(bonus: bonus)
            account.balance = (d["balance"] as? NSNumber)?.int64Value ?? account.balance
            if d["alreadySpun"] as? Bool == true { toast = "오늘은 이미 돌렸어요."; return nil }
            return ((d["index"] as? NSNumber)?.intValue ?? -1, (d["amount"] as? NSNumber)?.int64Value ?? 0)
        } catch { toast = error.localizedDescription; return nil }
    }

    /// 지금 받을 수 있는 포인트 (만보기·주행·출석·하루3번) — 혜택 아이콘 "+NP"와 홈 "아직 안 받은 포인트" 알림이 같이 씀
    func unclaimedParts(todaySteps: Int) -> [(String, Int64)] {
        guard loaded else { return [] }
        let a = account
        var parts: [(String, Int64)] = []
        if a.stepsEnabled {
            let s = a.stepTiers.filter { !$0.claimed && todaySteps >= $0.steps }.reduce(Int64(0)) { $0 + $1.points }
            if s > 0 { parts.append(("만보기", s)) }
        }
        let trips = a.pendingTrips.reduce(Int64(0)) { $0 + $1.points }
        if trips > 0 { parts.append(("주행", trips)) }
        if a.attendanceEnabled && !a.claimed && a.attendanceBrokenStreak == 0 { parts.append(("출석", a.attendancePoints)) }
        let slots = a.stepSlots.filter { !$0.claimed && $0.isOpen(StepSlot.nowMinute) }.reduce(Int64(0)) { $0 + $1.points }
        if slots > 0 { parts.append(("하루3번", slots)) }
        return parts
    }

    /// 주행 적립 팝업 (혜택 카드 "받기"·알림 모두 이 팝업으로 열려서 광고 선택지가 항상 보임)
    @Published var tripPopup: PendingTrip?

    func claimTrip(_ trip: PendingTrip, adBonus: Bool = false) async {
        if adBonus { guard await AdService.shared.show() else { toast = "광고를 끝까지 보면 \(trip.adBonus)P를 더 받을 수 있어요."; return } }
        await claim("trip-\(trip.id)", now: { acc in
            acc.balance += trip.points + (adBonus ? trip.adBonus : 0)
            acc.pendingTrips.removeAll { $0.id == trip.id }
        }, { try await api.claimTrip(trip.id, adBonus: adBonus) }) { a, _ in
            DriveTracker.markClaimed(trip.id)
            return adBonus ? "광고 보너스까지! 주행 포인트 \(a)P가 적립됐어요!" : "🚗 주행 \(a)P 적립!"
        }
    }
}
