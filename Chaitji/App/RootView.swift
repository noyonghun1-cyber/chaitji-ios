import SwiftUI

/// 차있지 하단 탭: 홈 · 지도 · 내 차 · 차계부 · 마이 (안드로이드와 같음, 혜택은 홈에 합침)
enum AppTab: Hashable, CaseIterable { case home, map, car, book, my }

/// 혜택 전체 화면들 (홈·혜택 탭 어디서든 열 수 있음)
enum BenefitScreen: String, Identifiable { case attendance, steps, roulette, exchange, orders, history, scratch, invite, shopping, coupons, inquiry, push, puppy
    var id: String { rawValue } }

/// 탭 이동 + 혜택 화면 열기 같은 화면 간 이동
@MainActor
final class AppRouter: ObservableObject {
    static let shared = AppRouter()
    @Published var tab: AppTab = AppRouter.initialTab
    @Published var screen: BenefitScreen? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-openScreen"), i + 1 < a.count else { return nil }
        return BenefitScreen(rawValue: a[i + 1])
    }()
    @Published var showLocationGuide = false
    @Published var showCarConnect = false
    @Published var showDriveSettings = false
    @Published var showInsurance = false
    /// 지도 탭에서 보여줄 종류 (gas, charge, parking, repair, inspect, rest)
    @Published var mapType = "gas"

    /// 지도 탭을 해당 종류로 열기 (홈 "내 주변 찾기"·차계부 "검사소 찾기" 등)
    func openMap(_ type: String) { mapType = type; screen = nil; tab = .map }

    /// 스크린샷용: 실행 인자 -startTab home|map|car|book|my
    static var initialTab: AppTab {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-startTab"), i + 1 < args.count else { return .home }
        switch args[i + 1] {
        case "map": return .map
        case "car", "drive": return .car
        case "book": return .book
        case "my": return .my
        default: return .home
        }
    }
}

struct RootView: View {
    @EnvironmentObject var session: SessionStore
    @StateObject private var router = AppRouter.shared
    @ObservedObject private var rewards = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @ObservedObject private var update = UpdateCheck.shared
    /// 시작 화면 (스크린샷처럼 특정 화면을 바로 열 때는 건너뜀)
    @State private var intro = !ProcessInfo.processInfo.arguments.contains { $0 == "-startTab" || $0 == "-openScreen" }

    /// 친구초대 배너 창 (계정마다 한 번)
    @State private var inviteBanner = false
    /// 알림을 눌러 들어온 이번 방문에는 띄우지 않아요
    @State private var bannerSkip = false

    private var bannerKey: String { "\(session.user?.uid ?? "guest")|\(intro)|\(router.tab == .home)|\(router.screen == nil)" }

