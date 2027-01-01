import SwiftUI
import CoreMotion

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
            case .scratch: ScratchView()
            case .invite: InviteView()
            case .shopping: ShoppingView()
            case .coupons: DealsView()
            case .inquiry: InquiryView()
            case .push: PushSettingsView()
            case .puppy: PuppyView()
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

// MARK: - 공통: 안드로이드 RewardsUi 색과 팝업

private enum RU {
    static let yellow = Color(hex: 0xFFCA05)
    static let yellowDeep = Color(hex: 0xF2B800)
    static let yellowSoft = Color(hex: 0xFFF6D1)
    static let ink = Color(hex: 0x141A24)
    static let muted = Color(hex: 0x7B8494)
    static let page = Color(hex: 0xF4F6FA)
    static let gray = Color(hex: 0xE9EBEF)
    static let offText = Color(hex: 0x8A94A3)
}

/// 안드로이드 RewardsUi.fullScreen 의 위쪽 줄: 뒤로 + 제목 17 + (오른쪽 칩)
private struct ScreenBar<Right: View>: View {
    var title = ""
    var close: () -> Void
    @ViewBuilder var right: () -> Right
    var body: some View {
        HStack(spacing: 0) {
            Button(action: close) {
                Image(systemName: "arrow.left").font(.system(size: 21, weight: .medium)).foregroundStyle(RU.ink).frame(width: 48, height: 48)
            }.accessibilityLabel("닫기")
            Text(title).font(.pd(17, .bold)).foregroundStyle(RU.ink)
            Spacer()
            right()
        }.padding(.leading, 4).padding(.trailing, 12).padding(.vertical, 4)
    }
}

/// 안드로이드 RewardsUi.popup: 제목 → 그림 → 회색 안내 → (노란 버튼) → 회색 버튼
struct RewardPopup: Identifiable {
    enum Art { case emo(String), image(String), confetti }
    let id = UUID()
    var title: String
    var art: Art
    var note: String?
    var primary: String?
    var onPrimary: () -> Void = {}
    var secondary = "확인했어요"
    var onSecondary: () -> Void = {}
}

struct RewardPopupView: View {
    let spec: RewardPopup
    let close: () -> Void
    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { close(); spec.onSecondary() }
            VStack(spacing: 0) {
                Text(spec.title).font(.pd(20, .bold)).foregroundStyle(RU.ink).multilineTextAlignment(.center).lineSpacing(4)
                Group {
                    switch spec.art {
                    case .emo(let n): Emo(n, 96)
                    case .image(let n): Image(n).resizable().scaledToFit().frame(width: 96, height: 96)
                    case .confetti: ConfettiArt()
                    }
                }.frame(width: 140, height: 120).padding(.top, 16).padding(.bottom, 8)
                if let note = spec.note {
                    Text(note).font(.pd(14, .bold)).foregroundStyle(Color(hex: 0x3D4553)).multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.horizontal, 16).padding(.vertical, 10).box(RU.page, 12).padding(.bottom, 14)
                }
                if let p = spec.primary {
                    bigButton(p, RU.yellow) { close(); spec.onPrimary() }.padding(.bottom, 8)
                }
                bigButton(spec.secondary, Color(hex: 0xF0F2F5)) { close(); spec.onSecondary() }
            }
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 18)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white))
            .padding(.horizontal, 28)
        }
        .transition(.opacity)
    }

    private func bigButton(_ t: String, _ bg: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.pd(16, .bold)).foregroundStyle(RU.ink).frame(maxWidth: .infinity, minHeight: 54).box(bg, 14)
        }.buttonStyle(.plain)
    }
}

/// 안드로이드 ConfettiArt: 노란 고깔 + 색종이 (코드로 그림)
struct ConfettiArt: View {
    var body: some View {
        Canvas { c, size in
            let s = min(size.width, size.height)
            let ox = (size.width - s) / 2, oy = (size.height - s) / 2
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + s * x, y: oy + s * y) }
            var cone = Path()
            cone.move(to: pt(0.14, 0.90)); cone.addLine(to: pt(0.36, 0.42)); cone.addLine(to: pt(0.62, 0.68)); cone.closeSubpath()
            c.fill(cone, with: .color(RU.yellow))
            c.drawLayer { l in
                l.clip(to: cone)
                for i in 0...4 {
                    let t = 0.30 + CGFloat(i) * 0.13
                    var line = Path(); line.move(to: pt(t - 0.30, 0.93)); line.addLine(to: pt(t + 0.10, 0.40))
                    l.stroke(line, with: .color(RU.ink), lineWidth: s * 0.035)
                }
            }
            let colors: [UInt32] = [0xFF6B6B, 0x4D7CFE, 0x22C55E, 0xFFCA05, 0xA855F7, 0xFF9F1C]
            let bits: [(CGFloat, CGFloat)] = [(0.62, 0.20), (0.74, 0.32), (0.86, 0.18), (0.52, 0.10), (0.80, 0.52), (0.68, 0.44), (0.92, 0.40), (0.44, 0.24)]
            for (i, b) in bits.enumerated() {
                let p = pt(b.0, b.1)
                let col = Color(hex: colors[i % colors.count])
                if i % 2 == 0 {
                    c.drawLayer { l in
                        l.translateBy(x: p.x, y: p.y); l.rotate(by: .degrees(Double(i) * 37))
                        l.fill(Path(roundedRect: CGRect(x: -s * 0.035, y: -s * 0.012, width: s * 0.07, height: s * 0.024), cornerRadius: s * 0.01), with: .color(col))
                    }
                } else {
                    c.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.022, y: p.y - s * 0.022, width: s * 0.044, height: s * 0.044)), with: .color(col))
                }
            }
            var swirl = Path()
            swirl.move(to: pt(0.50, 0.46)); swirl.addCurve(to: pt(0.64, 0.26), control1: pt(0.56, 0.30), control2: pt(0.70, 0.36))
            c.stroke(swirl, with: .color(Color(hex: 0x4D7CFE)), style: StrokeStyle(lineWidth: s * 0.03, lineCap: .round))
        }
    }
}

/// 아래에 붙어 있는 큰 버튼 줄 (흰 바탕 + 위 그림자)
private struct PinnedBar: View {
    let title: String
    let active: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.pd(16, .bold)).foregroundStyle(active ? RU.ink : RU.offText)
                .frame(maxWidth: .infinity, minHeight: 56).box(active ? RU.yellow : RU.gray, 14)
        }
        .buttonStyle(.plain).disabled(!active)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Color.white.shadow(color: .black.opacity(0.08), radius: 6, y: -2).ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - 출석 (안드로이드 AttendanceBoard 그대로)
