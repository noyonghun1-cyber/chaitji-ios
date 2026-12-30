import SwiftUI
import UserNotifications

/// 차계부 탭 (안드로이드 CarBookScreen 그대로): 달마다 쓴 돈 → 내 차 살림 리포트 → 차 관리 일정 → 최근 기록 → 알아두면 돈 되는 운전 팁
struct CarBookView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var book = CarBook.shared
    @State private var month = String(CarBook.today().prefix(7))
    @State private var showAll = false
    @State private var editing: EntryDraft?
    @State private var part: PartKind?
    @State private var datePick: DatePick?
    @State private var deleting: CarBook.Entry?
    @State private var tip: ChargeTip?

    struct EntryDraft: Identifiable { let id = UUID(); var old: CarBook.Entry?; var preset: CarBook.Kind? }
    enum PartKind: String, Identifiable { case oil, tire; var id: String { rawValue } }
    struct DatePick: Identifiable { let id = UUID(); var title: String; var key: String; var current: String? }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                head
                monthCard
                section("내 차 살림 리포트", note: nil)
                reportCard
                section("차 관리 일정", note: "알림 받기")
                dueCard
                HStack {
                    Text("최근 기록").font(.pd(17, .bold)).foregroundStyle(Brand.text)
                    Spacer()
                    if book.entries.count > 5 {
                        Button { showAll.toggle() } label: {
                            Text(showAll ? "접기" : "전체 \(book.entries.count)건 ›").font(.pd(13, .bold)).foregroundStyle(Brand.muted)
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 4).padding(.top, 24).padding(.bottom, 10)
                list
                YellowButton(title: "＋ 기록 추가") { editing = EntryDraft() }.padding(.top, 14)
                (Text("알아두면 ") + Text("돈 되는").foregroundColor(Color(hex: 0x326BFA)) + Text(" 운전 팁"))
                    .font(.pd(19, .heavy)).foregroundStyle(Brand.text).padding(.horizontal, 4).padding(.top, 30).padding(.bottom, 10)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(ChargeTip.all) { t in Button { tip = t } label: { ChargeTipCard(tip: t) }.buttonStyle(.plain) }
                    }.padding(.trailing, 16)
                }.padding(.trailing, -16)
                Text("기록은 이 폰에 저장돼요. 앱을 지우면 기록도 함께 지워져요.").font(.pd(12)).foregroundStyle(Brand.muted)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, 18)
            }
            .padding(.horizontal, 16).padding(.bottom, 32)
        }
        .background(Brand.page.ignoresSafeArea())
        .sheet(item: $editing) { d in EntryEditor(old: d.old, preset: d.preset).font(.pd(15)) }
        .sheet(item: $part) { p in PartEditor(kind: p).font(.pd(15)) }
        .sheet(item: $datePick) { p in
            DateSheet(title: p.title, current: p.current, canClear: p.current != nil) { new in
                var s = book.schedule
                if p.key == "insurance" { s.insuranceEnd = new } else { s.inspectionEnd = new }
                book.setSchedule(s)
                if new != nil { requestNotifications() }
            }.presentationDetents([.medium])
        }
        .fullScreenCover(item: $tip) { t in ChargeTipArticle(tip: t) { tip = nil }.environmentObject(router).font(.pd(15)).swipeBack { tip = nil } }
        .overlay {
            if let e = deleting {
                BrandDialog(title: "이 기록을 지울까요?", cancel: "취소", confirm: "지우기", onCancel: { deleting = nil },
                            onConfirm: { book.delete(e.id); deleting = nil }) {
                    Text("\(CarBook.pretty(e.date)) \(e.kind.label) \(e.amount.formatted())원\n지운 기록은 되돌릴 수 없어요.")
                        .font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                }
            }
        }
    }

    private func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // MARK: 제목 + 달 바꾸기
    private var head: some View {
        HStack(spacing: 0) {
            Text("차계부").font(.pd(24, .heavy)).foregroundStyle(Brand.text)
            Spacer()
            Button { month = String(CarBook.addMonths(month + "-01", -1).prefix(7)) } label: {
                Text("‹").font(.pd(22, .bold)).foregroundStyle(Brand.muted).frame(width: 36, height: 36)
            }.accessibilityLabel("이전 달")
            Text("\(month.prefix(4))년 \(Int(month.suffix(2)) ?? 0)월").font(.pd(14, .bold)).foregroundStyle(Brand.muted)
            Button {
                let next = String(CarBook.addMonths(month + "-01", 1).prefix(7))
                if next <= String(CarBook.today().prefix(7)) { month = next }
            } label: {
                Text("›").font(.pd(22, .bold)).foregroundStyle(Brand.muted).frame(width: 36, height: 36)
            }.accessibilityLabel("다음 달")
        }.padding(.leading, 4).padding(.top, 14).padding(.bottom, 12)
    }

    // MARK: 이번 달
    private var monthCard: some View {
        let isNow = month == String(CarBook.today().prefix(7))
        let m = Int(month.suffix(2)) ?? 0
        let totals = book.monthTotals(month)
        let sum = totals.reduce(Int64(0)) { $0 + $1.1 }
        let prev = book.monthTotals(String(CarBook.addMonths(month + "-01", -1).prefix(7))).reduce(Int64(0)) { $0 + $1.1 }
        let note: String = sum == 0 && prev == 0 ? "주유·충전·세차·정비 비용을 적어 보세요"
            : prev == 0 ? "\(m)월 기록" : sum >= prev ? "지난달보다 \((sum - prev).formatted())원 더 썼어요" : "지난달보다 \((prev - sum).formatted())원 아꼈어요"
        return VStack(alignment: .leading, spacing: 0) {
            Text(isNow ? "이번 달 차에 쓴 돈" : "\(m)월에 차에 쓴 돈").font(.pd(14, .bold)).foregroundStyle(Brand.muted)
            Text("\(sum.formatted())원").font(.pd(30, .heavy)).foregroundStyle(Brand.text).padding(.top, 8)
            Text(note).font(.pd(13)).foregroundStyle(Brand.muted).padding(.top, 6)
            if sum > 0 {
                VStack(spacing: 0) {
                    ForEach(totals.map { $0.0 }, id: \.self) { kind in
                        let v = totals.first { $0.0 == kind }?.1 ?? 0
                        HStack(spacing: 0) {
                            Text("\(kind.emoji) \(kind.label)").font(.pd(13, .bold)).foregroundStyle(Brand.text).frame(width: 104, alignment: .leading)
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xE9EBEF))
                                    RoundedRectangle(cornerRadius: 6).fill(Brand.yellow).frame(width: g.size.width * max(0.04, CGFloat(v) / CGFloat(sum)))
                                }
                            }.frame(height: 10)
                            Text("\(v.formatted())원").font(.pd(13, .bold)).foregroundStyle(Brand.text).frame(width: 86, alignment: .trailing)
                        }.padding(.vertical, 5)
                    }
                }.padding(.top, 14)
            }
            HStack(spacing: 8) {
                ForEach([CarBook.Kind.fuel, .charge, .repair, .wash, .etc]) { k in
                    Button { editing = EntryDraft(preset: k) } label: {
                        VStack(spacing: 6) {
                            Text(k == .etc ? "＋" : k.emoji).font(.pd(22, .bold)).frame(height: 27)
                            Text(k == .etc ? "기타" : k.label).font(.pd(13, .bold))
                        }
                        .foregroundStyle(Brand.text)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).box(Brand.page, 14)
                    }.buttonStyle(.plain).accessibilityLabel("\(k.label) 기록")
                }
            }.padding(.top, 16)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).box(.white, 20)
    }

    private func section(_ title: String, note: String?) -> some View {
        HStack {
            Text(title).font(.pd(17, .bold)).foregroundStyle(Brand.text)
            Spacer()
            if let note { Text("🔔 \(note)").font(.pd(12.5, .bold)).foregroundStyle(Brand.muted) }
        }.padding(.horizontal, 4).padding(.top, 24).padding(.bottom, 10)
    }

    // MARK: 리포트
    private var reportCard: some View {
        let r = book.report
        let year: String = r.yearTotal >= 10_000_000 ? "\((r.yearTotal / 10_000).formatted())만원"
            : r.yearTotal >= 100_000 ? String(format: "%.1f만원", Double(r.yearTotal) / 10_000).replacingOccurrences(of: ".0만", with: "만")
            : "\(r.yearTotal.formatted())원"
        return VStack(spacing: 14) {
            HStack(spacing: 0) {
                stat("평균 연비", r.kmPerLiter.map { String(format: "%.1fkm/L", $0) } ?? "-")
                Rectangle().fill(Brand.line).frame(width: 1, height: 34)
                stat("1km당 기름값", r.wonPerKm.map { "\($0.formatted())원" } ?? "-")
                Rectangle().fill(Brand.line).frame(width: 1, height: 34)
                stat("올해 쓴 돈", year)
            }
            Group {
                if let avg = r.avgFuelPrice {
                    Button { router.openMap("gas") } label: {
                        Text("💡 최근 주유 단가는 평균 L당 \(avg.formatted())원이에요. 지도에서 최저가 주유소를 찾아 보세요  최저가 보기 ›")
                    }.buttonStyle(.plain)
                } else {
                    Text("💡 주유할 때 주유량(L)과 누적 주행거리를 함께 적으면 연비와 1km당 기름값을 계산해 드려요")
                }
            }
            .font(.pd(13, .bold)).foregroundStyle(Brand.text).lineSpacing(3).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading).padding(12).box(Brand.softYellow, 12).padding(.horizontal, 10)
        }
        .padding(.horizontal, 8).padding(.vertical, 16).box(.white, 20)
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(spacing: 4) {
            Text(t).font(.pd(12)).foregroundStyle(Brand.muted)
            Text(v).font(.pd(17, .bold)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }

    // MARK: 관리 일정
    private var dueCard: some View {
        let dues = Dictionary(uniqueKeysWithValues: book.dues.map { ($0.key, $0) })
        let s = book.schedule
        return VStack(spacing: 0) {
            dueRow(dues["insurance"], "🛡️", "자동차보험 만기일", "만기 한 달 전에 보험료 비교를 알려드려요") {
                datePick = DatePick(title: "보험 만기일", key: "insurance", current: s.insuranceEnd)
            }
            divider
            dueRow(dues["inspection"], "✅", "정기검사 만료일", "자동차등록증 뒷면이나 안내 문자에 있어요") {
                datePick = DatePick(title: "정기검사 만료일", key: "inspection", current: s.inspectionEnd)
            }
            divider
            dueRow(dues["oil"], "🛢️", "엔진오일 교체", "마지막으로 간 날짜를 적으면 다음 교체를 알려드려요") { part = .oil }
            divider
            dueRow(dues["tire"], "🛞", "타이어 교체", "마지막 교체일을 적으면 다음 교체를 알려드려요") { part = .tire }
        }
        .padding(4).box(.white, 20)
    }

    private var divider: some View { Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1).padding(.horizontal, 14) }

    private func dueRow(_ due: CarBook.Due?, _ emoji: String, _ title: String, _ empty: String, edit: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Text(emoji).font(.system(size: 22)).frame(width: 36, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.pd(15, .bold)).foregroundStyle(Brand.text)
                Text(due?.detail ?? empty).font(.pd(12.5))
                    .foregroundStyle(due != nil && (due?.days ?? 99) <= 30 ? Color(hex: 0xD9480F) : Brand.muted).lineSpacing(2)
            }
            Spacer(minLength: 6)
            if let due, let action = due.action {
                PillButton(title: action, active: true) {
                    switch due.key {
                    case "insurance": router.showInsurance = true
                    case "inspection": router.openMap("inspect")
                    default: router.openMap("repair")
                    }
                }
            } else if let d = due?.days {
                DdayChip(days: d)
            } else {
                Text("등록").font(.pd(13, .bold)).foregroundStyle(Brand.blue).padding(.horizontal, 6)
            }
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 14).frame(minHeight: 64)
        .contentShape(Rectangle()).onTapGesture(perform: edit)
    }

    // MARK: 최근 기록
    @ViewBuilder private var list: some View {
        if book.entries.isEmpty {
            VStack(spacing: 6) {
                Text("🧾").font(.system(size: 34))
                Text("아직 기록이 없어요").font(.pd(15, .bold)).foregroundStyle(Brand.text).padding(.top, 2)
                Text("주유하거나 세차한 날, 금액만 적어도 충분해요").font(.pd(13)).foregroundStyle(Brand.muted)
            }.frame(maxWidth: .infinity).padding(.vertical, 22).box(.white, 20)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(book.entries.prefix(showAll ? 200 : 5))) { e in
                    HStack(spacing: 12) {
                        Text(e.kind.emoji).font(.system(size: 20)).frame(width: 40, height: 40).box(Brand.page, 12)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(e.memo.isEmpty ? e.kind.label : e.memo).font(.pd(15, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                            Text(subline(e)).font(.pd(12.5)).foregroundStyle(Brand.muted).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text("\(e.amount.formatted())원").font(.pd(15, .heavy)).foregroundStyle(Brand.text)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .onTapGesture { editing = EntryDraft(old: e) }
                    .contextMenu { Button("지우기", role: .destructive) { deleting = e } }
                }
            }.padding(4).box(.white, 20)
            Text("기록을 길게 누르면 지울 수 있어요").font(.pd(12)).foregroundStyle(Brand.muted).frame(maxWidth: .infinity).padding(.top, 10)
        }
    }

    private func subline(_ e: CarBook.Entry) -> String {
        var p = [CarBook.pretty(e.date)]
        if !e.memo.isEmpty { p.append(e.kind.label) }
        if let l = e.liters { p.append("\(trim(l))L") }
        if let o = e.odometer { p.append("\(o.formatted())km") }
        if e.oil { p.append("엔진오일") }
        return p.joined(separator: " · ")
    }
}

