import SwiftUI

/// 홈·혜택에서 여는 전체 화면들
struct BenefitScreenView: View {
    let screen: BenefitScreen
    @ObservedObject private var store = RewardsStore.shared

    var body: some View {
        Group {
            switch screen {
            case .attendance: AttendanceScreen()
            case .steps: StepsScreen()
            case .roulette: RouletteScreen()
            case .exchange: ExchangeView()
            case .orders: OrdersLoader()
            case .history: HistoryView(entries: store.account.entries)
            }
        }
        .overlay(alignment: .bottom) { ToastView(text: $store.toast).padding(.bottom, 40) }
    }
}

/// 내 상품함을 바로 열 때 (주문 목록을 먼저 불러옴)
struct OrdersLoader: View {
    @State private var catalog: Catalog?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            if let c = catalog { OrdersView(orders: c.orders, items: c.items) }
            else {
                VStack { BackHeader(title: "내 상품함") { dismiss() }; Spacer(); ProgressView(); Spacer() }
                    .background(Brand.surface.ignoresSafeArea())
            }
        }.task { catalog = (try? await RewardsAPI().catalog()) ?? Catalog() }
    }
}

// MARK: - 출석 (안드로이드 출석 도장판: 노란 화면 + 30일 지그재그)
struct AttendanceScreen: View {
    @ObservedObject private var store = RewardsStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let a = store.account
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        BackHeader { dismiss() }
                        Emo("calendar", 84).padding(.top, 2)
                        Text("매일 출석 체크하고 포인트 받기").font(.pd(22, .bold)).foregroundStyle(Brand.dark).padding(.top, 14)
                        Text("연속 출석 \(a.attendanceStreak)일차").font(.pd(15, .bold)).foregroundStyle(Brand.dark)
                            .padding(.horizontal, 20).frame(height: 42).background(Capsule().fill(.white)).padding(.top, 14)
                    }.padding(.bottom, 64)
                    board(a).padding(.horizontal, 16).padding(.top, -40)
                    Text("출석 이벤트는 차있지이 운영하며 Apple은 후원사가 아니고 관련이 없습니다.")
                        .font(.pd(11)).foregroundStyle(Brand.muted).padding(16)
                }
            }
            .background { VStack(spacing: 0) { Brand.yellow.frame(height: 420); Brand.page }.ignoresSafeArea() }
            VStack(spacing: 8) {
                if a.attendanceBrokenStreak > 0 && !a.claimed {
                    Button { Task { await store.attendance(restore: true) } } label: {
                        Text("광고 보고 \(a.attendanceBrokenStreak)일 기록 지키기").font(.pd(15, .bold)).foregroundStyle(Brand.dark)
                            .frame(maxWidth: .infinity, minHeight: 48).box(Brand.softYellow, 14)
                    }.buttonStyle(.plain)
                }
                YellowButton(title: a.claimed ? "오늘 출석 완료 · 내일 또 만나요" : "출석하고 \(a.attendancePoints)P 받기",
                             enabled: !a.claimed && a.attendanceEnabled && !store.busy.contains("attendance"), height: 58) {
                    Task { await store.attendance() }
                }
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
            .background(Color.white.ignoresSafeArea(edges: .bottom))
        }
        .task { await store.load() }
    }

    private func board(_ a: RewardAccount) -> some View {
        let doneCount = a.claimed ? a.attendanceCycleDay : max(0, a.attendanceCycleDay - 1)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("출석 도장").font(.pd(19, .bold)).foregroundStyle(Brand.text)
                Spacer()
                (Text("🔥 ") + Text("\(a.attendanceStreak)").font(.pd(20, .heavy)).foregroundColor(Color(hex: 0xE5A50A))
                 + Text(" / 30일").font(.pd(16, .bold)).foregroundColor(Brand.muted))
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: 0xE8EAEE))
                    Capsule().fill(Brand.yellow).frame(width: g.size.width * CGFloat(min(30, doneCount)) / 30)
                }
            }.frame(height: 8).padding(.top, 16)
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { row in
                    let days = (1...3).map { row * 3 + $0 }
                    let ordered: [Int] = row % 2 == 0 ? days : Array(days.reversed())
                    HStack(spacing: 0) {
                        ForEach(Array(ordered.enumerated()), id: \.offset) { i, d in
                            if i > 0 { dots(horizontal: true) }
                            stamp(d, done: d <= doneCount, bonus: a.streakBonuses[d])
                        }
                    }
                    if row < 9 {
                        HStack {
                            if row % 2 == 1 {
                                dots(horizontal: false).frame(width: 74)
                                Spacer()
                            } else {
                                Spacer()
                                dots(horizontal: false).frame(width: 74)
                            }
                        }
                    }
                }
            }.padding(.top, 22)
        }
        .padding(22)
        .box(.white, 24)
    }

    private func stamp(_ day: Int, done: Bool, bonus: Int64?) -> some View {
        ZStack {
            if done {
                Circle().fill(LinearGradient(colors: [Color(hex: 0xF9D65C), Color(hex: 0xE9B92F)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0xC99A10).opacity(0.35), radius: 3, y: 2)
                Emo("bolt", 40).opacity(0.9)
            } else {
                Circle().fill(Color(hex: 0xE9EBEF))
                VStack(spacing: 0) {
                    Text("\(day)").font(.pd(22, .bold)).foregroundStyle(Color(hex: 0xA9B0BB))
                    if let bonus { Text("+\(bonus)P").font(.pd(10, .bold)).foregroundStyle(Color(hex: 0xE5A50A)) }
                }
            }
        }.frame(width: 74, height: 74)
    }

    private func dots(horizontal: Bool) -> some View {
        Group {
            if horizontal {
                HStack(spacing: 4) { ForEach(0..<9, id: \.self) { _ in Circle().fill(Color(hex: 0xDADDE3)).frame(width: 4, height: 4) } }
                    .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 4) { ForEach(0..<2, id: \.self) { _ in Circle().fill(Color(hex: 0xDADDE3)).frame(width: 4, height: 4) } }
                    .frame(height: 22)
            }
        }
    }
}