struct AttendanceScreen: View {
    @EnvironmentObject var session: SessionStore
    @ObservedObject private var store = RewardsStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var popup: RewardPopup?
    @State private var claiming = false
    @State private var lastFilled = -1
    @State private var justStamped: Int?

    var body: some View {
        let a = store.account
        let loggedIn = session.isLoggedIn
        let filled = loggedIn && a.attendanceStreak > 0 ? a.attendanceCycleDay : 0
        let finalBonus = a.streakBonuses[30] ?? a.streakBonuses.max { $0.key < $1.key }?.value
        let active = loggedIn && a.attendanceEnabled && !a.claimed && !claiming
        VStack(spacing: 0) {
            ScreenBar(close: { dismiss() }) { EmptyView() }
            ScrollView {
                VStack(spacing: 0) {
                    // 노란 히어로
                    VStack(spacing: 0) {
                        Emo("calendar", 68)
                        Text(finalBonus != nil ? "매일 출석하고 최대 \(finalBonus!.ko)P 더 받기" : "매일 출석 체크하고 포인트 받기")
                            .font(.pd(20, .bold)).foregroundStyle(RU.ink).multilineTextAlignment(.center).padding(.top, 14)
                        Text(!loggedIn ? "로그인하면 출석 기록이 저장돼요" : a.attendanceStreak > 0 ? "연속 출석 \(a.attendanceStreak)일차" : "오늘부터 연속 출석 시작")
                            .font(.pd(14, .bold)).foregroundStyle(RU.ink)
                            .padding(.horizontal, 16).padding(.vertical, 9).background(Capsule().fill(.white)).padding(.top, 14)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 54)
                    .background(RU.yellow)

                    board(a, filled: filled)
                        .padding(.horizontal, 16).padding(.top, -34)

                    Text("하루라도 빠지면 연속 기록이 1일부터 다시 시작돼요.\n30일을 채우면 도장판이 새로 시작돼요.")
                        .font(.pd(12)).foregroundStyle(RU.muted).multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.horizontal, 20).padding(.top, 18)
                    Text("출석 이벤트는 차있지가 운영하며 Apple은 후원사가 아니고 관련이 없습니다.")
                        .font(.pd(11)).foregroundStyle(RU.muted).multilineTextAlignment(.center)
                        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 32)
                }
            }
            .background(RU.page)
            PinnedBar(title: !loggedIn ? "로그인하고 출석하기" : !a.attendanceEnabled ? "출석 적립은 곧 열려요"
                      : a.claimed ? "오늘 출석 완료 · 내일 또 만나요" : claiming ? "출석하는 중…" : "출석하고 +\(a.attendancePoints)P 받기",
                      active: active || !loggedIn) {
                if !loggedIn { session.showLogin = true } else { checkIn(a) }
            }
        }
        .background(RU.yellow.ignoresSafeArea(edges: .top))
        .overlay { if let p = popup { RewardPopupView(spec: p) { withAnimation { popup = nil } } } }
        .task { await store.load(); lastFilled = filled }
        .onChange(of: filled) { new in
            if lastFilled >= 0 && new > lastFilled { justStamped = new }
            lastFilled = new
        }
    }

    /// 출석 버튼: 하루 빠졌으면 먼저 "기록 지키기"를 물어봄 (안드로이드 onCheckIn)
    private func checkIn(_ a: RewardAccount) {
        guard a.attendanceEnabled, !a.claimed, !claiming else { return }
        if a.attendanceBrokenStreak > 0 {
            withAnimation {
                popup = RewardPopup(title: "앗, 어제 출석을 놓쳤어요", art: .emo("calendar"),
                                    note: "지금까지 연속 \(a.attendanceBrokenStreak)일 기록이 있어요.\n광고를 보면 기록을 이어갈 수 있어요",
                                    primary: "광고 보고 기록 지키기", onPrimary: { claim(restore: true) },
                                    secondary: "새로 시작할게요", onSecondary: { claim(restore: false) })
            }
        } else { claim(restore: false) }
    }

    private func claim(restore: Bool) {
        claiming = true
        Task {
            let r = await store.attendance(restore: restore, quiet: true)
            claiming = false
            guard let r else { return }
            // 새 도장이 먼저 찍힌 뒤 축하 팝업
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let title = r.restored ? "연속 \(r.streak)일\n기록을 지켰어요!" : r.streak <= 1 ? "오늘부터 새롭게\n1일차 시작!" : "연속 \(r.streak)일째\n출석 성공!"
            let note = r.bonus > 0 ? "출석 \(r.amount)P + 연속 보너스 \(r.bonus)P\n모두 적립됐어요!"
                : r.streak <= 1 ? "시작이 반이에요!\n오늘 \(r.amount)P가 적립됐어요" : "꾸준함이 최고예요!\n오늘 \(r.amount)P가 적립됐어요"
            withAnimation { popup = RewardPopup(title: title, art: .confetti, note: note, onSecondary: {
                Task { try? await Task.sleep(nanoseconds: 600_000_000); ReviewAsk.maybeAsk() }
            }) }
        }
    }

    private func board(_ a: RewardAccount, filled: Int) -> some View {
        let cell: CGFloat = 60
        return VStack(spacing: 0) {
            HStack {
                Text("출석 도장").font(.pd(17, .bold)).foregroundStyle(RU.ink)
                Spacer()
                (Text("🔥 ") + Text("\(filled)").font(.pd(17.5, .bold)).foregroundColor(Color(hex: 0xE5A100)) + Text(" / 30일"))
                    .font(.pd(14, .bold)).foregroundStyle(RU.muted)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(RU.gray)
                    Capsule().fill(RU.yellow).frame(width: g.size.width * CGFloat(max(1, filled)) / 30)
                }
            }.frame(height: 6).padding(.top, 12).padding(.bottom, 18)
            ForEach(0..<10, id: \.self) { r in
                let days = (1...3).map { r * 3 + $0 }
                let ordered = r % 2 == 0 ? days : Array(days.reversed())
                HStack(spacing: 0) {
                    ForEach(Array(ordered.enumerated()), id: \.offset) { i, day in
                        if i > 0 { DotLine(vertical: false).frame(height: 4) }
                        Stamp(day: day, filled: filled, claimedToday: a.claimed, bonus: a.streakBonuses[day], pop: justStamped == day)
                            .frame(width: cell, height: cell)
                    }
                }
                if r < 9 {
                    HStack(spacing: 0) {
                        if r % 2 == 0 { Spacer() }
                        DotLine(vertical: true).frame(width: 4, height: 18).frame(width: cell)
                        if r % 2 == 1 { Spacer() }
                    }.frame(height: 18)
                }
            }
            if !a.streakBonuses.isEmpty {
                Text(a.streakBonuses.sorted { $0.key < $1.key }.map { "연속 \($0.key)일 +\($0.value.ko)P" }.joined(separator: " · ") + "!")
                    .font(.pd(15, .bold)).foregroundStyle(Color(hex: 0x8A6400)).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.horizontal, 12).padding(.vertical, 14).box(RU.yellowSoft, 14)
                    .padding(.top, 22)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 20)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white).shadow(color: .black.opacity(0.05), radius: 6, y: 2))
    }

    /// 도장 하나: 찍힘(노란 그라데이션 + 번개) / 오늘(흰 원 + 노란 테두리, 두근두근) / 남은 날(회색 숫자)
    private struct Stamp: View {
        let day: Int, filled: Int, claimedToday: Bool
        let bonus: Int64?
        let pop: Bool
        @State private var pulse = false
        @State private var popped = false

        var body: some View {
            let stamped = day <= filled
            let next = day == filled + 1 && !claimedToday
            ZStack(alignment: .topTrailing) {
                ZStack {
                    if stamped {
                        Circle().fill(LinearGradient(colors: [Color(hex: 0xFFD84D), RU.yellowDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: .black.opacity(0.15), radius: 2, y: 1.5)
                        Emo("bolt", 30)
                    } else {
                        Circle().fill(next ? Color.white : RU.gray)
                            .overlay { if next { Circle().stroke(RU.yellowDeep, lineWidth: 2) } }
                        Text("\(day)").font(.pd(18, .bold)).foregroundStyle(next ? RU.ink : Color(hex: 0xA3AAB6))
                    }
                }
                .padding(3)
                .scaleEffect(next && pulse ? 1.1 : (pop && !popped ? 0.2 : 1))
                .rotationEffect(.degrees(pop && !popped ? -25 : 0))
                if let bonus, !stamped {
                    Text("+\(bonus.ko)").font(.pd(10, .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 2).background(Capsule().fill(Color(hex: 0xFF7A1A)))
                        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                }
            }
            .accessibilityLabel(stamped ? "\(day)일차 출석 완료" : "\(day)일차")
            .onAppear {
                if next { withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true } }
                if pop { withAnimation(.spring(response: 0.5, dampingFraction: 0.45).delay(0.15)) { popped = true } }
            }
        }
    }

    /// 도장 사이 점선
    private struct DotLine: View {
        let vertical: Bool
        var body: some View {
            Canvas { c, size in
                let dot: CGFloat = 2
                let len = vertical ? size.height : size.width
                var t = dot * 2
                while t < len - dot {
                    let p = vertical ? CGPoint(x: size.width / 2, y: t) : CGPoint(x: t, y: size.height / 2)
                    let r = dot / 1.2
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xD3D7DE)))
                    t += dot * 3
                }
            }
        }
    }
}

