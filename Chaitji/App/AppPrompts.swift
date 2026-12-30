import StoreKit
import SwiftUI

/// 앱스토어에 더 높은 버전이 있으면 업데이트해야 쓸 수 있어요 ("나중에" 없음). 확인에 실패하면 막지 않아요.
@MainActor
final class UpdateCheck: ObservableObject {
    static let shared = UpdateCheck()
    @Published var storeURL: URL?
    private var lastCheck = Date.distantPast

    /// 앱을 켤 때와 다시 열 때마다 확인 (성공하면 10분 동안은 다시 묻지 않음)
    func check() async {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-forceUpdate") { storeURL = URL(string: "https://apps.apple.com/kr/app/id6843444850"); return }
        #endif
        guard storeURL == nil, Date().timeIntervalSince(lastCheck) > 600, let id = Bundle.main.bundleIdentifier,
              let mine = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let url = URL(string: "https://itunes.apple.com/lookup?bundleId=\(id)&country=kr") else { return }
        var request = URLRequest(url: url, timeoutInterval: 8); request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        lastCheck = Date()
        guard let app = (root["results"] as? [[String: Any]])?.first,
              let latest = app["version"] as? String, let page = (app["trackViewUrl"] as? String).flatMap(URL.init(string:)),
              latest.compare(mine, options: .numeric) == .orderedDescending else { return }
        // 이 아이폰에 깔 수 없는 버전이면 막지 않아요
        if let need = app["minimumOsVersion"] as? String, need.compare(UIDevice.current.systemVersion, options: .numeric) == .orderedDescending { return }
        withAnimation { storeURL = page }
    }
}

struct UpdateDialog: View {
    let url: URL
    var body: some View {
        BrandDialog(title: "업데이트가 필요해요", confirm: "지금 업데이트", onConfirm: { UIApplication.shared.open(url) }) {
            VStack(spacing: 14) {
                Emo("gift", 84)
                Text("새 버전으로 업데이트해야\n차있지를 계속 쓸 수 있어요.\n포인트와 기록은 그대로 남아 있어요.")
                    .font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3)
            }
        }
    }
}

/// 애플 공식 앱 안 리뷰 창 (보상 없음). 5일 이상 연 뒤 출석을 막 받았을 때만, 60일에 한 번 이하로 요청해요.
@MainActor
enum ReviewAsk {
    private static let d = UserDefaults.standard

    static func markOpened() {
        let day = CarBook.today()
        guard d.string(forKey: "review_last_day") != day else { return }
        d.set(day, forKey: "review_last_day"); d.set(d.integer(forKey: "review_days") + 1, forKey: "review_days")
    }

    static func maybeAsk() {
        let now = Date().timeIntervalSince1970
        guard d.integer(forKey: "review_days") >= 5, now - d.double(forKey: "review_asked_at") >= 60 * 86_400,
              let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else { return }
        d.set(now, forKey: "review_asked_at")
        SKStoreReviewController.requestReview(in: scene)
    }
}

/// 앱을 켤 때 나오는 시작 화면 (약 2초, 누르면 바로 넘어감): 차가 달려와 멈추고 "있지?"가 떠요.
struct IntroSplash: View {
    let done: () -> Void
    @State private var arrived = false
    @State private var reveal = false

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color(hex: 0xFFCA05).ignoresSafeArea()
                ZStack {
                    Capsule().fill(Color(hex: 0x4E5968))
                    Line().stroke(.white, style: StrokeStyle(lineWidth: 2.5, dash: [14, 10], dashPhase: arrived ? 60 : 0)).frame(height: 2.5)
                }.frame(height: 14).offset(y: 46).opacity(reveal ? 0 : 1)
                Emo("car", 110).scaleEffect(x: reveal ? -0.7 : -1, y: reveal ? 0.7 : 1)
                    .offset(x: arrived ? 0 : -g.size.width * 0.75, y: -4).opacity(reveal ? 0 : 1)
                Text("있지?").font(.pd(56, .heavy)).foregroundStyle(Color(hex: 0x191F28))
                    .scaleEffect(reveal ? 1 : 0.85).opacity(reveal ? 1 : 0)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(Rectangle()).onTapGesture(perform: done)
        .task {
            withAnimation(.easeOut(duration: 1)) { arrived = true }
            try? await Task.sleep(nanoseconds: 1_120_000_000)
            withAnimation(.easeOut(duration: 0.32)) { reveal = true }
            try? await Task.sleep(nanoseconds: 820_000_000)
            done()
        }
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
    }
}
