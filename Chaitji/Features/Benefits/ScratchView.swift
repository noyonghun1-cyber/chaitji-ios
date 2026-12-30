import SwiftUI

/// 복권긁기 (안드로이드 ScratchScreen 과 같은 구성): 매일 1장 무료 + 광고 보면 1장 더.
/// 당첨 금액과 확률은 서버가 정하고, 확률표는 서버 값을 그대로 보여줘요.
struct ScratchView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = RewardsStore.shared
    @State private var state: ScratchState?
    @State private var error: String?
    @State private var amount: Int64?
    @State private var revealed = false
    @State private var cardId = 0
    @State private var busy = false
    @State private var showOdds = false
    @State private var scratching = false
    private let api = RewardsAPI()
    private let cream = Color(hex: 0xFFF4C2), orange = Color(hex: 0xE8590C)

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "복권긁기") { dismiss() }
            ScrollView {
                VStack(spacing: 0) {
                    if let s = state { content(s) }
                    else if let error {
                        Text(error).font(.pd(15)).foregroundStyle(Brand.muted).padding(.top, 80).padding(.bottom, 16)
                        big("다시 시도") { Task { await load() } }
                    } else { ProgressView().padding(.top, 100) }
                }.padding(.horizontal, 16).padding(.bottom, 32)
            }.scrollDisabled(scratching)
        }
        .background(cream.ignoresSafeArea())
        .overlay {
            if showOdds, let s = state {
                BrandDialog(title: "복권 당첨 확률", confirm: "확인했어요", onCancel: { showOdds = false }, onConfirm: { showOdds = false }) {
                    VStack(spacing: 10) {
                        Text("한 장마다 아래 확률로 하나가 나와요.").font(.pd(14)).foregroundStyle(Brand.muted)
                        VStack(spacing: 8) {
                            ForEach(s.odds, id: \.self) { o in DialogRow(label: "\(o.points.formatted())P", value: "\(Self.trim(o.percent))%", strong: true) }
                        }.padding(14).box(Color(hex: 0xF4F5F7), 14)
                    }
                }
            }
        }
        .task { await load() }
    }

    static func trim(_ p: Double) -> String { p == p.rounded() ? "\(Int(p))" : "\(p)" }

    private func load() async {
        error = nil
        do { state = try await api.scratchState(); store.scratchTickets = state?.tickets ?? 0 } catch {
            #if DEBUG
            if AppRouter.demo { state = .demo; return }
            #endif
            self.error = error.localizedDescription }
    }

    @ViewBuilder private func content(_ s: ScratchState) -> some View {
        Text("긁으면 최대 10,000P!").font(.pd(26, .heavy)).foregroundStyle(Brand.text).padding(.top, 6)
        Text("매일 1장 무료 · 광고 보면 한 장 더").font(.pd(14)).foregroundStyle(Color(hex: 0x7A6500)).padding(.top, 8).padding(.bottom, 14)
        Text("남은 복권 \(s.tickets)장").font(.pd(13, .heavy)).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 6)
            .background(Capsule().fill(Brand.dark)).padding(.bottom, 14)

        let playing = s.tickets > 0 || amount != nil
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white).shadow(color: .black.opacity(0.1), radius: 4, y: 2)
            VStack(spacing: 4) {
                Image("ic3d_scratch").resizable().scaledToFit().frame(width: 54, height: 54)
                if let a = amount {
                    Text("+\(a.formatted())P").font(.pd(40, .heavy)).foregroundStyle(orange).scaleEffect(revealed ? 1 : 0.6)
                    Text(a >= 1000 ? "축하해요! 큰 당첨이에요 🎉" : "당첨! 포인트가 적립됐어요").font(.pd(15, .bold)).foregroundStyle(Brand.text)
                } else if !playing {
                    Text(s.adAvailable ? "오늘 복권을 다 긁었어요\n광고 보면 한 장 더!" : "오늘 복권을 다 긁었어요\n내일 또 한 장 받아요")
                        .font(.pd(15, .bold)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3)
                }
            }
            if playing {
                ScratchFoil(ready: amount != nil, revealed: $revealed, scratching: $scratching) { draw() }
                    .id(cardId).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }.frame(height: 190)

        action(s).padding(.top, 14)

        if !s.winners.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("최근 큰 당첨").font(.pd(16, .heavy)).foregroundStyle(Brand.text)
                ForEach(Array(s.winners.prefix(5).enumerated()), id: \.offset) { _, w in
                    HStack {
                        Text("🎉 \(w.name)님").font(.pd(14, .bold)).foregroundStyle(Brand.text); Spacer()
                        Text("\(w.amount.formatted())P 당첨").font(.pd(14, .heavy)).foregroundStyle(orange)
                    }
                }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).box().padding(.top, 12)
        }
        Button { showOdds = true } label: {
            Text("포인트는 즉시 적립돼요 · 확률 안내").font(.pd(12)).foregroundStyle(Color(hex: 0x8A7A3A)).padding(.vertical, 10)
        }.padding(.top, 18)
        Text("복권 이벤트는 차있지가 운영하며 Apple은 후원사가 아니고 이벤트와 관련이 없습니다.")
            .font(.pd(11)).foregroundStyle(Color(hex: 0x8A7A3A)).multilineTextAlignment(.center)
    }

    @ViewBuilder private func action(_ s: ScratchState) -> some View {
        if let a = amount, revealed {
            if a >= 1000 { big("친구에게 자랑하기") { InviteShare.text(InviteShare.bragText(s.code, a)) } }
            if s.tickets > 0 { big("한 장 더 긁기") { reset() }.padding(.top, a >= 1000 ? 8 : 0) }
            else if a < 1000 || s.adAvailable { more(s).padding(.top, a >= 1000 ? 8 : 0) }
        } else if s.tickets > 0 || amount != nil {
            big("위 복권을 손가락으로 긁어 보세요", on: false) {}
        } else { more(s) }
    }

    @ViewBuilder private func more(_ s: ScratchState) -> some View {
        if s.adAvailable {
            big("광고 보고 한 장 더 긁기", on: !busy) {
                Task {
                    busy = true; defer { busy = false }
                    guard await AdService.shared.show() else { store.toast = "광고를 끝까지 보면 한 장 더 드려요."; return }
                    do { let e = try await api.scratchAdTicket(); state?.extra = e; state?.adAvailable = false; reset() }
                    catch { store.toast = error.localizedDescription }
                }
            }
        } else { big("내일 또 한 장 받아요", on: false) {} }
    }

    private func big(_ t: String, on: Bool = true, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.pd(17, .bold)).foregroundStyle(on ? Brand.dark : Color(hex: 0x8A94A3)).frame(maxWidth: .infinity, minHeight: 56)
                .box(on ? Brand.yellow : Color(hex: 0xE9EBEF), 14)
        }.buttonStyle(.plain).disabled(!on)
    }

    private func reset() { amount = nil; revealed = false; cardId += 1 }

    /// 처음 긁는 순간 한 번만 서버에서 뽑아요
    private func draw() {
        guard !busy, amount == nil else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let d = try await api.scratchDraw()
                state?.free = d.free; state?.extra = d.extra
                store.setBalance(d.balance); store.scratchTickets = state?.tickets ?? 0
                amount = d.amount
            } catch { store.toast = error.localizedDescription; reset() }
        }
    }
}