// MARK: - 만보기 (안드로이드 StepsScreen 그대로: 도로 위 자동차 → 두 버튼 → 시트(하루 3번·칼로리·7일·단계 보상))
struct StepsScreen: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var steps = StepCounter.shared
    @Environment(\.dismiss) private var dismiss
    @State private var popup: RewardPopup?
    @State private var week: [(String, Int)] = []

    var body: some View {
        let a = store.account
        let loggedIn = session.isLoggedIn && store.loaded
        let today = steps.todaySteps
        let tiers = a.stepsEnabled ? a.stepTiers.sorted { $0.steps < $1.steps } : []
        let next = tiers.first { !$0.claimed }
        let reachable = tiers.filter { !$0.claimed && today >= $0.steps }
        let adLeft = a.adDailyLimit - a.adCount
        let adActive = loggedIn && a.adsEnabled && adLeft > 0
        VStack(spacing: 0) {
            ScreenBar(title: "만보기", close: { dismiss() }) {
                Button { dismiss(); router.screen = .history } label: {
                    Text(loggedIn ? "⚡ \(a.balance.ko)P  ›" : session.isLoggedIn ? "확인 중" : "로그인 전").font(.pd(14, .bold)).foregroundStyle(RU.ink)
                        .padding(.leading, 12).padding(.trailing, 14).padding(.vertical, 7).background(Capsule().fill(.white))
                }.buttonStyle(.plain)
            }
            ScrollView {
                VStack(spacing: 0) {
                    WalkScene(tiers: tiers, steps: today, known: steps.authorized || today > 0).frame(height: 250)
                    buttons(a, loggedIn: loggedIn, today: today, next: next, reachable: reachable)
                    sheet(a, loggedIn: loggedIn, today: today, tiers: tiers, next: next)
                }
            }
            .background(VStack(spacing: 0) { RU.yellow.frame(height: 400); RU.page })
            PinnedBar(title: !loggedIn || !a.adsEnabled ? "광고 적립 오픈 전" : adActive ? "광고 보고 포인트 적립" : "오늘 광고 적립을 모두 받았어요",
                      active: adActive) { Task { await store.watchAd() } }
        }
        .background(RU.yellow.ignoresSafeArea(edges: .top))
        .overlay { if let p = popup { RewardPopupView(spec: p) { withAnimation { popup = nil } } } }
        .overlay { if let p = store.slotOffer { RewardPopupView(spec: p) { withAnimation { store.slotOffer = nil } } } }
        .onDisappear { store.slotOffer = nil }
        .task {
            steps.start()
            await store.load()
            week = await StepsScreen.lastWeek(today: steps.todaySteps)
        }
        .onChange(of: steps.todaySteps) { v in if !week.isEmpty { week[week.count - 1].1 = max(week[week.count - 1].1, v) } }
    }

    // ----- 두 버튼: 한 개씩 받기 / 한 번에 받기 (AD) -----
    private func buttons(_ a: RewardAccount, loggedIn: Bool, today: Int, next: StepTier?, reachable: [StepTier]) -> some View {
        let left: (String, Bool, () -> Void) = {
            if !steps.isAvailable { return ("걸음 센서 미지원", false, {}) }
            if !steps.authorized && today == 0 { return ("걸음 세기 허용하기", true, { steps.start() }) }
            if !session.isLoggedIn { return ("로그인하고 받기", true, { session.showLogin = true }) }
            if !a.stepsEnabled { return ("만보기 적립 오픈 전", false, {}) }
            guard let next else { return ("오늘 만보 달성!", false, {}) }
            if today >= next.steps {
                let busy = store.busy.contains("tier-\(next.steps)")
                return ("한 개씩 받기", !busy, { Task { await store.stepTier(next, steps: today) } })
            }
            return ("\((next.steps - today).ko)걸음 더 걸으면 받을 수 있어요", false, {})
        }()
        let allActive = reachable.count >= 2 && a.adsEnabled && loggedIn
        return HStack(alignment: .bottom, spacing: 8) {
            Button(action: left.2) {
                Text(left.0).font(.pd(left.0.count > 12 ? 13 : 16, .bold)).foregroundStyle(left.1 ? RU.ink : Color(hex: 0x8A7A3A))
                    .multilineTextAlignment(.center).padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 54).box(left.1 ? .white : Color(hex: 0xFFE27A), 14)
            }.buttonStyle(.plain).disabled(!left.1).layoutPriority(1.25)
            Button { Task { await store.claimAllTiers(reachable, steps: today) } } label: {
                Text("한 번에 받기").font(.pd(16, .bold)).foregroundStyle(allActive ? RU.ink : Color(hex: 0x8A7A3A))
                    .frame(maxWidth: .infinity, minHeight: 54).box(allActive ? RU.yellowSoft : Color(hex: 0xFFE27A), 14)
                    .overlay(alignment: .top) {
                        Text("AD").font(.pd(10, .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 3).background(Capsule().fill(RU.ink)).offset(y: -8)
                    }
            }.buttonStyle(.plain).disabled(!allActive).frame(width: (UIScreen.main.bounds.width - 40) / 2.25)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 22)
    }

    // ----- 시트 -----
    private func sheet(_ a: RewardAccount, loggedIn: Bool, today: Int, tiers: [StepTier], next: StepTier?) -> some View {
        VStack(spacing: 12) {
            Capsule().fill(Color(hex: 0xD9DDE3)).frame(width: 40, height: 5).padding(.bottom, 2)
            if loggedIn && !a.stepSlots.isEmpty { slotCard(a) }
            kcalCard(today)
            chartCard
            tierCard(tiers, today: today, next: next)
            Text("걸음 수는 앱을 열 때 갱신돼요. 단계마다 하루 한 번 받을 수 있어요.")
                .font(.pd(12)).foregroundStyle(RU.muted).multilineTextAlignment(.center).padding(.horizontal, 12).padding(.top, 4)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 32)
        .frame(maxWidth: .infinity)
        .background(Corners(radius: 26, corners: [.topLeft, .topRight]).fill(RU.page))
    }

    private func card<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0, content: c)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white).shadow(color: .black.opacity(0.05), radius: 6, y: 2))
    }

    private func slotCard(_ a: RewardAccount) -> some View {
        let now = StepSlot.nowMinute
        return card {
            Text("하루 \(a.stepSlots.count)번 받아요").font(.pd(17, .bold)).foregroundStyle(RU.ink)
            Text("최대 \(a.stepSlots.reduce(Int64(0)) { $0 + $1.points + $1.adPoints }.ko)P" + (a.stepSlots.contains { $0.adPoints > 0 } ? " · 받고 나서 광고 보면 더 받아요" : ""))
                .font(.pd(13)).foregroundStyle(RU.muted)
                .padding(.top, 6).padding(.bottom, 16)
            HStack(alignment: .top, spacing: 0) {
                ForEach(a.stepSlots) { slot in
                    let state: Coin.State = slot.claimed ? .done : slot.isOpen(now) ? .ready : now >= slot.endMinute ? .missed : .locked
                    VStack(spacing: 0) {
                        Text("\(slot.points)P").font(.pd(15, .bold)).foregroundStyle(state == .ready ? RU.ink : Color(hex: 0xA3AAB6))
                        Coin(state: state).frame(width: 58, height: 58).padding(.top, 8).padding(.bottom, 10)
                        let label: (String, Color, Color) = {
                            if slot.adLeft { return ("광고 +\(slot.adPoints)P", RU.yellow, RU.ink) }
                            switch state {
                            case .done: return ("받음", Color(hex: 0xF0F2F5), RU.offText)
                            case .ready: return ("받기", RU.yellow, RU.ink)
                            case .missed: return ("\(slot.points)P 복구하기", Color(hex: 0xFFE4E6), Color(hex: 0xE5484D))
                            case .locked: return ("\(slot.startText) 오픈", Color(hex: 0xF0F2F5), RU.offText)
                            }
                        }()
                        Button {
                            if slot.adLeft { Task { await store.stepSlotAd(slot) }; return }
                            switch state {
                            case .ready: Task { await store.stepSlot(slot, restore: false) }
                            case .missed:
                                withAnimation {
                                    popup = RewardPopup(title: "앗, 시간을 놓쳤어요", art: .emo("calendar"),
                                                        note: "\(slot.rangeText) 보너스 \(slot.points)P를\n광고를 보면 다시 받을 수 있어요",
                                                        primary: "광고 보고 복구하기", onPrimary: { Task { await store.stepSlot(slot, restore: true) } },
                                                        secondary: "괜찮아요")
                                }
                            default: break
                            }
                        } label: {
                            Text(label.0).font(.pd(13, .bold)).foregroundStyle(label.2).lineLimit(1).minimumScaleFactor(0.8)
                                .padding(.horizontal, 8).padding(.vertical, 9).frame(minWidth: 84).box(label.1, 10)
                        }.buttonStyle(.plain).disabled(store.busy.contains("slot-\(slot.id)"))
                    }.frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func kcalCard(_ today: Int) -> some View {
        let kcal = Int(Double(today) * 0.04)
        return card {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("오늘 걸어서 \(kcal.ko) kcal").font(.pd(13)).foregroundStyle(RU.muted)
                    Text("\(Self.food(kcal)) 만큼 칼로리를 소모했어요").font(.pd(16, .bold)).foregroundStyle(RU.ink)
                }
                Spacer(minLength: 8)
                Emo("shoe", 44)
            }
        }
    }

    private var chartCard: some View {
        let walked = week.filter { $0.1 > 0 }
        let avg = walked.isEmpty ? 0 : walked.reduce(0) { $0 + $1.1 } / walked.count
        return card {
            Text("최근 7일 동안 하루").font(.pd(13)).foregroundStyle(RU.muted)
            Text("평균 \(avg.ko)걸음 걸었어요").font(.pd(16, .bold)).foregroundStyle(RU.ink).padding(.top, 6).padding(.bottom, 10)
            WeekChart(days: week).frame(height: 170)
        }
    }

    private func tierCard(_ tiers: [StepTier], today: Int, next: StepTier?) -> some View {
        let claimedCount = tiers.filter(\.claimed).count
        return card {
            Text("걸음 단계 보상").font(.pd(17, .bold)).foregroundStyle(RU.ink)
            Text(tiers.isEmpty ? "곧 열려요"
                 : "1,000걸음마다 \(tiers[0].points)P · 하루 최대 \(tiers.reduce(Int64(0)) { $0 + $1.points }.ko)P · \(claimedCount)/\(tiers.count) 받음")
                .font(.pd(13)).foregroundStyle(RU.muted).padding(.top, 6).padding(.bottom, 16)
            ForEach(Array(stride(from: 0, to: tiers.count, by: 5)), id: \.self) { start in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(0..<5, id: \.self) { k in
                        if start + k < tiers.count {
                            let t = tiers[start + k]
                            let ready = !t.claimed && today >= t.steps && t == next
                            VStack(spacing: 6) {
                                Coin(state: t.claimed ? .done : ready ? .ready : .locked).frame(width: 44, height: 44)
                                Text(t.steps == 10_000 ? "1만" : t.steps % 1000 == 0 ? "\(t.steps / 1000)천" : t.steps.ko)
                                    .font(.pd(12, .bold)).foregroundStyle(ready ? RU.ink : RU.offText)
                            }.frame(maxWidth: .infinity)
                        } else { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                }.padding(.bottom, 12)
            }
        }
    }

    static func food(_ kcal: Int) -> String {
        switch kcal {
        case ..<15: return "젤리 한 알"
        case ..<40: return "사탕 한 개"
        case ..<80: return "초콜릿 한 조각"
        case ..<150: return "바나나 한 개"
        case ..<300: return "삼각김밥 한 개"
        default: return "밥 한 공기"
        }
    }

    /// 최근 7일 걸음 (아이폰은 건강 앱 걸음 기록을 바로 물어볼 수 있어요)
    static func lastWeek(today: Int) async -> [(String, Int)] {
        let names = ["일", "월", "화", "수", "목", "금", "토"]
        let cal = Calendar.seoul
        let start = cal.startOfDay(for: Date())
        let pedometer = CMPedometer()
        let canQuery = CMPedometer.isStepCountingAvailable() && CMPedometer.authorizationStatus() == .authorized
        var out: [(String, Int)] = []
        for back in stride(from: 6, through: 0, by: -1) {
            let from = cal.date(byAdding: .day, value: -back, to: start)!
            let to = back == 0 ? Date() : cal.date(byAdding: .day, value: 1, to: from)!
            var v = 0
            if canQuery {
                v = await withCheckedContinuation { cont in
                    pedometer.queryPedometerData(from: from, to: to) { d, _ in cont.resume(returning: d?.numberOfSteps.intValue ?? 0) }
                }
            }
            if back == 0 { v = max(v, today) }
            out.append((names[cal.component(.weekday, from: from) - 1], min(v, 100_000)))
        }
        return out
    }

    /// 노란 언덕 위 도로. 단계마다 정류장이 있고, 차는 "받은 단계" 수만큼 가 있다가 받을 때마다 한 칸씩 달려가요.
    private struct WalkScene: View {
        let tiers: [StepTier]
        let steps: Int
        let known: Bool
        @State private var carPos: CGFloat = -1
        @State private var from: CGFloat = 0
        @State private var to: CGFloat = 0
        @State private var driveStart: Date?
        @State private var driveDuration: Double = 1
        @State private var popStart: Date?
        @State private var popPoints: Int64 = 0

        private var claimed: Int { tiers.filter(\.claimed).count }

        var body: some View {
            TimelineView(.animation(minimumInterval: nil, paused: driveStart == nil && popStart == nil)) { ctx in
                Canvas { c, size in draw(c, size, now: ctx.date) }
            }
            .onAppear { carPos = CGFloat(claimed) }
            .onChange(of: claimed) { new in
                let old = carPos < 0 ? CGFloat(new) : currentPos(Date())
                guard CGFloat(new) > old else { carPos = CGFloat(new); return }
                from = old; to = CGFloat(new)
                driveDuration = Double(min(3, max(1, Int(to - from))))
                popPoints = tiers.filter(\.claimed).last?.points ?? 0
                driveStart = Date()
                DispatchQueue.main.asyncAfter(deadline: .now() + driveDuration) {
                    carPos = to; driveStart = nil; popStart = Date()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { popStart = nil }
                }
            }
            .accessibilityElement().accessibilityLabel(known ? "오늘 \(steps)걸음" : "걸음 확인 중")
        }

        private func driveT(_ now: Date) -> CGFloat? {
            guard let s = driveStart else { return nil }
            return min(1, max(0, CGFloat(now.timeIntervalSince(s) / driveDuration)))
        }

        private func currentPos(_ now: Date) -> CGFloat {
            guard let t = driveT(now) else { return max(0, carPos) }
            let e = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2   // ease-in-out
            return from + (to - from) * e
        }

        private func draw(_ c: GraphicsContext, _ size: CGSize, now: Date) {
            let w = size.width, h = size.height
            let roadY = h * 0.66
            func hill(_ x0: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ x1: CGFloat, _ col: UInt32) {
                var p = Path(); p.move(to: CGPoint(x: x0, y: roadY)); p.addQuadCurve(to: CGPoint(x: x1, y: roadY), control: CGPoint(x: cx, y: cy)); p.closeSubpath()
                c.fill(p, with: .color(Color(hex: col)))
            }
            hill(0, w * 0.22, h * 0.18, w * 0.48, 0xFFD84D)
            hill(w * 0.35, w * 0.70, h * 0.06, w * 1.05, 0xFFD23A)
            hill(0, w * 0.5, h * 0.45, w, 0xF5BE00)
            func tree(_ x: CGFloat, _ s: CGFloat) {
                let col = GraphicsContext.Shading.color(Color(hex: 0xE5A800))
                c.fill(Path(CGRect(x: x - s * 0.06, y: roadY - s * 0.35, width: s * 0.12, height: s * 0.35)), with: col)
                c.fill(Path(ellipseIn: CGRect(x: x - s * 0.32, y: roadY - s * 0.87, width: s * 0.64, height: s * 0.64)), with: col)
            }
            tree(w * 0.12, h * 0.30); tree(w * 0.90, h * 0.36); tree(w * 0.80, h * 0.24)

            let left = w * 0.10, right = w * 0.90
            var road = Path(); road.move(to: CGPoint(x: left, y: roadY)); road.addLine(to: CGPoint(x: right, y: roadY))
            c.stroke(road, with: .color(Color(hex: 0xFFF3B8)), lineWidth: 3)
            let stops = [0] + (tiers.isEmpty ? [1000, 2000, 3000] : tiers.map(\.steps))
            let n = CGFloat(max(1, stops.count - 1))
            func xOf(_ i: Int) -> CGFloat { left + (right - left) * CGFloat(i) / n }
            let pos = currentPos(now)
            let many = stops.count > 6
            for (i, s) in stops.enumerated() {
                let x = xOf(i)
                let passed = i > 0 && i <= Int(pos)
                let r: CGFloat = passed ? 6 : 5
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: roadY - r, width: r * 2, height: r * 2)), with: .color(passed ? Color(hex: 0xE5A100) : .white))
                if !many || i == 0 || i == stops.count - 1 || i == stops.count / 2 {
                    let label = s == 0 ? "0" : s == 10_000 ? "만보" : s.ko
                    c.draw(Text(label).font(.pd(13, .bold)).foregroundColor(RU.ink), at: CGPoint(x: x, y: roadY + 22))
                }
            }
            // 차: 달리는 중엔 통통 튀고 살짝 기울고 먼지가 나요
            let carX = left + (right - left) * min(1, max(0, pos / n))
            let carW: CGFloat = many ? 50 : 58, carH = carW * 0.8
            let t = driveT(now)
            let bounce: CGFloat = t.map { -abs(sin($0 * .pi * 7)) * 4 } ?? 0
            let tilt: Double = t.map { Double(sin($0 * .pi * 9)) * 3 } ?? 0
            if let t {
                for k in 0..<4 {
                    let age = (t * 6 + CGFloat(k) * 0.25).truncatingRemainder(dividingBy: 1)
                    let dx = carX - carW * 0.45 - age * 14, dy = roadY - 4 - age * 10, r = 3 + age * 5
                    c.fill(Path(ellipseIn: CGRect(x: dx - r, y: dy - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(Double(1 - age) * 0.67)))
                }
            }
            var carCtx = c
            carCtx.translateBy(x: carX, y: roadY); carCtx.rotate(by: .degrees(tilt))
            carCtx.draw(Image("ic_emo_car").resizable(), in: CGRect(x: -carW / 2, y: -carH + 4 + bounce, width: carW, height: carH))
            // 받은 정류장 ✓, 다음 정류장 동그라미
            for i in stride(from: 1, through: min(claimed, stops.count - 1), by: 1) {
                let x = xOf(i), s: CGFloat = 3
                var ck = Path(); ck.move(to: CGPoint(x: x - s, y: roadY)); ck.addLine(to: CGPoint(x: x - s * 0.2, y: roadY + s * 0.8)); ck.addLine(to: CGPoint(x: x + s * 1.1, y: roadY - s * 0.9))
                c.stroke(ck, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            if let ni = tiers.firstIndex(where: { !$0.claimed }) {
                let ready = steps >= tiers[ni].steps
                let x = xOf(ni + 1)
                c.stroke(Path(ellipseIn: CGRect(x: x - 9, y: roadY - 9, width: 18, height: 18)), with: .color(Color(hex: ready ? 0xE5A100 : 0xFFF3B8)), lineWidth: 3)
            }
            // 도착하면 "+NP" 동전이 위로 떠올라요
            if let ps = popStart, popPoints > 0 {
                let pt = min(1, CGFloat(now.timeIntervalSince(ps) / 0.9))
                let alpha = Double(1 - pt), scale = 0.7 + 0.5 * min(1, pt * 3)
                let cy = roadY - carH - 66 - pt * 46
                c.fill(Path(ellipseIn: CGRect(x: carX - 16 * scale, y: cy - 16 * scale, width: 32 * scale, height: 32 * scale)), with: .color(RU.yellow.opacity(alpha)))
                c.draw(Text("+\(popPoints)P").font(.pd(12 * scale, .bold)).foregroundColor(RU.ink.opacity(alpha)), at: CGPoint(x: carX, y: cy))
            }
            // 말풍선
            let txt = known ? "\(steps.ko)걸음" : "걸음 확인 중"
            let resolved = c.resolve(Text(txt).font(.pd(15, .bold)).foregroundColor(RU.ink))
            let tw = resolved.measure(in: size).width + 26
            let bx = min(max(carX, tw / 2 + 8), w - tw / 2 - 8)
            let by = roadY - carH - 30
            c.fill(Path(roundedRect: CGRect(x: bx - tw / 2, y: by - 19, width: tw, height: 38), cornerRadius: 19), with: .color(.white))
            var tail = Path(); tail.move(to: CGPoint(x: carX - 7, y: by + 17)); tail.addLine(to: CGPoint(x: carX + 7, y: by + 17)); tail.addLine(to: CGPoint(x: carX, y: by + 27)); tail.closeSubpath()
            c.fill(tail, with: .color(.white))
            c.draw(resolved, at: CGPoint(x: bx, y: by))
        }
    }

    private struct WeekChart: View {
        let days: [(String, Int)]
        var body: some View {
            Canvas { c, size in
                guard !days.isEmpty else { return }
                let w = size.width, h = size.height
                let labelH: CGFloat = 24, topH: CGFloat = 22
                let maxV = max(1000, days.map { $0.1 }.max() ?? 0)
                let slot = w / CGFloat(days.count), barW: CGFloat = 22
                for (i, d) in days.enumerated() {
                    let today = i == days.count - 1
                    let cx = slot * CGFloat(i) + slot / 2
                    let full = h - labelH - topH
                    let bh = max(10, full * CGFloat(d.1) / CGFloat(maxV))
                    c.fill(Path(roundedRect: CGRect(x: cx - barW / 2, y: h - labelH - bh, width: barW, height: bh), cornerRadius: barW / 2),
                           with: .color(today ? RU.yellow : Color(hex: 0xE6E9EE)))
                    c.draw(Text(d.0).font(.pd(12, today ? .bold : .regular)).foregroundColor(today ? RU.ink : RU.muted), at: CGPoint(x: cx, y: h - 10))
                    if today && d.1 > 0 {
                        c.draw(Text(d.1.ko).font(.pd(13, .bold)).foregroundColor(Color(hex: 0xC98F00)), at: CGPoint(x: cx, y: h - labelH - bh - 12))
                    }
                }
            }
        }
    }
}

/// 코드로 그린 P 동전: 받을 수 있음(금색) / 잠김(회색) / 받음(금색 + 초록 체크) / 놓침(회색 + 빨간 X)
struct Coin: View {
    enum State { case ready, locked, done, missed }
    let state: State
    var body: some View {
        Canvas { c, size in
            let r = min(size.width, size.height) / 2, cx = size.width / 2, cy = size.height / 2
            let gold = state == .ready || state == .done
            c.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Color(hex: gold ? 0xE5A100 : 0xC9CED6)))
            let ir = r * 0.86
            c.fill(Path(ellipseIn: CGRect(x: cx - ir, y: cy - r * 0.06 - ir, width: ir * 2, height: ir * 2)), with: .color(Color(hex: gold ? 0xFFCA05 : 0xDDE1E6)))
            c.draw(Text("P").font(.system(size: r * 0.95, weight: .bold)).foregroundColor(Color(hex: gold ? 0xB27C00 : 0xAEB4BD)), at: CGPoint(x: cx, y: cy - r * 0.04))
            let bx = cx + r * 0.62, by = cy + r * 0.62, br = r * 0.36
            if state == .missed {
                c.fill(Path(ellipseIn: CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)), with: .color(Color(hex: 0xE5484D)))
                let s = r * 0.15
                var x = Path(); x.move(to: CGPoint(x: bx - s, y: by - s)); x.addLine(to: CGPoint(x: bx + s, y: by + s))
                x.move(to: CGPoint(x: bx - s, y: by + s)); x.addLine(to: CGPoint(x: bx + s, y: by - s))
                c.stroke(x, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.10, lineCap: .round))
            }
            if state == .done {
                c.fill(Path(ellipseIn: CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)), with: .color(Color(hex: 0x22C55E)))
                var ck = Path(); ck.move(to: CGPoint(x: cx + r * 0.46, y: cy + r * 0.62)); ck.addLine(to: CGPoint(x: cx + r * 0.58, y: cy + r * 0.74))
                ck.addLine(to: CGPoint(x: cx + r * 0.80, y: cy + r * 0.50))
                c.stroke(ck, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.10, lineCap: .round))
            }
        }
    }
}