private func trim(_ d: Double) -> String { d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int64(d)) : String(format: "%.1f", d) }

private struct FieldLabel: View {
    let text: String
    var body: some View { Text(text).font(.pd(13, .bold)).foregroundStyle(Brand.muted).padding(.top, 16) }
}

private struct InputBox: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var body: some View {
        TextField(placeholder, text: $text).font(.pd(16)).keyboardType(keyboard)
            .padding(.horizontal, 14).padding(.vertical, 12).box(Brand.page, 12).padding(.top, 6)
    }
}

private struct SheetHeader: View {
    let title: String
    let close: () -> Void
    var body: some View {
        HStack {
            Text(title).font(.pd(20, .heavy)).foregroundStyle(Brand.text)
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(Brand.muted).frame(width: 40, height: 40)
            }.accessibilityLabel("닫기")
        }.padding(.horizontal, 20).padding(.top, 14)
    }
}

/// 날짜 고르기 (yyyy-MM-dd 문자열)
private struct DateSheet: View {
    let title: String
    let current: String?
    var canClear = false
    let done: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: title) { dismiss() }
            DatePicker("", selection: $date, displayedComponents: .date).datePickerStyle(.wheel).labelsHidden()
                .environment(\.locale, Locale(identifier: "ko_KR")).environment(\.timeZone, CarBook.seoul)
            YellowButton(title: "저장") { done(CarBook.dayFormat.string(from: date)); dismiss() }.padding(.horizontal, 20)
            if canClear {
                Button { done(nil); dismiss() } label: { Text("일정 지우기").font(.pd(14, .bold)).foregroundStyle(Brand.muted).padding(12) }
            }
            Spacer(minLength: 0)
        }
        .onAppear { if let c = current, let d = CarBook.date(c) { date = d } }
    }
}

