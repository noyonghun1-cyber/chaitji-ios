import SwiftUI

/// 홈 — 안드로이드 RewardsDashboard.buildHome 과 같은 구성
/// 노란 히어로(포인트·진행바·내 차 연결) → 통계 카드 → 바로가기 → 친구초대 배너 → 매일매일 받기·미션하고 받기 → 내 주변 찾기·내 차 관리 → 광고 → 지금 인기 상품권
struct HomeView: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @ObservedObject private var steps = StepCounter.shared
    @ObservedObject private var profile = ProfileStore.shared
    @State private var catalog: [CatalogItem] = []
    @State private var catalogNote = "상품권을 불러오는 중이에요"
    @State private var toastDismissedTotal: Int64 = -1
    private let goal: Int64 = 5_000

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                stats.padding(.horizontal, 16).padding(.top, -46)
                VStack(alignment: .leading, spacing: 0) {
                    BenefitShortcuts().padding(.top, 12)
                    InviteBanner(paused: router.tab != .home || router.screen != nil) { go(.invite) }.padding(.top, 14)
                    missions.padding(.top, 24)
                    HomeCarCard().padding(.top, 26)
                    AdBannerView(label: "스폰서 · AD").padding(.top, 22)
                    homeHead("지금 ", "인기", " 상품권", more: "전체 ›") { if session.requireLogin() { router.screen = .exchange } }.padding(.top, 22)
                }.padding(.horizontal, 16)
                vouchers
                    .padding(.bottom, unclaimedTotal > 0 ? 96 : 28)
            }
            .noBounce()
        }
        .background { VStack(spacing: 0) { Brand.yellow.frame(height: 300); Brand.page }.ignoresSafeArea() }
        .overlay(alignment: .bottom) { unclaimedToast }
        .task(id: session.user?.uid) { await refresh() }
        // 당겨서 새로고침 대신: 홈 탭으로 오거나 앱을 다시 열면 자동으로 새로 불러와요
        .onChange(of: router.tab) { t in if t == .home { Task { await refresh() } } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            if router.tab == .home { Task { await refresh() } }
        }
    }

    private func refresh() async {
        if session.isLoggedIn { steps.start(); await store.load(); Task { await store.refreshExtras() } }
        if session.isLoggedIn {
            if let c = try? await RewardsAPI().catalog() {
                catalog = Array(c.items.prefix(10))
                if catalog.isEmpty { catalogNote = "상품권을 불러오지 못했어요 · 눌러서 다시 시도" }
            } else if catalog.isEmpty { catalogNote = "상품권을 불러오지 못했어요 · 눌러서 다시 시도" }
        } else { catalog = []; catalogNote = "로그인하면 교환할 수 있는 상품권을 볼 수 있어요" }
    }

    /// "돈 되는" 처럼 가운데 한 부분만 파란 제목 + 오른쪽 더보기
    private func homeHead(_ pre: String, _ accent: String, _ post: String, more: String? = nil, action: @escaping () -> Void = {}) -> some View {
        HStack(alignment: .firstTextBaseline) {
            (Text(pre) + Text(accent).foregroundColor(Brand.blue) + Text(post))
                .font(.pd(20, .heavy)).foregroundStyle(Brand.text)
            Spacer()
            if let more {
                Button(action: action) { Text(more).font(.pd(14, .bold)).foregroundStyle(Brand.muted) }.buttonStyle(.plain)
            }
        }.padding(.bottom, 12)
    }

    // MARK: 지금 인기 상품권
    @ViewBuilder private var vouchers: some View {
        if catalog.isEmpty {
            Button {
                if !session.isLoggedIn { session.showLogin = true } else { catalogNote = "상품권을 불러오는 중이에요"; Task { await refresh() } }
            } label: {
                Text(catalogNote).font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.vertical, 28).box()
            }.buttonStyle(.plain).padding(.horizontal, 16)
        } else {
            VoucherTicker(items: catalog, paused: router.tab != .home || router.screen != nil) { _ in if session.requireLogin() { router.screen = .exchange } }
        }
    }

    // MARK: 아직 안 받은 포인트 (떠 있는 알림 → 혜택 탭)
    private var unclaimedTotal: Int64 {
        guard session.isLoggedIn else { return 0 }
        return store.unclaimedParts(todaySteps: steps.todaySteps).reduce(0) { $0 + $1.1 }
    }

    @ViewBuilder private var unclaimedToast: some View {
        let total = unclaimedTotal
        if total > 0 && total != toastDismissedTotal {
            HStack(spacing: 0) {
                Text("P").font(.pd(18, .heavy)).foregroundStyle(Color(hex: 0x7A5600))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(LinearGradient(colors: [Color(hex: 0xFFE47A), Color(hex: 0xF2B400)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                VStack(alignment: .leading, spacing: 3) {
                    (Text("아직 ") + Text("안 받은 포인트 \(total.formatted())P").foregroundColor(Brand.blue) + Text("가 있어요."))
                        .font(.pd(14, .bold)).foregroundStyle(Brand.text)
                    Text("오늘 지나면 사라질 수 있어요.").font(.pd(13)).foregroundStyle(Brand.muted)
                }.padding(.leading, 12)
                Spacer(minLength: 4)
                Button { toastDismissedTotal = total } label: {
                    Text("✕").font(.pd(15)).foregroundStyle(Brand.muted).frame(width: 40, height: 40)
                }.accessibilityLabel("닫기")
            }
            .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white).shadow(color: .black.opacity(0.16), radius: 10, y: 4))
            .contentShape(Rectangle())
            .onTapGesture { openUnclaimed() }
            .accessibilityElement(children: .combine).accessibilityLabel("안 받은 포인트 받으러 가기")
            .padding(.horizontal, 14).padding(.bottom, 12)
        }
    }

    /// 떠 있는 알림을 누르면 가장 먼저 받을 수 있는 곳으로 (주행 → 출석 → 만보기)
    private func openUnclaimed() {
        if let t = store.account.pendingTrips.first { withAnimation { store.tripPopup = t }; return }
        let parts = store.unclaimedParts(todaySteps: steps.todaySteps).map(\.0)
        router.screen = parts.contains("출석") && !parts.contains("만보기") && !parts.contains("하루3번") ? .attendance : .steps
    }

    // MARK: 노란 히어로
    private var hero: some View {
        let balance: Int64? = session.isLoggedIn && (store.loaded || store.account.balance > 0) ? store.account.balance : nil
        let left = max(0, goal - (balance ?? 0))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Image("app_logo").resizable().frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                Text("차있지").font(.pd(20, .bold)).foregroundStyle(Brand.dark).padding(.leading, 8)
                Spacer()
                Button { if session.requireLogin() { router.screen = .history } } label: {
                    Image(systemName: "bell").font(.system(size: 22, weight: .medium)).foregroundStyle(Brand.dark).frame(width: 44, height: 44)
                        .overlay(alignment: .topTrailing) { Circle().fill(Brand.red).frame(width: 7, height: 7).offset(x: -11, y: 10) }
                }.accessibilityLabel("포인트 알림 · 내역")
            }
            Text(name.map { "\($0)님이 모은 포인트" } ?? "차곡차곡 쌓인 내 포인트")
                .font(.pd(15, .bold)).foregroundStyle(Color(hex: 0x5C4A00)).padding(.top, 8)
            Button { if session.requireLogin() { router.screen = .history } } label: {
                HStack(alignment: .center, spacing: 10) {
                    (Text(balance.map { $0.formatted() } ?? "—").font(.pd(40, .heavy))
                     + Text(" P").font(.pd(25, .heavy))).kerning(-0.8)
                        .foregroundStyle(Brand.dark)
                    Emo("bolt", 34).opacity(0.35).rotationEffect(.degrees(12))
                }
            }.buttonStyle(.plain)
            Text(balance == nil ? "로그인하고 포인트를 모아 보세요" : left == 0 ? "편의점 3,000원권으로 교환할 수 있어요" : "편의점 3,000원권까지 \(left.formatted())P")
                .font(.pd(15, .bold)).foregroundStyle(Brand.dark).padding(.top, 10).padding(.bottom, 8)
                .onTapGesture { if balance == nil { session.showLogin = true } }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.12))
                    Capsule().fill(Brand.dark).frame(width: g.size.width * min(1, CGFloat(balance ?? 0) / CGFloat(goal)))
                }
            }.frame(height: 10).padding(.trailing, 8)
            HStack {
                Text("0P"); Spacer(); Text("\(goal.formatted())P")
            }.font(.pd(12, .bold)).foregroundStyle(Color(hex: 0x7A6500)).padding(.trailing, 8).padding(.top, 4)
            carStrip.padding(.top, 10).padding(.trailing, 8)
        }
        .padding(.leading, 22).padding(.trailing, 14).padding(.top, 4).padding(.bottom, 62)
        .background(Corners(radius: 28, corners: [.bottomLeft, .bottomRight]).fill(Brand.yellow))
    }

    private var name: String? {
        let n = profile.displayName(session.user)
        return n?.isEmpty == false ? n : nil
    }

    private var pendingPoints: Int64 { store.account.pendingTrips.reduce(0) { $0 + $1.points } }

    private var carStrip: some View {
        let pending = store.account.pendingTrips
        let sub: String = {
            if let t = pending.first { return "🚗 \(String(format: "%.1f", t.km).replacingOccurrences(of: ".0", with: ""))km 주행 완료! 포인트 받으러 가기" }
            if drive.tracking { return String(format: "주행 기록 중 · %.1fkm", drive.currentMeters / 1000) }
            if drive.ready && drive.carConnected { return "내 차에 연결됨 · 출발하면 기록해요" }
            if drive.ready, let car = drive.carName { return "\(car) 연결 대기 중" }
            if drive.ready { return "내 차를 등록하면 자동으로 쌓여요" }
            return "내 차 연결하고 운전 적립 받기"
        }()
        let button = !pending.isEmpty ? "받기 ›" : drive.ready ? (drive.carConnected ? "연결됨" : drive.carName == nil ? "등록 ›" : "켜짐 ›") : "연결 ›"
        return Button { connectCar() } label: {
            HStack(spacing: 10) {
                Emo("car", 26).frame(width: 40, height: 40).background(Circle().fill(.white))
                Text(sub).font(.pd(14, .bold)).foregroundStyle(Brand.dark).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text(button).font(.pd(13, .bold)).foregroundStyle(Brand.yellow)
                    .padding(.horizontal, 14).frame(height: 38).background(Capsule().fill(Brand.dark))
            }
            .padding(6).padding(.leading, 0)
            .background(Capsule().fill(Color.white.opacity(0.3)))
        }.buttonStyle(.plain).accessibilityLabel("내 차 연결")
    }

    private func connectCar() {
        guard session.requireLogin() else { return }
        if let t = store.account.pendingTrips.first { withAnimation { store.tripPopup = t }; return }
        if !drive.isEnabled { drive.isEnabled = true }
        if !drive.hasAlways { router.showLocationGuide = true } else { router.showCarConnect = true }
    }

    // MARK: 통계 카드
    private var stats: some View {
        let a = store.account
        let driveText: String = !session.isLoggedIn ? "연결하기" : pendingPoints > 0 ? "\(pendingPoints)P 받기"
            : drive.tracking ? String(format: "%.1fkm", drive.currentMeters / 1000) : drive.ready ? "켜짐" : "연결하기"
        let stepText: String = !steps.isAvailable ? "미지원" : !steps.authorized ? "허용 필요" : steps.todaySteps.formatted()
        let streak = session.isLoggedIn && store.loaded ? "\(a.attendanceStreak)일째" : "—"
        return HStack(spacing: 0) {
            stat("car", "오늘 주행", driveText) { connectCar() }
            Rectangle().fill(Brand.line).frame(width: 1, height: 64)
            stat("shoe", "걸음", stepText) { if session.requireLogin() { steps.start(); router.screen = .steps } }
            Rectangle().fill(Brand.line).frame(width: 1, height: 64)
            stat("calendar", "연속 출석", streak) { if session.requireLogin() { router.screen = .attendance } }
        }
        .padding(.horizontal, 4).padding(.top, 14).padding(.bottom, 12)
        .box(.white, 16)
        .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
    }

    private func stat(_ emo: String, _ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Emo(emo, 38)
                Text(title).font(.pd(12)).foregroundStyle(Brand.muted).padding(.top, 2)
                Text(value).font(.pd(17, .bold)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth: .infinity)
        }.buttonStyle(.plain)
    }

    // MARK: 매일매일 받기 · 미션하고 받기 (안드로이드 renderMissionGroups)
    private struct Mission: Identifiable { let id = UUID(); let icon, small, title, button: String; let active: Bool; let action: () -> Void }

    private func group(_ title: String, _ rows: [Mission]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.pd(18, .heavy)).foregroundStyle(Brand.dark).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                    if i > 0 { Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1) }
                    Button(action: r.action) {
                        HStack(spacing: 14) {
                            Image(r.icon).resizable().scaledToFit().frame(width: 40, height: 40)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(r.small).font(.pd(13)).foregroundStyle(Color(hex: 0x6B7280)).lineLimit(1)
                                Text(r.title).font(.pd(16, .bold)).foregroundStyle(Brand.dark).lineLimit(1).minimumScaleFactor(0.85)
                            }
                            Spacer(minLength: 6)
                            Text(r.button).font(.pd(13.5, .bold)).foregroundStyle(r.active ? Brand.dark : Color(hex: 0x5B6574))
                                .padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(r.active ? Brand.yellow : Color(hex: 0xF0F2F5)))
                        }.frame(minHeight: 76).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel("\(r.title), \(r.small), \(r.button)")
                }
            }.padding(.horizontal, 16).padding(.vertical, 4).box()
        }
    }

    private func go(_ s: BenefitScreen) { if session.requireLogin() { router.screen = s } }

    private var missions: some View {
        let a = store.account, now = StepSlot.nowMinute
        let done = a.stepSlots.filter(\.claimed).count, all = a.stepSlots.count
        let count = all > 0 ? " (\(done)/\(all))" : ""
        let attendance: Mission = !session.isLoggedIn
            ? .init(icon: "ic_emo_calendar", small: "로그인하고 받아요", title: "출석체크", button: "로그인", active: true) { session.showLogin = true }
            : a.claimed ? .init(icon: "ic_emo_calendar", small: "연속 \(a.attendanceStreak)일째", title: "출석체크", button: "완료", active: false) { go(.attendance) }
            : .init(icon: "ic_emo_calendar", small: a.attendanceEnabled ? "오늘 출석하면 +\(a.attendancePoints)P" : "매일 한 번", title: "출석체크", button: "출석하기", active: true) { go(.attendance) }
        func slot(_ small: String, _ button: String, _ on: Bool) -> Mission {
            .init(icon: "ic3d_bolt", small: small + count, title: "하루3번 받기", button: button, active: on) { go(.steps) }
        }
        let slots: Mission
        if all > 0 && done >= all { slots = slot("내일 또 받아요", "완료", false) }
        else if let o = a.stepSlots.first(where: { !$0.claimed && $0.isOpen(now) }) { slots = slot("지금 +\(o.points)P", "받기", true) }
        else if let n = a.stepSlots.first(where: { !$0.claimed && now < $0.startMinute }) { slots = slot("\(n.startText)부터 받을 수 있어요", "대기", false) }
        else { slots = slot("아침·점심·저녁", "보기", false) }
        let again = a.rouletteBonusEnabled && !a.rouletteBonusSpun, spun = a.rouletteSpun && !again
        let prize = a.roulettePrizes.max() ?? 0
        let roulette = Mission(icon: "ic3d_roulette", small: prize == 0 ? "하루 1회 무료" : "최대 \(prize.formatted())P", title: "행운룰렛",
                               button: spun ? "완료" : a.rouletteSpun ? "한 번 더" : "돌리기", active: !spun) { go(.roulette) }
        let adsDone = a.adsEnabled && a.adCount >= a.adDailyLimit
        let ads = Mission(icon: "ic3d_tv", small: !a.adsEnabled ? "광고 보고 적립" : adsDone ? "내일 또 받아요" : "오늘 \(a.adDailyLimit - a.adCount)번 남았어요",
                          title: "광고 보고 포인트 받기", button: adsDone ? "완료" : "받기", active: !adsDone) { if !adsDone, session.requireLogin() { Task { await store.watchAd() } } }
        let left = session.isLoggedIn ? store.scratchTickets : 0
        let scratch = Mission(icon: "ic3d_scratch", small: left > 0 ? "오늘 \(left)장 남았어요" : "최대 10,000P", title: "복권 긁기", button: left > 0 ? "긁기" : "보기", active: left > 0) { go(.scratch) }
        return VStack(spacing: 24) {
            group("매일매일 받기", [attendance, slots, roulette, ads, scratch])
            group("미션하고 받기", [
                .init(icon: "invite_box_friend", small: "친구도 나도 10~1,000P", title: "친구 초대하기", button: "초대하기", active: false) { go(.invite) },
                .init(icon: "ic3d_store", small: "쇼핑하면 포인트로", title: "쇼핑적립", button: "둘러보기", active: false) { router.screen = .shopping },
            ])
        }
    }

    static func date(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.timeZone = TimeZone(identifier: "Asia/Seoul"); f.dateFormat = "MM.dd HH:mm"
        return f.string(from: d)
    }
}
