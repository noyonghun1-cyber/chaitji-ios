import SwiftUI

/// 홈 로고 (안드로이드 playLogo / replayCar): 차가 왼쪽에서 달려와 멈추면 글자와 "있지?" 배지가 나오고, 4.5초마다 차만 한 바퀴 돌아와요.
struct HomeLogo: View {
    var active = true
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var carX: CGFloat = 0
    @State private var carTilt = 0.0
    @State private var carAlpha = 1.0
    @State private var textIn = true
    @State private var badge: CGFloat = 1
    @State private var played = false

    var body: some View {
        HStack(spacing: 0) {
            Emo("car", 30).scaleEffect(x: -1).rotationEffect(.degrees(carTilt)).offset(x: carX).opacity(carAlpha)
            Text("차있지").font(.pd(22, .heavy)).foregroundStyle(Brand.dark).padding(.leading, 6)
                .opacity(textIn ? 1 : 0).offset(x: textIn ? 0 : -18)
            Text("있지?").font(.pd(11, .heavy)).foregroundStyle(Brand.yellow)
                .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Brand.dark))
                .scaleEffect(badge).padding(.leading, 8)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore).accessibilityLabel("차있지")
        .task(id: active && !still) {
            guard active && !still else { settle(); return }
            if !played { played = true; await enter() }
            while !Task.isCancelled {
                await wait(4500)
                if Task.isCancelled { break }
                await lap()
            }
            settle()
        }
    }

    private var width: CGFloat { UIScreen.main.bounds.width }
    private func wait(_ ms: UInt64) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }
    /// 중간에 화면을 옮겨도 로고가 어중간하게 남지 않게 제자리로
    private func settle() { carX = 0; carTilt = 0; carAlpha = 1; textIn = true; badge = 1 }

    private func enter() async {
        carX = -width * 0.6; textIn = false; badge = 0
        await wait(30)
        withAnimation(.easeOut(duration: 0.65)) { carX = 0 }
        withAnimation(.easeOut(duration: 0.38).delay(0.42)) { textIn = true }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.55).delay(0.76)) { badge = 1 }
        await wait(650)
        await brake()
    }

    private func brake() async {
        withAnimation(.easeOut(duration: 0.11)) { carTilt = -8 }
        await wait(110)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { carTilt = 0 }
    }

    private func lap() async {
        withAnimation(.easeOut(duration: 0.16)) { carX = -14 }
        await wait(160)
        withAnimation(.easeIn(duration: 0.32)) { carX = width; carAlpha = 0 }
        await wait(330)
        if Task.isCancelled { return }
        carX = -width * 0.6; carAlpha = 1
        await wait(30)
        withAnimation(.easeOut(duration: 0.65)) { carX = 0 }
        await wait(650)
        withAnimation(.easeOut(duration: 0.14)) { badge = 1.18 }
        await brake()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { badge = 1 }
    }
}
