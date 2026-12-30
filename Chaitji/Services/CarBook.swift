import Foundation
import UserNotifications

/// 차계부 (안드로이드 data/CarBook.kt 그대로): 주유·충전·세차·정비 기록과
/// 차 관리 일정(보험 만기·정기검사·엔진오일·타이어)을 이 폰에 저장해요.
@MainActor
final class CarBook: ObservableObject {
    static let shared = CarBook()

    enum Kind: String, CaseIterable, Identifiable, Codable {
        case fuel, charge, wash, repair, parking, insurance, etc
        var id: String { rawValue }
        var label: String {
            switch self {
            case .fuel: "주유"; case .charge: "충전"; case .wash: "세차"; case .repair: "정비"
            case .parking: "주차·통행료"; case .insurance: "보험·세금"; case .etc: "기타"
            }
        }
        var emoji: String {
            switch self {
            case .fuel: "⛽"; case .charge: "🔌"; case .wash: "🫧"; case .repair: "🔧"
            case .parking: "🅿️"; case .insurance: "📄"; case .etc: "🧾"
            }
        }
    }

    struct Entry: Identifiable, Codable, Hashable {
        var id: String
        var kind: Kind
        var date: String          // yyyy-MM-dd
        var amount: Int64
        var odometer: Int64?
        var liters: Double?
        var memo: String = ""
        var oil = false
    }

    struct Schedule: Codable {
        var insuranceEnd: String?
        var inspectionEnd: String?
        var oilDate: String?
        var oilKm: Int64?
        var oilEveryKm: Int64 = 10_000
        var oilEveryMonths = 12
        var tireDate: String?
        var tireKm: Int64?
        var tireEveryKm: Int64 = 50_000
        var tireEveryMonths = 48
    }

    /// 홈과 차계부에 보여줄 알림 한 줄. days 가 음수면 지난 날.
    struct Due: Identifiable { var key: String; var emoji: String; var title: String; var detail: String; var days: Int?; var action: String?
        var id: String { key } }

    struct Report { var kmPerLiter: Double?; var wonPerKm: Int64?; var avgFuelPrice: Int64?; var yearTotal: Int64 }

    @Published private(set) var entries: [Entry] = []
    @Published private(set) var schedule = Schedule()

    private let defaults = UserDefaults.standard
    private init() { load() }

    private func load() {
        if let d = defaults.data(forKey: "car_book_entries"), let e = try? JSONDecoder().decode([Entry].self, from: d) { entries = sorted(e) }
        if let d = defaults.data(forKey: "car_book_schedule"), let s = try? JSONDecoder().decode(Schedule.self, from: d) { schedule = s }
    }

    private func sorted(_ l: [Entry]) -> [Entry] { l.sorted { $0.date != $1.date ? $0.date > $1.date : $0.id > $1.id } }

    private func saveEntries() { defaults.set(try? JSONEncoder().encode(entries), forKey: "car_book_entries") }