/// 기록 추가·고치기
private struct EntryEditor: View {
    let old: CarBook.Entry?
    let preset: CarBook.Kind?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var book = CarBook.shared
    @State private var kind = CarBook.Kind.fuel
    @State private var date = Date()
    @State private var amount = ""
    @State private var liters = ""
    @State private var odo = ""
    @State private var memo = ""
    @State private var oil = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: old == nil ? "기록 추가" : "기록 고치기") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("무엇에 썼나요?").font(.pd(14, .bold)).foregroundStyle(Brand.muted).padding(.top, 8)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(CarBook.Kind.allCases) { k in
                            let on = k == kind
                            Button { kind = k } label: {
                                VStack(spacing: 3) { Text(k.emoji); Text(k.label).lineLimit(1).minimumScaleFactor(0.8) }
                                    .font(.pd(12.5, on ? .heavy : .bold)).foregroundStyle(on ? Brand.text : Color(hex: 0x5B6574))
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .box(on ? Brand.softYellow : Brand.page, 14, stroke: on ? Brand.yellow : nil, width: 2)
                            }.buttonStyle(.plain)
                        }
                    }.padding(.top, 10)
                    FieldLabel(text: "날짜")
                    DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date).labelsHidden()
                        .environment(\.locale, Locale(identifier: "ko_KR")).environment(\.timeZone, CarBook.seoul).padding(.top, 6)
                    FieldLabel(text: "금액 (원)")
                    InputBox(placeholder: "0", text: $amount, keyboard: .numberPad)
                    if kind == .fuel {
                        FieldLabel(text: "주유량 (L, 선택)")
                        InputBox(placeholder: "", text: $liters, keyboard: .decimalPad)
                    }
                    FieldLabel(text: "누적 주행거리 (km, 선택)")
                    InputBox(placeholder: "", text: $odo, keyboard: .numberPad)
                    FieldLabel(text: "메모 (선택)")
                    InputBox(placeholder: "", text: $memo)
                    if kind == .repair {
                        Toggle(isOn: $oil) { Text("엔진오일을 갈았어요 (다음 교체 알림에 써요)").font(.pd(14)) }.tint(Brand.dark).padding(.top, 12)
                    }
                    if let error { Text(error).font(.pd(13)).foregroundStyle(.red).padding(.top, 10) }
                    YellowButton(title: "저장") { save() }.padding(.top, 22)
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .onAppear {
            kind = old?.kind ?? preset ?? .fuel
            if let o = old {
                date = CarBook.date(o.date) ?? Date(); amount = String(o.amount)
                liters = o.liters.map { trim($0) } ?? ""; memo = o.memo; oil = o.oil
            }
            odo = (old?.odometer ?? book.lastOdometer).map { String($0) } ?? ""
        }
    }

    private func save() {
        guard let won = Int64(amount.replacingOccurrences(of: ",", with: "")), won > 0, won <= 100_000_000 else { error = "금액을 입력해 주세요."; return }
        book.add(CarBook.Entry(id: old?.id ?? CarBook.newId(), kind: kind, date: CarBook.dayFormat.string(from: date), amount: won,
                               odometer: Int64(odo), liters: kind == .fuel ? Double(liters) : nil,
                               memo: String(memo.trimmingCharacters(in: .whitespaces).prefix(40)), oil: kind == .repair && oil))
        RewardsStore.shared.toast = old == nil ? "기록했어요." : "고쳤어요."
        dismiss()
    }
}

