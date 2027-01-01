import SwiftUI

/// 홈 "지금 인기 상품권" 띠: 안드로이드와 같이 초당 40pt로 계속 흘러가고, 손으로 밀면 2.5초 멈췄다가 다시 흘러요.
/// 상품권이 3개 이상이면 카드 묶음을 두 번 이어 붙여서 끊김 없이 돌아요. 다른 탭에 있을 때는 멈춰요.
struct VoucherTicker: View {
    let items: [CatalogItem]
    var paused = false
    let onOpen: (CatalogItem) -> Void

    @State private var base: CGFloat = 0
    @State private var anchor = Date()
    @State private var dragging = false
    @State private var dragX: CGFloat = 0

    private static let speed: CGFloat = 40
    private static let cardWidth: CGFloat = 168
    private static let gap: CGFloat = 10
    private static let height: CGFloat = 256

    var body: some View {
        let loops = items.count >= 3
        let setWidth = CGFloat(items.count) * (Self.cardWidth + Self.gap)
        // 카드 줄은 화면보다 넓어서 overlay 안에 둬요 (홈 전체 폭이 넓어지지 않게)
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .overlay(alignment: .leading) {
                TimelineView(.animation(minimumInterval: nil, paused: paused || !loops || dragging)) { ctx in
                    HStack(spacing: Self.gap) {
                        ForEach(0..<(loops ? 2 : 1), id: \.self) { copy in
                            ForEach(items) { item in
                                VoucherCard(item: item)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityAction { onOpen(item) }
                                    .id("\(copy)-\(item.id)")
                                    .accessibilityHidden(copy == 1)
                            }
                        }
                    }
                    .fixedSize()
                    .padding(.leading, 16)
                    .offset(x: loops ? -wrap(offset(at: ctx.date), setWidth) : 0)
                }
            }
            .clipped()
            // SwiftUI 끌기 손짓은 위아래 화면 스크롤을 막아서, 옆으로 밀 때만 시작하는 아이폰 기본 손짓을 써요
            .overlay {
                TickerTouch(
                    onTap: { x in
                        // 누른 자리의 카드 찾기 (카드 사이 빈틈은 무시)
                        guard !items.isEmpty else { return }
                        let pos = x - 16 + (loops ? wrap(offset(at: Date()), setWidth) : 0)
                        let step = Self.cardWidth + Self.gap
                        guard pos >= 0, pos.truncatingRemainder(dividingBy: step) <= Self.cardWidth else { return }
                        let i = Int(pos / step)
                        guard i < items.count * (loops ? 2 : 1) else { return }
                        onOpen(items[i % items.count])
                    },
                    onDrag: { dx in
                        guard loops else { return }
                        if !dragging { base = offset(at: Date()); dragging = true }
                        dragX = dx
                    },
                    onEnd: {
                        guard dragging else { return }
                        base = wrap(base - dragX, setWidth)
                        dragX = 0; dragging = false
                        anchor = Date().addingTimeInterval(2.5)
                    })
                    .accessibilityHidden(true)
            }
            .onChange(of: paused) { p in
                base = offset(at: Date())
                anchor = p ? .distantFuture : Date()
            }
            .onAppear { anchor = paused ? .distantFuture : Date().addingTimeInterval(1) }
    }

    private func offset(at t: Date) -> CGFloat {
        if dragging { return base - dragX }
        return base + CGFloat(max(0, t.timeIntervalSince(anchor))) * Self.speed
    }

    private func wrap(_ x: CGFloat, _ w: CGFloat) -> CGFloat {
        guard w > 0 else { return 0 }
        let r = x.truncatingRemainder(dividingBy: w)
        return r < 0 ? r + w : r
    }
}

/// 톡 누르기와 옆으로 밀기만 받고, 위아래로 미는 손짓은 화면 스크롤에 그대로 넘겨요
private struct TickerTouch: UIViewRepresentable {
    let onTap: (CGFloat) -> Void
    let onDrag: (CGFloat) -> Void
    let onEnd: () -> Void

    func makeCoordinator() -> C { C(self) }
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        v.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(C.tap(_:))))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(C.pan(_:)))
        pan.delegate = context.coordinator
        v.addGestureRecognizer(pan)
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.parent = self }

    final class C: NSObject, UIGestureRecognizerDelegate {
        var parent: TickerTouch
        init(_ parent: TickerTouch) { self.parent = parent }
        @objc func tap(_ g: UITapGestureRecognizer) { parent.onTap(g.location(in: g.view).x) }
        @objc func pan(_ g: UIPanGestureRecognizer) {
            switch g.state {
            case .began, .changed: parent.onDrag(g.translation(in: g.view).x)
            default: parent.onEnd()
            }
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y)
        }
    }
}