extension Calendar {
    static var seoul: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }
}

// MARK: - 행운 룰렛 (안드로이드 RouletteDialog 그대로: 크림 배경 + 색종이 + 파스텔 판 + 결과 화면)
struct RouletteScreen: View {
    @EnvironmentObject var session: SessionStore
    @ObservedObject private var store = RewardsStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var angle: Double = 0
    @State private var spinning = false
    @State private var failed = false
    @State private var result: (amount: Int64, already: Bool)?
    @State private var showOdds = false
    private let colors: [UInt32] = [0xFFD84D, 0xFFF1B8, 0xC9D8FF, 0xFFC9C2, 0xFFF1B8, 0xBDEBD3, 0xFFE08A, 0xE4D6FF]

    var body: some View {
        let a = store.account
        let prizes = a.roulettePrizes.isEmpty ? [1, 3, 5, 10, 30, 100] : a.roulettePrizes
        Group { if let r = result { resultPage(r, prizes: prizes, a: a) } else { wheelPage(a, prizes: prizes) } }
            .overlay {
                if showOdds {
                    BrandDialog(title: "행운룰렛 당첨 확률", confirm: "확인했어요", onCancel: { showOdds = false }, onConfirm: { showOdds = false }) {
                        VStack(spacing: 10) {
                            Text("한 번 돌릴 때마다 아래 확률로 하나가 나와요.").font(.pd(14)).foregroundStyle(RU.muted)
                            VStack(spacing: 8) {
                                ForEach(a.rouletteOdds, id: \.self) { o in DialogRow(label: "\(o.points.ko)P", value: "\(ScratchView.trim(o.percent))%", strong: true) }
                            }.padding(14).box(Color(hex: 0xF4F5F7), 14)
                        }
                    }
                }
            }
    }