/// 손가락으로 긁으면 지워지는 은박. 절반 넘게 긁으면 모두 벗겨져요.
private struct ScratchFoil: View {
    let ready: Bool
    @Binding var revealed: Bool
    @Binding var scratching: Bool
    let onStart: () -> Void
    @State private var lines: [[CGPoint]] = []
    @State private var cleared = Set<Int>()
    @State private var started = false
    @State private var enough = false
    private let cell: CGFloat = 12, brush: CGFloat = 34

    var body: some View {
        GeometryReader { g in
            ZStack {
                Canvas { c, size in
                    let r = CGRect(origin: .zero, size: size)
                    c.fill(Path(r), with: .linearGradient(Gradient(colors: [Color(hex: 0xC9CED6), Color(hex: 0xEEF0F3), Color(hex: 0xB8BEC8)]),
                                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                    var stripes = Path()
                    var x = -size.height
                    while x < size.width { stripes.move(to: CGPoint(x: x, y: size.height)); stripes.addLine(to: CGPoint(x: x + size.height, y: 0)); x += 22 }
                    c.stroke(stripes, with: .color(.white.opacity(0.2)), lineWidth: 6)
                    c.draw(Text("여기를 긁어 보세요").font(.pd(20, .heavy)).foregroundColor(Color(hex: 0x5B6574)), at: CGPoint(x: size.width / 2, y: size.height / 2 - 10))
                    c.draw(Text("최대 10,000P").font(.pd(13, .bold)).foregroundColor(Color(hex: 0x6B7280)), at: CGPoint(x: size.width / 2, y: size.height / 2 + 18))
                    c.blendMode = .destinationOut
                    for l in lines {
                        var p = Path(); p.addLines(l.count == 1 ? [l[0], CGPoint(x: l[0].x + 0.1, y: l[0].y)] : l)
                        c.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: brush, lineCap: .round, lineJoin: .round))
                    }
                }
                if !started { Hand() }
            }
            .opacity(revealed ? 0 : 1)
            .contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    scratching = true
                    if !started { started = true; onStart() }
                    if v.translation == .zero || lines.isEmpty { lines.append([v.location]) }
                    let from = lines[lines.count - 1].last ?? v.location
                    lines[lines.count - 1].append(v.location)
                    mark(from, v.location, g.size)
                }
                .onEnded { _ in scratching = false })
            .allowsHitTesting(!revealed)
            .onChange(of: ready) { r in open(r) }   // 옛 iOS는 이 안에서 바뀌기 전 ready 를 볼 수 있어 새 값을 넘겨요
        }
        .accessibilityElement().accessibilityLabel("복권. 두 번 탭하면 긁어요").accessibilityAddTraits(.isButton)
        .accessibilityAction { if !started { started = true; onStart() }; enough = true; open() }
        .onDisappear { scratching = false }
    }

    private func mark(_ a: CGPoint, _ b: CGPoint, _ size: CGSize) {
        let cols = max(1, Int(size.width / cell)), rows = max(1, Int(size.height / cell)), reach = Int(brush / 2 / cell)
        let n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / cell))
        for i in 0...n {
            let t = CGFloat(i) / CGFloat(n), cx = Int((a.x + (b.x - a.x) * t) / cell), cy = Int((a.y + (b.y - a.y) * t) / cell)
            for y in (cy - reach)...(cy + reach) where y >= 0 && y < rows { for x in (cx - reach)...(cx + reach) where x >= 0 && x < cols { cleared.insert(y * cols + x) } }
        }
        if !enough, Double(cleared.count) / Double(cols * rows) > 0.55 { enough = true; open() }
    }

    private func open(_ isReady: Bool? = nil) {
        guard isReady ?? ready, enough, !revealed else { return }
        scratching = false
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.6)) { revealed = true }
    }

    /// "여기 긁어요" 손짓
    private struct Hand: View {
        var body: some View {
            TimelineView(.animation) { t in
                let k = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2) / 2.2 / 0.7
                Text("👆").font(.system(size: 44)).rotationEffect(.degrees(-12))
                    .offset(x: k < 1 ? sin(k * .pi * 3) * 70 : 0, y: 28 + min(k, 1) * 16).opacity(k < 1 ? min(1, k * 6) : 0)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
