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
    private static let height: CGFloat = 206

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
                                Button { onOpen(item) } label: { VoucherCard(item: item) }
                                    .buttonStyle(.plain)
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
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { v in
                        guard loops else { return }
                        if !dragging { base = offset(at: Date()); dragging = true }
                        dragX = v.translation.width
                    }
                    .onEnded { _ in
                        guard loops else { return }
                        base = wrap(base - dragX, setWidth)
                        dragX = 0; dragging = false
                        anchor = Date().addingTimeInterval(2.5)
                    }
            )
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