// MARK: - 만보기 + 하루 3번
struct StepsScreen: View {
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var steps = StepCounter.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let a = store.account
        let next = a.stepTiers.first { !$0.claimed }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackHeader { dismiss() }.padding(.horizontal, -8)
                VStack(spacing: 10) {
                    Emo("shoe", 84)
                    Text("오늘 걸음").font(.pd(15, .bold)).foregroundStyle(Color(hex: 0x5C4A00))
                    (Text(steps.todaySteps.formatted()).font(.pd(44, .heavy)) + Text(" 걸음").font(.pd(20, .heavy)))
                        .foregroundStyle(Brand.dark)
                    if !steps.isAvailable {
                        Text("이 기기에서는 걸음 수를 셀 수 없어요.").font(.pd(13)).foregroundStyle(Brand.muted)
                    } else if !steps.authorized {
                        Button { steps.start() } label: {
                            Text("동작 및 피트니스 권한 허용하기").font(.pd(14, .bold)).foregroundStyle(Brand.dark)
                                .padding(.horizontal, 16).frame(height: 40).background(Capsule().fill(.white))
                        }.buttonStyle(.plain)
                    }
                }.frame(maxWidth: .infinity).padding(.bottom, 10)

                if a.stepsEnabled {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("만보기 · 1,000걸음마다 적립").font(.pd(17, .bold)).foregroundStyle(Brand.text)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color(hex: 0xE8EAEE))
                                Capsule().fill(Brand.yellow).frame(width: g.size.width * CGFloat(min(steps.todaySteps, 10_000)) / 10_000)
                                Emo("car", 28).offset(x: max(0, g.size.width * CGFloat(min(steps.todaySteps, 10_000)) / 10_000 - 14), y: -18)
                            }
                        }.frame(height: 10).padding(.top, 18)
                        HStack { Text("0"); Spacer(); Text("5,000"); Spacer(); Text("10,000") }.font(.pd(12)).foregroundStyle(Brand.muted)
                        if let next {
                            YellowButton(title: steps.todaySteps >= next.steps ? "\(next.steps.formatted())걸음 \(next.points)P 적립받기" : "\(next.steps.formatted())걸음 달성하면 \(next.points)P",
                                         enabled: steps.todaySteps >= next.steps && !store.busy.contains("tier-\(next.steps)")) {
                                Task { await store.stepTier(next, steps: steps.todaySteps) }
                            }
                        } else {
                            Text("오늘 걸음 포인트를 모두 받았어요 🎉").font(.pd(14)).foregroundStyle(Brand.muted)
                        }
                    }.padding(20).box()
                }

                if !a.stepSlots.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("하루 3번 받기").font(.pd(17, .bold)).foregroundStyle(Brand.text).padding(.bottom, 6)
                        ForEach(a.stepSlots) { slot in
                            let now = a.serverHour
                            let open = now >= slot.start && now < slot.end
                            let missed = now >= slot.end && !slot.claimed
                            HStack(spacing: 14) {
                                Emo("bolt", 30).frame(width: 46, height: 46).box(open && !slot.claimed ? Brand.softYellow : Color(hex: 0xF3F5F8), 14)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("\(slot.start)시 ~ \(slot.end)시").font(.pd(12)).foregroundStyle(Brand.muted)
                                    Text("\(slot.points)P").font(.pd(16, .bold)).foregroundStyle(Brand.text)
                                }
                                Spacer()
                                PillButton(title: slot.claimed ? "완료" : missed ? "광고 보고 받기" : open ? "받기" : "\(slot.start)시부터",
                                           active: !slot.claimed && (open || missed) && !store.busy.contains("slot-\(slot.id)")) {
                                    Task { await store.stepSlot(slot, restore: missed) }
                                }
                            }.frame(minHeight: 72)
                        }
                    }.padding(.horizontal, 20).padding(.vertical, 14).box()
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 30)
        }
        .background { VStack(spacing: 0) { Brand.yellow.frame(height: 330); Brand.page }.ignoresSafeArea() }
        .task { steps.start(); await store.load() }
    }
}

