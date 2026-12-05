import SwiftUI
import UIKit

/// 화면 왼쪽 끝에서 오른쪽으로 쓸면 뒤로 가기 (전체 화면 페이지용)
struct SwipeBack: ViewModifier {
    let action: () -> Void
    @State private var dx: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: dx)
            .overlay(alignment: .leading) {
                // 왼쪽 가장자리 24pt에서 시작하는 드래그만 받음 (가로 스크롤과 안 겹치게)
                Color.clear.frame(width: 24).contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { v in dx = max(0, v.translation.width) }
                            .onEnded { v in
                                if v.translation.width > 90 || v.predictedEndTranslation.width > 220 {
                                    withAnimation(.easeOut(duration: 0.18)) { dx = UIScreen.main.bounds.width }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                                        var t = Transaction(); t.disablesAnimations = true
                                        withTransaction(t) { action() }
                                        dx = 0
                                    }
                                } else {
                                    withAnimation(.spring(response: 0.25)) { dx = 0 }
                                }
                            }
                    )
            }
    }
}

extension View {
    func swipeBack(_ action: @escaping () -> Void) -> some View { modifier(SwipeBack(action: action)) }
}

/// 내비게이션 바를 숨긴 화면에서도 아이폰 기본 "옆으로 쓸어서 뒤로"가 되게
extension UINavigationController: UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