    // MARK: 날짜
    static let seoul = TimeZone(identifier: "Asia/Seoul")!
    static let dayFormat: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.timeZone = seoul; f.dateFormat = "yyyy-MM-dd"; f.isLenient = false; return f
    }()
    static func today() -> String { dayFormat.string(from: Date()) }
    static func date(_ s: String) -> Date? { dayFormat.date(from: s) }
    static func addMonths(_ s: String, _ m: Int) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = seoul
        guard let d = date(s), let r = cal.date(byAdding: .month, value: m, to: d) else { return s }
        return dayFormat.string(from: r)
    }
    static func daysUntil(_ s: String?) -> Int? {
        guard let s, let d = date(s), let t = date(today()) else { return nil }
        return Int((d.timeIntervalSince(t) / 86_400).rounded())
    }
    static func pretty(_ s: String) -> String {
        let p = s.split(separator: "-")
        guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]) else { return s }
        return "\(p[0].suffix(2)).\(m).\(d)"
    }
    static func newId() -> String { String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) }
    static func num(_ v: Int64) -> String { v.formatted() }

    // MARK: 기록
    func add(_ e: Entry) {
        entries = sorted(entries.filter { $0.id != e.id } + [e])
        saveEntries()
        // 엔진오일을 갈았다고 적으면 다음 교체 일정도 그 날짜로 맞춰요
        if e.oil, schedule.oilDate == nil || e.date >= schedule.oilDate! {
            var s = schedule; s.oilDate = e.date; s.oilKm = e.odometer ?? s.oilKm; setSchedule(s)
        }
    }

    func delete(_ id: String) { entries.removeAll { $0.id == id }; saveEntries() }

    func monthTotals(_ month: String) -> [(Kind, Int64)] {
        var m: [Kind: Int64] = [:]
        for e in entries where e.date.hasPrefix(month) { m[e.kind, default: 0] += e.amount }
        return m.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    var lastOdometer: Int64? { entries.filter { $0.odometer != nil }.max { $0.date < $1.date }?.odometer }

    // MARK: 일정
    func setSchedule(_ s: Schedule) {
        schedule = s
        defaults.set(try? JSONEncoder().encode(s), forKey: "car_book_schedule")
        scheduleReminders()
    }

    /// 정기검사는 만료일 90일 전부터 만료일 뒤 31일까지 받을 수 있어요(2025년 기준).
    var dues: [Due] {
        let s = schedule
        var out: [Due] = []
        if let end = s.insuranceEnd {
            let d = Self.daysUntil(end)
            let detail: String = {
                guard let d else { return end }
                if d < 0 { return "만기일이 \(-d)일 지났어요. 보험 상태를 꼭 확인하세요" }
                if d <= 30 { return "만기 \(d)일 전이에요. 갱신 전에 보험료를 비교해 보세요" }
                return "\(Self.pretty(end)) 만기"
            }()
            out.append(Due(key: "insurance", emoji: "🛡️", title: "자동차보험 만기", detail: detail, days: d,
                           action: d.map { (0...30).contains($0) } == true ? "보험료 비교" : nil))
        }
        if let end = s.inspectionEnd {
            let d = Self.daysUntil(end)
            let detail: String = {
                guard let d else { return end }
                if d < -31 { return "검사 기간이 지났어요. 과태료가 붙을 수 있어요" }
                if d < 0 { return "만료일이 지났어요. \(31 + d)일 안에 받으세요" }
                if d <= 90 { return "지금 검사받을 수 있어요 (만료 \(d)일 전)" }
                return "\(Self.pretty(end)) 만료 · 90일 전부터 받을 수 있어요"
            }()
            out.append(Due(key: "inspection", emoji: "✅", title: "자동차 정기검사", detail: detail, days: d,
                           action: d.map { $0 <= 90 } == true ? "검사소 찾기" : nil))
        }
        if let last = s.oilDate { out.append(partDue("oil", "🛢️", "엔진오일 교체", last, s.oilKm, s.oilEveryKm, s.oilEveryMonths, near: 1_000, late: "교체 시기가 %d일 지났어요")) }
        if let last = s.tireDate { out.append(partDue("tire", "🛞", "타이어 교체", last, s.tireKm, s.tireEveryKm, s.tireEveryMonths, near: 3_000, late: "교체 시기가 %d일 지났어요. 마모 상태를 확인하세요")) }
        return out.sorted { ($0.days ?? .max) < ($1.days ?? .max) }
    }

    private func partDue(_ key: String, _ emoji: String, _ title: String, _ last: String, _ km: Int64?, _ everyKm: Int64, _ everyMonths: Int,
                         near: Int64, late: String) -> Due {
        let byDate = Self.addMonths(last, everyMonths)
        let dDate = Self.daysUntil(byDate)
        let kmLeft: Int64? = (km != nil && lastOdometer != nil) ? km! + everyKm - lastOdometer! : nil
        let detail: String
        if let k = kmLeft, k <= 0 { detail = "교체 주행거리를 \(Self.num(-k))km 넘었어요" }
        else if let d = dDate, d < 0 { detail = String(format: late, -d) }
        else if let k = kmLeft, k < near { detail = "\(Self.num(k))km 남았어요" }
        else { detail = "다음 교체 \(Self.pretty(byDate))" + (kmLeft.map { " 또는 \(Self.num($0))km 뒤" } ?? "") }
        let urgent = (kmLeft.map { $0 < near } ?? false) || (dDate.map { $0 <= 30 } ?? false)
        return Due(key: key, emoji: emoji, title: title, detail: detail, days: (kmLeft.map { $0 <= 0 } ?? false) ? -1 : dDate,
                   action: urgent ? "정비소 찾기" : nil)
    }

    /// 연비·1km당 기름값·올해 쓴 돈. 주유 기록에 주행거리·주유량이 있어야 연비가 나와요.
    var report: Report {
        let year = String(Self.today().prefix(4))
        let yearTotal = entries.filter { $0.date.hasPrefix(year) }.reduce(Int64(0)) { $0 + $1.amount }
        let fuels = entries.filter { $0.kind == .fuel && $0.odometer != nil && ($0.liters ?? 0) > 0 }.sorted { $0.odometer! < $1.odometer! }
        var kml: Double?, wonKm: Int64?
        if fuels.count >= 2 {
            let dist = Double(fuels.last!.odometer! - fuels.first!.odometer!)
            let rest = fuels.dropFirst()
            let liters = rest.reduce(0.0) { $0 + ($1.liters ?? 0) }
            let won = rest.reduce(Int64(0)) { $0 + $1.amount }
            if dist > 0 && liters > 0 { kml = dist / liters; wonKm = Int64(Double(won) / dist) }
        }
        let priced = Array(entries.filter { $0.kind == .fuel && ($0.liters ?? 0) > 0 }.prefix(6))
        let avg: Int64? = priced.isEmpty ? nil : Int64(Double(priced.reduce(Int64(0)) { $0 + $1.amount }) / priced.reduce(0.0) { $0 + ($1.liters ?? 0) })
        return Report(kmPerLiter: kml, wonPerKm: wonKm, avgFuelPrice: avg, yearTotal: yearTotal)
    }

    // MARK: 알림 (보험 D-30/D-7/D-1, 정기검사 D-90/D-30/D-7, 엔진오일·타이어 교체일 — 오전 10시)
    func scheduleReminders() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["carbook-ins-30", "carbook-ins-7", "carbook-ins-1", "carbook-insp-90",
                                                                   "carbook-insp-30", "carbook-insp-7", "carbook-oil", "carbook-tire"])
        guard PushCenter.isEnabled("carbook") else { return }
        let s = schedule
        var items: [(String, String, String, String)] = []   // id, date, title, body
        if let end = s.insuranceEnd {
            for d in [30, 7, 1] {
                items.append(("carbook-ins-\(d)", Self.addDays(end, -d), "🛡️ 자동차보험 만기 \(d)일 전", "갱신하기 전에 보험료를 비교해 보세요. 차계부에서 확인할 수 있어요"))
            }
        }
        if let end = s.inspectionEnd {
            items.append(("carbook-insp-90", Self.addDays(end, -90), "✅ 이제 정기검사를 받을 수 있어요", "만료일 뒤 31일이 지나면 과태료가 붙어요. 가까운 검사소를 찾아보세요"))
            for d in [30, 7] {
                items.append(("carbook-insp-\(d)", Self.addDays(end, -d), "✅ 정기검사 만료 \(d)일 전", "만료일 뒤 31일이 지나면 과태료가 붙어요. 가까운 검사소를 찾아보세요"))
            }
        }
        if let last = s.oilDate { items.append(("carbook-oil", Self.addMonths(last, s.oilEveryMonths), "🛢️ 엔진오일 교체 시기예요", "차계부에서 교체 일정을 확인해 보세요")) }
        if let last = s.tireDate { items.append(("carbook-tire", Self.addMonths(last, s.tireEveryMonths), "🛞 타이어 교체 시기예요", "차계부에서 교체 일정을 확인해 보세요")) }
        let today = Self.today()
        var cal = Calendar(identifier: .gregorian); cal.timeZone = Self.seoul
        for (id, day, title, body) in items where day > today {
            guard let d = Self.date(day) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: d); comps.hour = 10; comps.timeZone = Self.seoul
            let content = UNMutableNotificationContent(); content.title = title; content.body = body; content.sound = .default
            content.userInfo = ["target": "carbook"]
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }

    static func addDays(_ s: String, _ n: Int) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = seoul
        guard let d = date(s), let r = cal.date(byAdding: .day, value: n, to: d) else { return s }
        return dayFormat.string(from: r)
    }
}
