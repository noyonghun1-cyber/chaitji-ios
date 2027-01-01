import FirebaseFunctions
import Photos
import SwiftUI
import UIKit
import WebKit

/// 댕댕육아 (안드로이드 PuppyScreen). 화면은 Resources/Puppy 의 파일만 쓰고 인터넷 주소는 열지 않아요.
/// 계정마다 폰에 바로 저장하고, 닫거나 앱을 내릴 때 서버(rewardsPuppy)에도 보관해요. 실제 포인트는 주지 않아요.
struct PuppyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject var session: SessionStore
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var steps = StepCounter.shared
    @StateObject private var game = PuppyGame()
    private let peach = Color(hex: 0xF9B9A0)

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "댕댕육아") { game.back { dismiss() } }
            switch game.state {
            case .loading:
                Spacer(); Text("강아지를 데려오는 중…").font(.pd(15)).foregroundStyle(Brand.dark); Spacer()
            case .failed:
                Spacer()
                VStack(spacing: 16) {
                    Text("인터넷 연결을 확인해 주세요.").font(.pd(16, .bold)).foregroundStyle(Brand.dark)
                    YellowButton(title: "다시 시도") { Task { await game.load(session.user?.uid ?? "") } }
                }.padding(.horizontal, 24)
                Spacer()
            case .ready:
                PuppyWeb(game: game, today: today).ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .background(peach.ignoresSafeArea())
        .task { steps.start(); await game.load(session.user?.uid ?? "") }
        .onChange(of: phase) { p in if p != .active { game.upload() } }
        .onDisappear { game.upload() }
    }

    /// 걸음 권한이 없으면 steps = -1
    private var today: String {
        let n = steps.authorized || steps.todaySteps > 0 ? steps.todaySteps : -1
        return "{\"steps\":\(n),\"meters\":\(store.account.driveMetersToday)}"
    }
}

@MainActor
final class PuppyGame: ObservableObject {
    enum State { case loading, ready, failed }
    @Published var state = State.loading
    weak var web: WKWebView?
    private var key = ""
    /// 서버 저장본을 확인했을 때만 서버에 올려요 (못 보고 덮어쓰는 것 방지)
    private var canUpload = false
    private var uploaded: String?
    private static let maxSave = 60_000

    var saved: String? { UserDefaults.standard.string(forKey: key) }

    func save(_ json: String) { if !key.isEmpty && json.utf8.count <= Self.maxSave * 3 && json.utf16.count <= Self.maxSave { UserDefaults.standard.set(json, forKey: key) } }

    func load(_ uid: String) async {
        key = "puppy_\(uid)"; canUpload = false; state = .loading
        #if DEBUG
        // 시뮬레이터 화면 확인용 (-demo): 서버 없이 바로 열어요
        if AppRouter.demo { state = .ready; return }
        #endif
        let local = saved
        do {
            let call = Functions.functions(region: "asia-northeast3").httpsCallable("rewardsPuppy")
            call.timeoutInterval = local == nil ? 20 : 3
            let r = try await call.call(["op": "load"])
            let remote = (r.data as? [String: Any])?["data"] as? String
            if let remote, Self.savedAt(remote) > Self.savedAt(local) { save(remote) }
            canUpload = true; uploaded = remote; state = .ready
        } catch let e as NSError {
            // 서버 기능이 없으면(NOT_FOUND) 폰에만 저장하며 시작해요. 폰에 강아지가 있으면 바로 열어요.
            let missing = e.domain == FunctionsErrorDomain && e.code == FunctionsErrorCode.notFound.rawValue
            state = local != nil || missing ? .ready : .failed
        }
    }

