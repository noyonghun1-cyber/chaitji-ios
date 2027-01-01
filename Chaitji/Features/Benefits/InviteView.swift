import SwiftUI
import WebKit

/// 친구초대 (안드로이드 InviteScreen 과 같은 규칙·그림): 친구가 가입하고 첫 출석하면 친구도 나도 상자, 10명이 차면 만석 상자(3,000P).
struct InviteView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = RewardsStore.shared
    @State private var state: InviteState?
    @State private var error: String?
    @State private var departed = false
    @State private var driving = false
    @State private var code = InviteCode.pending ?? ""
    @State private var opening: InviteState.Box?
    @State private var showOdds = false
    @State private var busy = false
    private let api = RewardsAPI()
    private let sky = Color(hex: 0xFFC907), blue = Color(hex: 0x3169FA)

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "친구초대") { dismiss() }.background(sky)
            ScrollView {
                if let s = state { VStack(spacing: 0) { scene(s); panel(s) } }
                else if let error {
                    VStack(spacing: 16) {
                        Text(error).font(.pd(15)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                        big("다시 시도", Brand.yellow, Brand.dark) { Task { await load() } }
                    }.padding(18).padding(.top, 90)
                } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 120) }
            }
        }
        .background { VStack(spacing: 0) { sky.frame(height: 200); Color.white }.ignoresSafeArea() }
        .task { await load() }
        .fullScreenCover(item: $opening, onDismiss: { Task { await load() } }) { OpenBoxView(box: $0) }
        .overlay {
            if showOdds, let s = state {
                BrandDialog(title: "상자 확률", confirm: "확인했어요", onCancel: { showOdds = false }, onConfirm: { showOdds = false }) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("상자를 열면 아래 확률로 포인트가 나와요. 구간 안에서는 1P 단위로 모두 같은 확률이에요.")
                                .font(.pd(13)).foregroundStyle(Brand.muted).padding(.bottom, 4)
                            Text("상자").font(.pd(14, .heavy)); rows(s.boxOdds)
                            Text("만석 상자").font(.pd(14, .heavy)).padding(.top, 8); DialogRow(label: "친구 10명마다", value: "3,000P")
                        }.padding(14).box(Color(hex: 0xF4F5F7), 14)
                    }.frame(maxHeight: 340)
                }
            }
        }
    }

    private func rows(_ t: [InviteState.Tier]) -> some View {
        ForEach(t, id: \.self) { DialogRow(label: $0.min == $0.max ? "\($0.min.ko)P" : "\($0.min.ko)~\($0.max.ko)P", value: "\(ScratchView.trim($0.percent))%") }
    }

    private func load() async {
        error = nil
        do {
            let s = try await api.inviteState()
            if !s.unopened.contains(where: { $0.kind == "full" }) { departed = false }
            driving = false; state = s
        } catch {
            #if DEBUG
            if AppRouter.demo { state = .demo; return }
            #endif
            if state == nil { self.error = error.localizedDescription } }
    }

    private func scene(_ s: InviteState) -> some View {
        let late = !s.waiting.isEmpty && s.seats.count < InviteState.seatCount
        // 그림의 자리는 4개라 10명이 차면 만석, 그 전에는 최대 3명까지 그려요
        let drawn = s.seats.count >= InviteState.seatCount ? 4 : min(s.seats.count, 3)
        let rode = s.unopened.contains { $0.kind == "mine" }
        return InviteSceneWeb(script: "showScene(\(drawn),\(rode),\(late),\(departed),\(s.cars),false)", follow: driving ? "drive()" : nil)
            .aspectRatio(390.0 / 236.0, contentMode: .fit)
            .accessibilityElement().accessibilityLabel("\(InviteState.seatCount)자리 중 \(s.seats.count)명이 탄 자동차")
            .overlay(alignment: .topLeading) {
                HStack(spacing: 6) {
                    chip("받은 포인트 ", "\(s.totalPoints.ko)P")
                    if s.cars > 0 { chip("채운 차 ", "\(s.cars)대") }
                }.padding(.leading, 12).padding(.top, 10)
            }
            .padding(.bottom, 22).background(Color(hex: 0x2A323E))
    }

    private func chip(_ a: String, _ b: String) -> some View {
        (Text(a).foregroundColor(.white) + Text(b).foregroundColor(sky)).font(.pd(14, .heavy))
            .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(Brand.dark))
    }

    private func panel(_ s: InviteState) -> some View {
        let n = s.seats.count
        let next = s.unopened.first { $0.kind == "mine" } ?? s.unopened.first
        let late = s.waiting.first
        let guide = "친구가 가입하고 첫 출석하면 열려요.\n상자에서 100~10,000P가 나와요."
        let head: (String, String) = {
            if next?.kind == "mine" { return ("\(next?.friendName ?? "친구")님이 탔어요!", "내 상자도 하나 도착했어요.") }
            if next?.kind == "full" {
                // 예전 4명 기준으로 받은 만석 상자(full_1 …)는 3,000P가 아니에요
                let ten = (Int(next?.id.replacingOccurrences(of: "full_", with: "") ?? "") ?? 0) > 1000
                return departed ? ("만석 상자가 도착했어요!", ten ? "3,000P가 들어 있어요." : "열어서 포인트를 확인해 보세요.")
                    : ("가득 찼어요!", ten ? "출발하면 3,000P 만석 상자가 와요." : "출발하면 만석 상자가 와요.")
            }
            if let late { return ("\(late)님이 거의 다 왔어요", "가입은 했고, 첫 출석만 하면 타요.") }
            if n == 0 { return (s.cars > 0 ? "새 차가 왔어요!" : "친구를 태우면\n둘 다 상자를 받아요", guide) }
            return ("\(InviteState.seatCount - n)명 더 모으면 3,000P", guide)
        }()
        return VStack(alignment: .leading, spacing: 0) {
            Text(head.0).font(.pd(25, .heavy)).foregroundStyle(Brand.text).lineSpacing(4)
            Text(head.1).font(.pd(15)).foregroundStyle(Brand.muted).lineSpacing(3).padding(.top, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                ForEach(0..<InviteState.seatCount, id: \.self) { seat($0, s) }
            }.padding(.top, 14)
            HStack(spacing: 10) {
                Image("invite_box_full").resizable().scaledToFit().frame(width: 34, height: 34)
                Text("친구 10명 만석 상자").font(.pd(15, .bold)).foregroundStyle(.white); Spacer()
                Text("3,000P").font(.pd(18, .heavy)).foregroundStyle(sky)
            }.padding(.leading, 12).padding(.trailing, 16).padding(.vertical, 8).box(Brand.dark, 16).padding(.top, 10)

            Group {
                if let next, next.kind == "full", !departed {
                    big(driving ? "출발!" : "출발하기", Brand.dark, .white) {
                        guard !driving else { return }
                        driving = true
                        Task { try? await Task.sleep(nanoseconds: 1_650_000_000); departed = true; driving = false }
                    }
                } else if let next { big(next.kind == "full" ? "만석 상자 열기" : "내 상자 열기", next.kind == "full" ? Brand.dark : blue, .white) { opening = next } }
                else if let late { big("\(late)님에게 출석 알려주기", Brand.yellow, Brand.dark) { InviteShare.text(InviteShare.nudgeText(s.code)) } }
                else if s.riders >= s.maxInvites { big("초대 보상은 친구 \(s.maxInvites)명까지예요", Color(hex: 0xE9EBEF), Color(hex: 0x8A94A3)) {} }
                else { big("카카오톡으로 선물상자 보내기", Brand.yellow, Brand.dark) { InviteShare.kakao(s.code) } }
            }.padding(.top, 18)

            if next == nil && n < InviteState.seatCount {
                HStack(spacing: 0) {
                    small("초대 코드 복사") { UIPasteboard.general.string = s.code; store.toast = "초대 코드를 복사했어요." }
                    small("상자 확률 보기") { showOdds = true }
                }
            }
            if let b = s.friendBox, !b.opened {
                HStack(spacing: 10) {
                    Image("invite_box_friend").resizable().scaledToFit().frame(width: 44, height: 44)
                    Text("친구가 보낸 선물상자가 있어요").font(.pd(15, .heavy)).foregroundStyle(Brand.text); Spacer(minLength: 4)
                    PillButton(title: "열기", active: true) { opening = b }
                }.padding(12).box(Color(hex: 0xE6EDFF), 18).padding(.top, 14)
            }
            if s.friendBox == nil { codeInput(s) }
            Text("상자는 친구가 가입하고 첫 출석체크를 마쳐야 열려요. 초대 보상은 친구 \(s.maxInvites)명까지예요.")
                .font(.pd(12)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(2).frame(maxWidth: .infinity).padding(.top, 22)
        }
        .padding(18).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading)
        .background(Corners(radius: 26, corners: [.topLeft, .topRight]).fill(.white)).padding(.top, -22)
    }

    private func seat(_ i: Int, _ s: InviteState) -> some View {
        let seat = i < s.seats.count ? s.seats[i] : nil
        let late = seat == nil && i == s.seats.count && !s.waiting.isEmpty
        let sub = seat.map { $0.opened ? "+\($0.amount.ko)P" : "상자 도착" } ?? (late ? "출석 전" : "상자 1개")
        let fill: UInt32 = seat != nil ? 0xFFF1C0 : late ? 0xEAF0FF : 0xF1F3F6
        let line = seat != nil ? sky : late ? blue : Color(hex: 0xC9CFD9)
        return VStack(spacing: 4) {
            Text(seat?.name ?? (late ? s.waiting[0] : "\(i + 1)명")).font(.pd(13, .heavy)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.7)
            Text(sub).font(.pd(11, .bold)).foregroundStyle(late ? blue : Brand.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 4).padding(.vertical, 9).frame(maxWidth: .infinity).box(Color(hex: fill), 16)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(line, style: StrokeStyle(lineWidth: 2, dash: seat != nil ? [] : [5, 4])))
    }

    private func codeInput(_ s: InviteState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("초대 코드가 있나요?").font(.pd(15, .heavy)).foregroundStyle(Brand.text)
            HStack(spacing: 8) {
                TextField("6자리 코드", text: $code).font(.pd(16)).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .padding(.horizontal, 14).frame(height: 46).box(.white, 12)
                    .onChange(of: code) { v in let c = String(v.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6)); if c != v { code = c } }
                PillButton(title: "등록", active: !busy) { redeem() }
            }
            Text("가입 후 7일 안에, 첫 출석체크를 한 뒤 등록할 수 있어요.").font(.pd(12)).foregroundStyle(Brand.muted)
        }.padding(16).box(Brand.page, 18).padding(.top, 16)
    }

    private func redeem() {
        guard !busy else { return }
        guard code.count == 6 else { store.toast = "초대 코드 6자리를 입력해 주세요."; return }
        busy = true; InviteCode.pending = code
        Task {
            defer { busy = false }
            do { try await api.inviteRedeem(code); InviteCode.pending = nil; store.toast = "친구가 보낸 선물상자를 받았어요!"; await load() }
            catch { store.toast = error.localizedDescription; InviteCode.clearIfFinal(error.localizedDescription) }
        }
    }

    private func small(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Text(t).font(.pd(14, .bold)).foregroundStyle(Brand.muted).frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(.plain)
    }
    private func big(_ t: String, _ bg: Color, _ fg: Color, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Text(t).font(.pd(17, .bold)).foregroundStyle(fg).frame(maxWidth: .infinity, minHeight: 56).box(bg, 14) }.buttonStyle(.plain)
    }
}