    private func wheelPage(_ a: RewardAccount, prizes: [Int64]) -> some View {
        let bonusOn = a.rouletteBonusEnabled
        let canAgain = a.rouletteSpun && bonusOn && !a.rouletteBonusSpun
        let active = session.isLoggedIn && a.rouletteEnabled && (!a.rouletteSpun || canAgain) && !spinning
        let title: String = {
            if !session.isLoggedIn { return "로그인하고 돌리기" }
            if spinning { return "돌리는 중…" }
            if failed { return "다시 시도" }
            if !a.rouletteSpun { return "룰렛 돌리기" }
            if canAgain { return "광고 보고 한 번 더 돌리기" }
            return "오늘은 \(a.rouletteAmount.ko)P 당첨! 내일 또 만나요"
        }()
        return VStack(spacing: 0) {
            ScreenBar(close: { dismiss() }) { EmptyView() }
            ScrollView {
                VStack(spacing: 0) {
                    Text("매일 하는 행운 룰렛").font(.pd(24, .bold)).foregroundStyle(RU.ink)
                    Text("하루 한 번, 최대 \((prizes.max() ?? 0).ko)P의 주인공이 되어 보세요!").font(.pd(14)).foregroundStyle(RU.muted)
                        .multilineTextAlignment(.center).padding(.top, 10).padding(.bottom, 22)
                    ZStack(alignment: .top) {
                        Wheel(prizes: prizes, colors: colors).frame(width: 290, height: 290).rotationEffect(.degrees(angle))
                            .frame(width: 300, height: 310)
                        Pin().frame(width: 30, height: 40)
                    }
                    Button {
                        if !session.isLoggedIn { session.showLogin = true } else { spin(bonus: canAgain, prizes: prizes) }
                    } label: {
                        Text(title).font(.pd(17, .bold)).foregroundStyle(active || !session.isLoggedIn ? RU.ink : RU.offText)
                            .frame(maxWidth: .infinity, minHeight: 56).box(active || !session.isLoggedIn ? RU.yellow : RU.gray, 14)
                    }.buttonStyle(.plain).disabled(!(active || !session.isLoggedIn)).padding(.top, 22)
                    Text("하루 1회 무료" + (bonusOn ? " · 광고 보면 1회 더" : "")).font(.pd(13)).foregroundStyle(RU.muted).padding(.top, 12)
                    if !a.rouletteOdds.isEmpty {
                        Button { showOdds = true } label: {
                            Text("포인트는 즉시 적립돼요 · 확률 안내").font(.pd(12)).foregroundStyle(Color(hex: 0x8A7A3A)).padding(.vertical, 10)
                        }.padding(.top, 12)
                    }
                    Text("룰렛 이벤트는 차있지가 운영하며 Apple은 후원사가 아니고 이벤트와 관련이 없습니다.")
                        .font(.pd(11)).foregroundStyle(RU.muted).multilineTextAlignment(.center).padding(.top, 28)
                }
                .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 24)
            }
        }
        .background { ZStack { Color(hex: 0xFFFBEA); ConfettiBackground() }.ignoresSafeArea() }
        .task { await store.load() }
    }

    private func spin(bonus: Bool, prizes: [Int64]) {
        guard !spinning else { return }
        spinning = true; failed = false
        Task {
            guard let r = await store.spin(bonus: bonus) else {
                spinning = false; failed = !bonus
                await store.load(); return
            }
            let target = r.index >= 0 && r.index < prizes.count ? r.index : max(0, prizes.firstIndex(of: r.amount) ?? 0)
            let slice = 360.0 / Double(prizes.count)
            let end = 360.0 * 6 + (360 - (Double(target) * slice + slice / 2))
            angle = 0
            withAnimation(.timingCurve(0.15, 0.6, 0.25, 1, duration: 3.8)) { angle = end }
            try? await Task.sleep(nanoseconds: 3_900_000_000)
            spinning = false
            withAnimation { result = (r.amount, false) }
            await store.load()
        }
    }

    /// 결과 화면: 큰 금액 카드 + 운에 따라 다른 문구
    private func resultPage(_ r: (amount: Int64, already: Bool), prizes: [Int64], a: RewardAccount) -> some View {
        let big = r.amount >= 50
        let canAgain = a.rouletteBonusEnabled && !a.rouletteBonusSpun && !r.already
        return VStack(spacing: 0) {
            ScreenBar(close: { dismiss() }) { EmptyView() }
            ScrollView {
                VStack(spacing: 0) {
                    Text(r.already ? "오늘은 이미\n\(r.amount.ko)P를 받았어요" : big ? "축하해요!\n큰 행운이 찾아왔어요" : "다음에는 더 큰 행운이\n찾아오길 응원할게요")
                        .font(.pd(23, .bold)).foregroundStyle(RU.ink).multilineTextAlignment(.center).lineSpacing(5)
                    ZStack {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: 0xFFD84D), Color(hex: 0xFFB800)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
                        VStack(spacing: 0) {
                            Text("\(r.amount.ko)P").font(.pd(58, .heavy)).foregroundStyle(RU.ink).minimumScaleFactor(0.5).lineLimit(1)
                                .padding(.top, 46).padding(.horizontal, 12)
                            Spacer()
                            Emo("bolt", 76).padding(.bottom, 30)
                        }
                    }.frame(width: 240, height: 250).padding(.top, 40)
                }
                .frame(maxWidth: .infinity).padding(.horizontal, 24).padding(.vertical, 20)
            }
            VStack(spacing: 8) {
                if canAgain {
                    Button { withAnimation { result = nil }; spin(bonus: true, prizes: prizes) } label: {
                        Text("광고 보고 한 번 더 돌리기").font(.pd(17, .bold)).foregroundStyle(RU.ink).frame(maxWidth: .infinity, minHeight: 56).box(RU.yellow, 14)
                    }.buttonStyle(.plain)
                }
                Button { dismiss() } label: {
                    Text("확인했어요").font(.pd(17, .bold)).foregroundStyle(RU.ink).frame(maxWidth: .infinity, minHeight: 56).box(Color(hex: 0xF0F2F5), 14)
                }.buttonStyle(.plain)
            }.padding(.horizontal, 20).padding(.bottom, 20)
        }
        .background(Color.white.ignoresSafeArea())
    }

    /// 파스텔 판 + 전구 테두리 + 가운데 번개 배지
    private struct Wheel: View {
        let prizes: [Int64]
        let colors: [UInt32]
        var body: some View {
            Canvas { c, size in
                let s = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let rim = s / 2 - 2, r = rim - s * 0.07
                var shadowCtx = c
                shadowCtx.addFilter(.shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 3))
                shadowCtx.fill(Path(ellipseIn: CGRect(x: center.x - rim, y: center.y - rim, width: rim * 2, height: rim * 2)), with: .color(.white))
                for i in 0..<24 {
                    let a = Double(i) * 2 * .pi / 24, d = (rim + r) / 2, br = s * 0.012
                    let p = CGPoint(x: center.x + d * cos(a), y: center.y + d * sin(a))
                    c.fill(Path(ellipseIn: CGRect(x: p.x - br, y: p.y - br, width: br * 2, height: br * 2)), with: .color(Color(hex: i % 2 == 0 ? 0xFFCA05 : 0xFFE89A)))
                }
                let slice = 360.0 / Double(prizes.count)
                let maxP = prizes.max()
                for (i, pts) in prizes.enumerated() {
                    let start = Angle.degrees(-90 + Double(i) * slice), end = Angle.degrees(-90 + Double(i + 1) * slice)
                    var wedge = Path(); wedge.move(to: center); wedge.addArc(center: center, radius: r, startAngle: start, endAngle: end, clockwise: false); wedge.closeSubpath()
                    c.fill(wedge, with: .color(Color(hex: colors[i % colors.count])))
                    c.stroke(wedge, with: .color(.white), lineWidth: 2)
                    var t = c
                    t.translateBy(x: center.x, y: center.y); t.rotate(by: .degrees(Double(i) * slice + slice / 2))
                    t.draw(Text("\(pts.ko)P").font(.pd(s / 15, .heavy)).foregroundColor(pts == maxP ? Color(hex: 0xC05A00) : RU.ink),
                           at: CGPoint(x: 0, y: -r * 0.62 - s / 45))
                }
                let hub = s * 0.13
                c.fill(Path(ellipseIn: CGRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2)), with: .color(.white))
                c.stroke(Path(ellipseIn: CGRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2)), with: .color(RU.yellow), lineWidth: 3)
                let bs = s * 0.09
                c.draw(Image("ic_emo_bolt").resizable(), in: CGRect(x: center.x - bs, y: center.y - bs, width: bs * 2, height: bs * 2))
            }
        }
    }

    /// 위쪽 빨간 핀
    private struct Pin: View {
        var body: some View {
            Canvas { c, size in
                let w = size.width, h = size.height
                var tri = Path(); tri.move(to: CGPoint(x: w * 0.18, y: h * 0.35)); tri.addLine(to: CGPoint(x: w * 0.82, y: h * 0.35)); tri.addLine(to: CGPoint(x: w / 2, y: h)); tri.closeSubpath()
                c.fill(tri, with: .color(Color(hex: 0xFF4D4F)))
                let r = w * 0.38
                c.fill(Path(ellipseIn: CGRect(x: w / 2 - r, y: h * 0.32 - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFF4D4F)))
                let ir = w * 0.14
                c.fill(Path(ellipseIn: CGRect(x: w / 2 - ir, y: h * 0.32 - ir, width: ir * 2, height: ir * 2)), with: .color(.white))
            }
        }
    }

    /// 뒤쪽 색종이 점들
    private struct ConfettiBackground: View {
        var body: some View {
            Canvas { c, size in
                let w = size.width, h = size.height
                let dots: [(CGFloat, CGFloat, UInt32)] = [(0.10, 0.20, 0xFFB4B4), (0.88, 0.16, 0xB4C8FF), (0.06, 0.52, 0xFFE08A), (0.93, 0.46, 0xBDEBD3),
                                                          (0.16, 0.36, 0xE4D6FF), (0.84, 0.62, 0xFFC9C2), (0.22, 0.68, 0xB4C8FF), (0.76, 0.30, 0xFFD84D)]
                for (i, d) in dots.enumerated() {
                    let x = w * d.0, y = h * d.1
                    if i % 3 == 0 {
                        c.fill(Path(roundedRect: CGRect(x: x - 7, y: y - 2.5, width: 14, height: 5), cornerRadius: 2.5), with: .color(Color(hex: d.2)))
                    } else {
                        let r: CGFloat = 4.5 + CGFloat(i % 2) * 2
                        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: d.2)))
                    }
                }
            }
        }
    }
}
