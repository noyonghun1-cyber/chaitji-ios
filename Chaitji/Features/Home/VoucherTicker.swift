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
    /// 손가락이 마지막으로 움직인 때 (이 직후의 탭은 무시)
    @State private var movedAt = Date.distantPast
    /// 세로 스크롤에 손가락을 뺏겨 onEnded 가 안 불려도 저절로 false 로 돌아와요
    @GestureState private var touching = false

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
                                // Button 은 위아래로 밀다가 손을 떼도 눌려서, 움직이지 않은 '톡' 만 받아요
                                VoucherCard(item: item)
                                    .contentShape(Rectangle())
                                    .onTapGesture { if Date().timeIntervalSince(movedAt) > 0.35 { onOpen(item) } }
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
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 6)
                    .updating($touching) { _, on, _ in on = true }
                    .onChanged { v in
                        movedAt = Date()
                        guard loops else { return }
                        if !dragging {
                            // 위아래로 미는 손짓은 화면 스크롤에 맡기고, 옆으로 밀 때만 띠를 잡아요
                            guard abs(v.translation.width) > abs(v.translation.height) else { return }
                            base = offset(at: Date()); dragging = true
                        }
                        dragX = v.translation.width
                    }
            )
            .onChange(of: touching) { on in
                guard !on else { return }
                movedAt = Date()
                guard dragging else { return }
                base = wrap(base - dragX, setWidth)
                dragX = 0; dragging = false
                anchor = Date().addingTimeInterval(2.5)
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
