import FirebaseAuth
import FirebaseMessaging
import CoreMotion
import SwiftUI
import UserNotifications

/// 푸시 알림 (안드로이드 UserPush 와 같은 종류).
/// 하루 3번·차 관리·걸음 목표는 아이폰이 스스로 띄우고, 안 받은 포인트·상품권·문의 답변은 서버가 보내요.
@MainActor
final class PushCenter: NSObject, ObservableObject, MessagingDelegate {
    static let shared = PushCenter()

    struct Kind: Identifiable { let key, title, desc: String; var news = false; var id: String { key } }
    static let kinds = [
        Kind(key: "summary", title: "💰 안 받은 포인트 알림", desc: "밤 9시 · 오늘 받을 포인트가 남아 있을 때"),
        Kind(key: "steps", title: "🚶 걸음 목표 달성", desc: "5,000걸음 · 10,000걸음을 넘으면 (조금 늦게 올 수 있어요)"),
        Kind(key: "slot", title: "⏰ 하루 3번 걷기 보너스", desc: "아침 7시 · 낮 12시 · 저녁 7시 · 30분 안에 받아야 해요"),
        Kind(key: "carbook", title: "🚗 차 관리 일정", desc: "보험 만기 · 정기검사 · 엔진오일 교체 시기가 다가오면"),
        Kind(key: "voucher", title: "🎁 상품권 발송 완료", desc: "교환한 상품권이 내 상품함에 도착하면", news: true),
        Kind(key: "inquiry", title: "💬 문의 답변", desc: "의견·문의에 답변이 오면", news: true),
    ]

    @Published var systemAllowed = true
    private let defaults = UserDefaults.standard
    private let center = UNUserNotificationCenter.current()
    private let pedometer = CMPedometer()
    private var lastStepCheck = Date.distantPast

    nonisolated static func isEnabled(_ key: String) -> Bool { UserDefaults.standard.object(forKey: "push_on_\(key)") as? Bool ?? true }
    nonisolated static var quietHours: Bool { UserDefaults.standard.object(forKey: "push_quiet") as? Bool ?? true }

    func setEnabled(_ key: String, _ on: Bool) {
        defaults.set(on, forKey: "push_on_\(key)")
        objectWillChange.send()
        if key == "carbook" { CarBook.shared.scheduleReminders() }
        if key == "slot" { scheduleSlots() }
        Task { await register() }
    }

    func setQuiet(_ on: Bool) {
        defaults.set(on, forKey: "push_quiet")
        objectWillChange.send()
        scheduleSlots()
        Task { await register() }
    }

    // MARK: 권한 + 토큰
    func start() { Messaging.messaging().delegate = self }

    func refresh() async {
        let status = await center.notificationSettings().authorizationStatus
        systemAllowed = status == .authorized || status == .provisional || status == .ephemeral
        if systemAllowed { UIApplication.shared.registerForRemoteNotifications() }
    }

    /// 처음 로그인했을 때 한 번만 물어봐요.
    func onLogin() async {
        let status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined && !defaults.bool(forKey: "push_asked") {
            defaults.set(true, forKey: "push_asked")
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        await refresh()
        await register()
    }

    /// 설정 화면의 "알림 켜기": 아직 안 물어봤으면 물어보고, 거절했으면 아이폰 설정을 열어요.
    func turnOn() async {
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        } else if let u = URL(string: UIApplication.openNotificationSettingsURLString) { await UIApplication.shared.open(u) }
        await refresh()
        await register()
    }

    func register() async {
        guard let uid = Auth.auth().currentUser?.uid, systemAllowed, Messaging.messaging().apnsToken != nil,
              let token = try? await Messaging.messaging().token() else { return }
        var prefs = Dictionary(uniqueKeysWithValues: Self.kinds.map { ($0.key, Self.isEnabled($0.key)) })
        // 이 둘은 아이폰이 직접 띄우니 서버에서는 받지 않아요 (두 번 오지 않게)
        prefs["slot"] = false; prefs["steps"] = false
        let quiet = Self.quietHours
        let key = "\(uid)|\(token)|\(prefs.sorted { $0.key < $1.key }.map { $0.value ? "1" : "0" }.joined())|\(quiet)"
        guard defaults.string(forKey: "push_sent") != key else { return }
        if (try? await RewardsAPI().call("rewardsRegisterPush", ["token": token, "prefs": prefs, "platform": "ios", "quiet": quiet])) != nil {
            defaults.set(key, forKey: "push_sent")
        }
    }

