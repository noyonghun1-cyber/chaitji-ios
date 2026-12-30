import SwiftUI

/// 스크롤 맨 위에서 더 끌어내려도 화면이 따라 내려오지 않게 해요 (안드로이드와 같은 느낌).
/// 색이 있는 머리글이 화면 위에 붙어 있는 홈·내 차에서 써요. ScrollView 의 '안쪽 내용'에 붙이세요.
private struct NoBounceView: UIViewRepresentable {
    final class Probe: UIView {
        private var watch: NSKeyValueObservation?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, watch == nil else { return }
            var v = superview
            while let cur = v, !(cur is UIScrollView) { v = cur.superview }
            guard let scroll = v as? UIScrollView else { return }
            scroll.bounces = false
            // SwiftUI 가 화면을 다시 그리며 값을 되돌려도 유지
            watch = scroll.observe(\.bounces, options: [.new]) { s, _ in if s.bounces { s.bounces = false } }
        }
    }
    func makeUIView(context: Context) -> Probe { let p = Probe(); p.isUserInteractionEnabled = false; return p }
    func updateUIView(_ v: Probe, context: Context) {}
}

extension View {
    func noBounce() -> some View { background(NoBounceView().frame(width: 0, height: 0)) }
}
