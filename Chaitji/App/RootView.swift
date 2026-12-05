import SwiftUI

/// 차있지 하단 탭: 홈 · 주행기록 · 혜택 · 상품권 · 마이 (안드로이드와 같음)
enum AppTab: Hashable, CaseIterable { case home, drive, benefits, shop, my }

/// 혜택 전체 화면들 (홈·혜택 탭 어디서든 열 수 있음)
enum BenefitScreen: String, Identifiable { case attendance, steps, roulette, exchange, orders, history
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

    /// 스크린샷용: 실행 인자 -startTab home|drive|benefits|shop|my
    static var initialTab: AppTab {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-startTab"), i + 1 < args.count else { return .home }
        switch args[i + 1] {
        case "drive": return .drive
        case "benefits": return .benefits
        case "shop": return .shop
        case "my": return .my
        default: return .home
        }
    }
}

struct RootView: View {
    @EnvironmentObject var session: SessionStore
    @StateObject private var router = AppRouter.shared
    @ObservedObject private var rewards = RewardsStore.shared

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // 모든 탭을 살려둬서 탭을 오가도 스크롤 상태가 유지됩니다.
                page(.home) { HomeView() }
                page(.drive) { DriveLogView() }
                page(.benefits) { BenefitsView() }
                page(.shop) { ExchangeView(asTab: true, active: router.tab == .shop).id(session.user?.uid ?? "") }
                page(.my) { MyView() }
            }
            BottomNavBar(tab: $router.tab)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .environmentObject(router)
        .font(.pd(15))
        .sheet(isPresented: $session.showLogin) { LoginView() }
        .task(id: session.user?.uid) { await ProfileStore.shared.load(session.user) }
        .sheet(isPresented: $router.showCarConnect) { CarConnectView().environmentObject(router).font(.pd(15)) }
        .fullScreenCover(item: $router.screen) { s in
            BenefitScreenView(screen: s).environmentObject(session).environmentObject(router).font(.pd(15))
                .swipeBack { router.screen = nil }
        }
        .overlay { if router.showLocationGuide { AlwaysLocationGuide { router.showLocationGuide = false } } }
        .overlay {
            if let trip = rewards.tripPopup { TripClaimPopup(trip: trip, count: rewards.account.pendingTrips.count) }
        }
        .overlay(alignment: .bottom) { ToastView(text: $rewards.toast).padding(.bottom, 64) }
        .onReceive(NotificationCenter.default.publisher(for: .openTrips)) { _ in
            router.tab = .benefits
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
        (.drive, "ic_clean_drive", "주행기록"),
        (.benefits, "ic_nav_benefit", "혜택"),
        (.shop, "ic_clean_gift", "상품권"),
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