/// 엔진오일·타이어 교체 일정
private struct PartEditor: View {
    let kind: CarBookView.PartKind
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var book = CarBook.shared
    @State private var date = Date()
    @State private var km = ""
    @State private var every = ""
    @State private var months = ""

    private var isOil: Bool { kind == .oil }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: isOil ? "엔진오일 교체" : "타이어 교체") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    FieldLabel(text: isOil ? "마지막으로 간 날짜" : "마지막으로 교체한 날짜")
                    DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date).labelsHidden()
                        .environment(\.locale, Locale(identifier: "ko_KR")).environment(\.timeZone, CarBook.seoul).padding(.top, 6)
                    FieldLabel(text: "그때 주행거리 (km, 선택)")
                    InputBox(placeholder: "", text: $km, keyboard: .numberPad)
                    FieldLabel(text: "교체 주기 (km)")
                    InputBox(placeholder: "", text: $every, keyboard: .numberPad)
                    FieldLabel(text: "교체 주기 (개월)")
                    InputBox(placeholder: "", text: $months, keyboard: .numberPad)
                    Text(isOil ? "교체 주기는 차량 설명서 기준이 가장 정확해요. 짧은 거리를 자주 다니면 더 짧게 잡아 주세요."
                         : "보통 4~5년 또는 4~5만km마다 갈아요. 홈 깊이가 1.6mm 아래로 닳으면 주기와 상관없이 바로 바꿔야 해요.")
                        .font(.pd(12.5)).foregroundStyle(Brand.muted).lineSpacing(3).padding(.top, 12)
                    YellowButton(title: "저장") { save() }.padding(.top, 20)
                    if (isOil ? book.schedule.oilDate : book.schedule.tireDate) != nil {
                        Button { clear() } label: {
                            Text("일정 지우기").font(.pd(14, .bold)).foregroundStyle(Brand.muted).frame(maxWidth: .infinity).padding(.vertical, 14)
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .onAppear {
            let s = book.schedule
            let d = isOil ? s.oilDate : s.tireDate
            date = d.flatMap(CarBook.date) ?? Date()
            km = (isOil ? s.oilKm : s.tireKm).map { String($0) } ?? ""
            every = String(isOil ? s.oilEveryKm : s.tireEveryKm)
            months = String(isOil ? s.oilEveryMonths : s.tireEveryMonths)
        }
    }

    private func save() {
        var s = book.schedule
        let day = CarBook.dayFormat.string(from: date)
        if isOil {
            s.oilDate = day; s.oilKm = Int64(km)
            s.oilEveryKm = min(50_000, max(1_000, Int64(every) ?? 10_000)); s.oilEveryMonths = min(36, max(1, Int(months) ?? 12))
        } else {
            s.tireDate = day; s.tireKm = Int64(km)
            s.tireEveryKm = min(150_000, max(5_000, Int64(every) ?? 50_000)); s.tireEveryMonths = min(120, max(6, Int(months) ?? 48))
        }
        book.setSchedule(s)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        dismiss()
    }

    private func clear() {
        var s = book.schedule
        if isOil { s.oilDate = nil; s.oilKm = nil } else { s.tireDate = nil; s.tireKm = nil }
        book.setSchedule(s); dismiss()
    }
}