/// 상자 열기: 세 번 톡톡 누르면 열려요. 금액은 서버가 정해 둔 값.
private struct OpenBoxView: View {
    let box: InviteState.Box
    @Environment(\.dismiss) private var dismiss
    @State private var taps = 0
    @State private var amount: Int64?
    @State private var error: String?
    @State private var done = false

    private var kindName: String { box.kind == "full" ? "만석 상자" : box.kind == "friend" ? "친구가 보낸 선물상자" : "내 상자" }
    private var art: String { box.kind == "full" ? "violet" : box.kind == "friend" ? "red" : "blue" }

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: kindName, tint: .white) { dismiss() }
            Text(done ? "\((amount ?? 0).ko)P가 나왔어요!" : "\(kindName)를 열어요").font(.pd(26, .heavy)).foregroundStyle(.white).padding(.top, 26)
            Text(error ?? (done ? "내 포인트로 들어왔어요." : "세 번 누르면 열려요.")).font(.pd(15)).foregroundStyle(Color(hex: 0xD5DDF2))
                .multilineTextAlignment(.center).padding(.top, 8).padding(.horizontal, 24)
            InviteSceneWeb(script: "showBox('\(art)',0)", follow: done ? "setStep(3)" : taps > 0 && taps < 3 ? "setStep(\(taps))" : nil, onTap: tap)
                .frame(height: 300).padding(.top, 10).accessibilityHidden(true)
            if done { Text("\((amount ?? 0).ko)P").font(.pd(48, .heavy)).foregroundStyle(Color(hex: 0xFFC907)).transition(.scale) }
            else {
                HStack(spacing: 10) { ForEach(0..<3, id: \.self) { i in Circle().fill(i < taps ? Color(hex: 0xFFC907) : .white.opacity(0.28)).frame(width: 12, height: 12) } }.padding(.top, 18)
            }
            Spacer()
            Button { if done || error != nil { dismiss() } else { tap() } } label: {
                Text(done ? (box.kind == "full" ? "새 차 받기" : "확인") : error != nil ? "닫기" : "상자 누르기").font(.pd(17, .bold)).foregroundStyle(Brand.dark)
                    .frame(maxWidth: .infinity, minHeight: 56).box(Brand.yellow, 14)
            }.buttonStyle(.plain).padding(20)
        }
        .background(LinearGradient(colors: [Color(hex: 0x2C3A63), Color(hex: 0x18213A)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func tap() {
        guard !done, error == nil, taps < 3 else { return }
        taps += 1
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        if taps == 1 {
            Task {
                do { let r = try await RewardsAPI().inviteOpenBox(box.id); RewardsStore.shared.setBalance(r.balance); amount = r.amount; reveal() }
                catch { self.error = error.localizedDescription }
            }
        }
        reveal()
    }
    private func reveal() {
        guard taps >= 3, amount != nil, !done else { return }
        Task { try? await Task.sleep(nanoseconds: 380_000_000); withAnimation(.spring()) { done = true } }
    }
}

/// 안드로이드와 같은 그림 파일(invite_scene.html)을 투명 웹뷰로 그려요
private struct InviteSceneWeb: UIViewRepresentable {
    /// 처음(또는 내용이 바뀌면) 그리는 그림
    let script: String
    /// 이미 그린 그림에 이어서 하는 동작
    var follow: String?
    var onTap: (() -> Void)?

    func makeCoordinator() -> C { C() }
    func makeUIView(context: Context) -> WKWebView {
        let conf = WKWebViewConfiguration()
        conf.userContentController.add(Proxy(context.coordinator), name: "tap")
        conf.userContentController.addUserScript(WKUserScript(source: "window.App={tap:()=>window.webkit.messageHandlers.tap.postMessage(1)}", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let w = WKWebView(frame: .zero, configuration: conf)
        w.isOpaque = false; w.backgroundColor = .clear; w.scrollView.backgroundColor = .clear
        w.scrollView.isScrollEnabled = false; w.scrollView.contentInsetAdjustmentBehavior = .never
        w.isUserInteractionEnabled = onTap != nil
        w.navigationDelegate = context.coordinator
        if let u = Bundle.main.url(forResource: "invite_scene", withExtension: "html"), let html = try? String(contentsOf: u, encoding: .utf8) { w.loadHTMLString(html, baseURL: nil) }
        return w
    }
    func updateUIView(_ w: WKWebView, context: Context) { let c = context.coordinator; c.want = self; c.sync(w) }

    final class C: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var want: InviteSceneWeb?
        private var ready = false, drawn: String?, followed: String?
        func sync(_ w: WKWebView) {
            guard ready, let want else { return }
            if drawn != want.script { drawn = want.script; followed = nil; w.evaluateJavaScript(want.script) }
            if let f = want.follow, followed != f { w.evaluateJavaScript(f) }
            followed = want.follow
        }
        func webView(_ w: WKWebView, didFinish n: WKNavigation!) { ready = true; sync(w) }
        func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) { want?.onTap?() }
    }
    /// 웹뷰가 처리기를 강하게 잡아서 화면이 안 지워지는 것 방지
    final class Proxy: NSObject, WKScriptMessageHandler {
        weak var t: C?
        init(_ t: C) { self.t = t }
        func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) { t?.userContentController(u, didReceive: m) }
    }
}