    /// 로그아웃: 이 폰으로 다른 사람 알림이 오지 않게 토큰을 지워요.
    func onLogout() {
        guard defaults.string(forKey: "push_sent") != nil else { clearSlots(); return }
        defaults.removeObject(forKey: "push_sent")
        clearSlots()
        Messaging.messaging().deleteToken { _ in }
    }

    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        Task { @MainActor in await self.register() }
    }

    // MARK: 하루 3번 (시간대가 열리는 순간, 매일)
    func update(slots: [StepSlot]) {
        defaults.set(slots.map { "\($0.startMinute):\($0.endMinute):\($0.points)" }, forKey: "push_slots")
        scheduleSlots()
    }

    private func clearSlots() { center.removePendingNotificationRequests(withIdentifiers: (0..<6).map { "slot-\($0)" }) }

    private func scheduleSlots() {
        clearSlots()
        guard Self.isEnabled("slot"), Auth.auth().currentUser != nil else { return }
        for (i, raw) in (defaults.stringArray(forKey: "push_slots") ?? []).prefix(6).enumerated() {
            let f = raw.split(separator: ":").compactMap { Int($0) }
            guard f.count == 3 else { continue }
            let hour = f[0] / 60, mins = f[1] - f[0]
            if Self.quietHours && (hour >= 22 || hour < 7) { continue }
            let c = UNMutableNotificationContent()
            c.title = "⏰ 하루세번 오픈! 딱 \(mins % 60 == 0 ? "\(mins / 60)시간" : "\(mins)분")만"
            c.body = "지금 안 받으면 \(f[2])P가 사라져요 💨"
            c.sound = .default; c.userInfo = ["target": "steps"]
            var at = DateComponents(); at.timeZone = TimeZone(identifier: "Asia/Seoul"); at.hour = hour; at.minute = f[0] % 60
            center.add(UNNotificationRequest(identifier: "slot-\(i)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: true)))
        }
    }

    // MARK: 걸음 목표 (아이폰이 위치 변화로 앱을 깨울 때 확인)
    func checkSteps() {
        guard Date().timeIntervalSince(lastStepCheck) > 15 * 60, Self.isEnabled("steps"), Auth.auth().currentUser != nil,
              CMPedometer.authorizationStatus() == .authorized, UIApplication.shared.applicationState != .active else { return }
        lastStepCheck = Date()
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let hour = cal.component(.hour, from: Date())
        if Self.quietHours && (hour >= 22 || hour < 7) { return }
        let day = CarBook.today()
        pedometer.queryPedometerData(from: cal.startOfDay(for: Date()), to: Date()) { data, _ in
            guard let n = data?.numberOfSteps.intValue else { return }
            Task { @MainActor in self.notifySteps(n, day: day) }
        }
    }

    private func notifySteps(_ n: Int, day: String) {
        let goal = n >= 10_000 ? 10_000 : n >= 5_000 ? 5_000 : 0
        guard goal > 0, defaults.string(forKey: "push_goal_\(goal)") != day else { return }
        defaults.set(day, forKey: "push_goal_\(goal)")
        if goal == 10_000 { defaults.set(day, forKey: "push_goal_5000") }
        let c = UNMutableNotificationContent()
        c.title = goal == 5_000 ? "👏 오늘 하루도 고생하셨어요!" : "🎉 10,000걸음 달성!"
        c.body = goal == 5_000 ? "5,000걸음 달성! 걷기 포인트를 받아가세요" : "오늘 걷기 포인트 최대치예요. 남김없이 받아가세요"
        c.sound = .default; c.userInfo = ["target": "steps"]
        center.add(UNNotificationRequest(identifier: "steps-goal", content: c, trigger: nil))
    }

    // MARK: 알림을 눌렀을 때
    func open(_ target: String) {
        guard Auth.auth().currentUser != nil else { return }
        let r = AppRouter.shared
        switch target {
        case "steps": r.tab = .home; r.screen = .steps
        case "attendance": r.tab = .home; r.screen = .attendance
        case "vouchers": r.screen = .orders
        case "inquiry": r.screen = .inquiry
        case "carbook": r.screen = nil; r.tab = .book
        default: r.screen = nil; r.tab = .home
        }
    }
}