    /// 시작 화면·업데이트 확인이 먼저. 로그인한 사람은 서버 응답을 10초까지 기다리고, 다른 창이 떠 있으면 띄우지 않아요.
    private func offerInviteBanner() async {
        guard !intro, !ProcessInfo.processInfo.arguments.contains(where: { $0 == "-startTab" || $0 == "-openScreen" }) || ProcessInfo.processInfo.arguments.contains("-inviteBanner") else { return }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        var tries = 0
        while session.isLoggedIn && !rewards.loaded && tries < 10 {
            tries += 1; try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        let uid = session.user?.uid ?? "guest"
        guard !Task.isCancelled, !inviteBanner, !bannerSkip, router.tab == .home, router.screen == nil, !session.showLogin,
              !router.showCarConnect, !router.showDriveSettings, !router.showLocationGuide, !router.showInsurance,
              rewards.tripPopup == nil, rewards.notice == nil, update.storeURL == nil, InviteWelcomeDialog.shouldShow(uid: uid) else { return }
        InviteWelcomeDialog.markSeen(uid: uid)
        withAnimation { inviteBanner = true }
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // 모든 탭을 살려둬서 탭을 오가도 스크롤 상태가 유지됩니다.
                page(.home) { HomeView() }
                page(.map) { NearbyMapView() }
                page(.car) { DriveLogView() }
                page(.book) { CarBookView() }
                page(.my) { MyView() }
            }
            BottomNavBar(tab: $router.tab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .environmentObject(router)
        .font(.pd(15))
        .sheet(isPresented: $session.showLogin) { LoginView() }
        .task(id: session.user?.uid) { await ProfileStore.shared.load(session.user) }
        .task(id: session.user?.uid) { if session.isLoggedIn && !intro { await PushCenter.shared.onLogin() } }
        .onChange(of: intro) { showing in if !showing && session.isLoggedIn { Task { await PushCenter.shared.onLogin() } } }
        .task {
            ReviewAsk.markOpened()
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            await UpdateCheck.shared.check()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            ReviewAsk.markOpened()
            if !intro { Task { await UpdateCheck.shared.check() } }
        }
        // 업데이트 안내가 열려 있는 다른 화면에 가려지지 않게
        .onChange(of: update.storeURL) { url in
            guard url != nil else { return }
            router.screen = nil; router.showCarConnect = false; router.showDriveSettings = false; session.showLogin = false
        }
        .sheet(isPresented: $router.showCarConnect) { CarConnectView().environmentObject(router).font(.pd(15)) }
        .sheet(isPresented: $router.showDriveSettings) { VehicleSettingsView().environmentObject(router).font(.pd(15)) }
        .fullScreenCover(item: $router.screen) { s in
            BenefitScreenView(screen: s).environmentObject(session).environmentObject(router).font(.pd(15))
                .swipeBack { router.screen = nil }
        }
        .overlay { if router.showInsurance { InsuranceSoonDialog { router.showInsurance = false } } }
        .overlay { if router.showLocationGuide { AlwaysLocationGuide { router.showLocationGuide = false } } }
        .overlay {
            if let trip = rewards.tripPopup { TripClaimPopup(trip: trip, count: rewards.account.pendingTrips.count) }
        }
        .overlay { if let n = rewards.notice { RewardPopupView(spec: n) { withAnimation { rewards.notice = nil } } } }
        .overlay {
            if inviteBanner {
                InviteWelcomeDialog(onInvite: {
                    withAnimation { inviteBanner = false }
                    if session.requireLogin() { router.screen = .invite }
                }, onClose: { withAnimation { inviteBanner = false } })
            }
        }
        .overlay { if let url = update.storeURL { UpdateDialog(url: url) } }
        .task(id: bannerKey) { await offerInviteBanner() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in bannerSkip = false }
        .overlay(alignment: .bottom) { ToastView(text: $rewards.toast).padding(.bottom, 64) }
        .overlay { if intro { IntroSplash { withAnimation(.easeOut(duration: 0.26)) { intro = false } }.transition(.opacity) } }
        // 위치를 '항상 허용'으로 바꾸면 바로 차 등록으로 이어져요 (안드로이드와 같은 흐름)
        .onChange(of: drive.justGrantedAlways) { on in
            guard on else { return }
            drive.justGrantedAlways = false
            guard session.isLoggedIn, drive.isEnabled, drive.carName == nil, router.screen == nil else { return }
            router.showLocationGuide = false
            Task { try? await Task.sleep(nanoseconds: 600_000_000); router.showCarConnect = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openedFromPush)) { _ in bannerSkip = true; inviteBanner = false }
        .onReceive(NotificationCenter.default.publisher(for: .openTrips)) { _ in
            bannerSkip = true; inviteBanner = false
            router.tab = .car
            Task {
                await rewards.load()
                if let t = rewards.account.pendingTrips.first { withAnimation { rewards.tripPopup = t } }
            }
        }
    }

    private func page<V: View>(_ t: AppTab, @ViewBuilder _ v: () -> V) -> some View {
        v().opacity(router.tab == t ? 1 : 0)
            .allowsHitTesting(router.tab == t)
            .accessibilityHidden(router.tab != t)
    }
}

/// 안드로이드 하단 탭: 흰 배경, 위쪽 선 #E8EAEE, 높이 58, 아이콘 23, 글자 11, 선택 #141A24 굵게 / 기본 #A6B0BC
struct BottomNavBar: View {
    @Binding var tab: AppTab
    private let items: [(AppTab, String, String)] = [
        (.home, "ic_clean_home", "홈"),
        (.map, "ic_nav_map", "지도"),
        (.car, "ic_nav_car", "내 차"),
        (.book, "ic_nav_book", "차계부"),
        (.my, "ic_nav_settings", "마이"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { item in
                let on = tab == item.0
                Button { tab = item.0 } label: {
                    VStack(spacing: 4) {
                        AIcon(item.1, 23, tint: on ? Brand.dark : Brand.navInactive)
                        Text(item.2).font(.pd(11, on ? .bold : .regular))
                            .foregroundStyle(on ? Brand.dark : Brand.navInactive).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.2)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Brand.navLine).frame(height: 1) }
    }
}