    private static func savedAt(_ json: String?) -> Double {
        guard let json, let o = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] else { return 0 }
        return (o["sv"] as? NSNumber)?.doubleValue ?? 1
    }

    func upload() {
        guard canUpload, state == .ready, let json = saved, json != uploaded else { return }
        uploaded = json
        Task {
            do { _ = try await Functions.functions(region: "asia-northeast3").httpsCallable("rewardsPuppy").call(["op": "save", "data": json]) }
            catch { if uploaded == json { uploaded = nil } }
        }
    }

    /// 뒤로: 게임 안에 열린 창이 있으면 그것부터 닫아요
    func back(_ close: @escaping () -> Void) {
        guard state == .ready, let web else { close(); return }
        web.evaluateJavaScript("window.puppyBack?puppyBack():false") { r, _ in if r as? Bool != true { close() } }
    }
}

private struct PuppyWeb: UIViewRepresentable {
    let game: PuppyGame
    let today: String

    func makeCoordinator() -> C { C(game) }

    func makeUIView(context: Context) -> WKWebView {
        let conf = WKWebViewConfiguration()
        let c = context.coordinator
        conf.userContentController.add(c, name: "save")
        conf.userContentController.addScriptMessageHandler(c, contentWorld: .page, name: "photo")
        // 안드로이드의 App 다리와 같은 이름. load·today 는 바로 값을 돌려줘야 해서 미리 넣어 둬요.
        let shim = """
        window.App={_s:\(Self.quote(game.saved)),_t:\(Self.quote(today)),
        load(){return this._s},save(j){this._s=j;window.webkit.messageHandlers.save.postMessage(j)},
        today(){return this._t},photo(d){return window.webkit.messageHandlers.photo.postMessage(d)}};
        """
        conf.userContentController.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let w = WKWebView(frame: .zero, configuration: conf)
        w.isOpaque = false; w.backgroundColor = .clear; w.scrollView.backgroundColor = .clear
        w.scrollView.bounces = false; w.scrollView.contentInsetAdjustmentBehavior = .never
        w.navigationDelegate = c
        game.web = w
        #if DEBUG
        print("PUPPY page", Bundle.main.url(forResource: "index", withExtension: "html")?.path ?? "없음")
        #endif
        if let page = Bundle.main.url(forResource: "index", withExtension: "html") {
            w.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) { w.evaluateJavaScript("window.App&&(App._t=\(Self.quote(today)))") }

    static func dismantleUIView(_ w: WKWebView, coordinator: C) {
        w.configuration.userContentController.removeAllScriptMessageHandlers()
    }

    /// 자바스크립트 문자열로 안전하게 넣기
    private static func quote(_ s: String?) -> String {
        guard let s, let d = try? JSONSerialization.data(withJSONObject: [s]), let a = String(data: d, encoding: .utf8) else { return "null" }
        return String(a.dropFirst().dropLast())
    }

    final class C: NSObject, WKNavigationDelegate, WKScriptMessageHandler, WKScriptMessageHandlerWithReply {
        private let game: PuppyGame
        init(_ game: PuppyGame) { self.game = game }

        func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
            if let json = m.body as? String { Task { @MainActor in game.save(json) } }
        }

        /// 사진 찍기: 사진 앱에 저장
        func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
            guard let url = m.body as? String, let comma = url.firstIndex(of: ","),
                  let data = Data(base64Encoded: String(url[url.index(after: comma)...])), UIImage(data: data) != nil else { replyHandler(false, nil); return }
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                guard status == .authorized || status == .limited else { DispatchQueue.main.async { replyHandler(false, nil) }; return }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
                }) { ok, _ in DispatchQueue.main.async { replyHandler(ok, nil) } }
            }
        }

        #if DEBUG
        // 시뮬레이터 확인용 기록
        func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
            print("PUPPY loaded", w.bounds.size)
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                w.evaluateJavaScript("JSON.stringify([typeof puppyBack, document.querySelector('main').offsetHeight, document.body.innerText.slice(0,120)])") { r, e in print("PUPPY js", r ?? "", e ?? "") }
            }
        }
        func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { print("PUPPY fail", e) }
        func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { print("PUPPY fail early", e) }
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) { print("PUPPY process ended") }
        #endif

        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(a.request.url?.isFileURL == true ? .allow : .cancel)
        }
    }
}