// MARK: - 행운 룰렛 (안드로이드: 크림 배경 + 파스텔 판 + 빨간 핀)
struct RouletteScreen: View {
    @ObservedObject private var store = RewardsStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var angle: Double = 0
    @State private var result: Int64?
    private let colors: [UInt32] = [0xF9D86B, 0xFCEFB9, 0xCDD8FA, 0xF8CBC6, 0xFCEFB9, 0xC8EBD6, 0xF9D86B, 0xCDD8FA]

    var body: some View {
        let a = store.account
        let prizes = a.roulettePrizes.isEmpty ? [1, 3, 5, 10, 30, 100] : a.roulettePrizes
        let canBonus = a.rouletteSpun && a.rouletteBonusEnabled && !a.rouletteBonusSpun
        let maxPrize = prizes.max() ?? 100
        VStack(spacing: 0) {
            BackHeader { dismiss() }
            Text("매일 하는 행운 룰렛").font(.pd(28, .bold)).foregroundStyle(Brand.dark).padding(.top, 20)
            Text("하루 한 번, 최대 \(maxPrize)P의 주인공이 되어 보세요!").font(.pd(15)).foregroundStyle(Brand.muted).padding(.top, 10)
            ZStack {
                Circle().fill(.white).shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                ForEach(0..<16, id: \.self) { i in
                    Circle().fill(Color(hex: i % 2 == 0 ? 0xF5C842 : 0xFCE7A0)).frame(width: 9, height: 9)
                        .offset(y: -150).rotationEffect(.degrees(Double(i) * 22.5))
                }
                ZStack {
                    ForEach(prizes.indices, id: \.self) { i in
                        let step = 360.0 / Double(prizes.count)
                        Wedge(start: .degrees(Double(i) * step - 90), end: .degrees(Double(i + 1) * step - 90))
                            .fill(Color(hex: colors[i % colors.count]))
                        Wedge(start: .degrees(Double(i) * step - 90), end: .degrees(Double(i + 1) * step - 90))
                            .stroke(.white, lineWidth: 3)
                        Text("\(prizes[i])P").font(.pd(24, .heavy))
                            .foregroundStyle(prizes[i] == maxPrize ? Color(hex: 0xB4561B) : Brand.dark)
                            .offset(y: -88).rotationEffect(.degrees(Double(i) * step + step / 2))
                    }
                }
                .frame(width: 272, height: 272).rotationEffect(.degrees(angle))
                Circle().fill(.white).frame(width: 92, height: 92).overlay(Circle().stroke(Color(hex: 0xF5C842), lineWidth: 5))
                Emo("bolt", 56)
            }
            .frame(width: 320, height: 320)
            .overlay(alignment: .top) {
                VStack(spacing: -4) {
                    Circle().fill(Color(hex: 0xEF5B57)).frame(width: 30, height: 30).overlay(Circle().fill(.white).frame(width: 11, height: 11))
                    Image(systemName: "triangle.fill").font(.system(size: 14)).foregroundStyle(Color(hex: 0xEF5B57)).rotationEffect(.degrees(180))
                }.offset(y: -10)
            }
            .padding(.top, 36)
            if let result { Text("\(result)P 당첨!").font(.pd(26, .heavy)).foregroundStyle(Brand.dark).padding(.top, 16) }
            YellowButton(title: !a.rouletteSpun ? "무료로 돌리기" : canBonus ? "광고 보고 한 번 더 돌리기" : "내일 다시 돌릴 수 있어요",
                         enabled: (!a.rouletteSpun || canBonus) && !store.busy.contains("roulette"), height: 58) {
                Task {
                    guard let r = await store.spin(bonus: canBonus) else { return }
                    result = nil
                    let step = 360.0 / Double(prizes.count)
                    let target = 360 * 5 + (360 - (Double(max(0, r.index)) * step + step / 2))
                    withAnimation(.timingCurve(0.1, 0.8, 0.2, 1, duration: 3.5)) { angle = angle - angle.truncatingRemainder(dividingBy: 360) + target }
                    try? await Task.sleep(nanoseconds: 3_600_000_000)
                    result = r.amount
                    await store.load()
                }
            }
            .padding(.horizontal, 20).padding(.top, 30)
            Text("하루 1회 무료 · 광고 보면 1회 더").font(.pd(14)).foregroundStyle(Brand.muted).padding(.top, 14)
            Spacer()
            Text("룰렛 이벤트는 차있지이 운영하며 Apple은 후원사가 아니고 이벤트와 관련이 없습니다.")
                .font(.pd(11)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).padding(.horizontal, 24).padding(.bottom, 10)
        }
        .background(Color(hex: 0xFEF9EA).ignoresSafeArea())
        .task { await store.load() }
    }
}
