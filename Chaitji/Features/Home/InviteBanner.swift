import SwiftUI

/// 홈 친구초대 배너 (안드로이드 InviteBannerView): 차가 왼쪽으로 나갔다가 오른쪽에서 다시 달려와요.
struct InviteBanner: View {
    var paused = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    private let H: CGFloat = 128, road: CGFloat = 104, carW: CGFloat = 132, carX: CGFloat = 6

    var body: some View {
        Button(action: action) {
            TimelineView(.animation(minimumInterval: 1 / 40, paused: paused || still)) { t in
                Canvas { c, size in draw(&c, size.width, still ? 0 : t.date.timeIntervalSinceReferenceDate * 1000) }
            }
            .frame(height: H).background(LinearGradient(colors: [Color(hex: 0x1F5FE8), Color(hex: 0x3F7DFA)], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("친구 태우면 선물상자, 친구도 나도 10~1,000P. 초대하기")
    }

    private func draw(_ c: inout GraphicsContext, _ w: CGFloat, _ now: Double) {
        let t = CGFloat(now.truncatingRemainder(dividingBy: 5600))
        var dx: CGFloat = 0, tilt: CGFloat = 0, speed: CGFloat = 0
        func ease(_ k: CGFloat) -> CGFloat { 1 - pow(1 - k, 3) }
        switch t {
        case ..<2600: break
        case ..<2950: let k = (t - 2600) / 350; dx = 9 * sin(k * .pi / 2); tilt = -2.5 * k
        case ..<3500: let k = (t - 2950) / 550; dx = 9 - (carW + 50) * k * k; tilt = 2.5; speed = k
        case ..<3750: dx = -(carW + 60); speed = 1
        case ..<4900: let k = (t - 3750) / 1150; dx = (w + 10) * (1 - ease(k)); speed = 1 - k; tilt = 2 * (1 - k)
        default: let k = (t - 4900) / 700; tilt = -3 * sin(k * .pi * 2) * (1 - k)
        }
        // 구름·도로
        let drift = CGFloat(sin(now / 4200)) * 8
        for (x, y, k) in [(34 + drift, 24, 1), (w - 44 - drift, 78, 1.2)] as [(CGFloat, CGFloat, CGFloat)] {
            for (ox, oy, r) in [(0, 0, 8), (11, -4, 11), (23, 0, 8)] as [(CGFloat, CGFloat, CGFloat)] {
                c.fill(Path(ellipseIn: CGRect(x: x + ox * k - r * k, y: y + oy * k - r * k, width: 2 * r * k, height: 2 * r * k)), with: .color(.white.opacity(0.15)))
            }
        }
        c.fill(Path(CGRect(x: 0, y: road, width: w, height: H - road)), with: .color(Color(hex: 0x1B2638)))
        let flow = t < 2950 || t >= 4900 ? 0 : (t - 2950) / 1950
        var x = -44 + (ease(flow) * 264).truncatingRemainder(dividingBy: 44)
        while x < w { c.fill(Path(roundedRect: CGRect(x: x, y: road + 13, width: 24, height: 3), cornerRadius: 1.5), with: .color(Brand.yellow)); x += 44 }
        // 바람 줄
        let left = carX + dx
        if speed > 0.05 {
            for (y, len) in [(58, 46), (74, 66), (90, 38)] as [(CGFloat, CGFloat)] {
                c.fill(Path(roundedRect: CGRect(x: left + carW + 4, y: y, width: len * speed, height: 2.5), cornerRadius: 1.2), with: .color(.white.opacity(0.59 * speed)))
            }
        }
        // 글자·버튼
        let tx = carX + carW + 10, room = w - tx - 14
        func line(_ s: String, _ y: CGFloat, _ size: CGFloat, _ color: Color) {
            var r = c.resolve(Text(s).font(.pd(size, .heavy)).foregroundColor(color))
            let m = r.measure(in: CGSize(width: 1000, height: 100))
            if m.width > room { r = c.resolve(Text(s).font(.pd(size * room / m.width, .heavy)).foregroundColor(color)) }
            c.draw(r, at: CGPoint(x: tx, y: y), anchor: .leading)
        }
        line("친구 태우면 선물상자!", 28, 19, .white)
        line("친구도 나도 10~1,000P", 51, 13.5, Color(hex: 0xFFE27A))
        let pop = t >= 4900 ? 1 + 0.08 * sin((t - 4900) / 700 * .pi) : 1
        c.drawLayer { b in
            b.translateBy(x: tx + 44, y: 82); b.scaleBy(x: pop, y: pop)
            b.fill(Path(roundedRect: CGRect(x: -44, y: -15, width: 88, height: 30), cornerRadius: 15), with: .color(Brand.yellow))
            b.draw(Text("초대하기 ›").font(.pd(14, .bold)).foregroundColor(Brand.dark), at: .zero)
        }
        // 자동차
        let img = c.resolve(Image("invite_car_cut")), s = carW / max(1, img.size.width)
        c.fill(Path(ellipseIn: CGRect(x: left + 8, y: road + 6.5, width: carW - 16, height: 6)), with: .color(.black.opacity(0.35)))
        let bob = CGFloat(sin(now / 260)) * 0.7
        c.drawLayer { k in
            k.translateBy(x: left, y: road + 10 - 182 * s); k.scaleBy(x: s, y: s)
            k.translateBy(x: 144, y: 180); k.rotate(by: .degrees(tilt)); k.translateBy(x: -144, y: -180)
            k.draw(img, in: CGRect(x: 0, y: bob, width: img.size.width, height: img.size.height))
            for wx in [69.7, 219.2] as [CGFloat] {
                k.drawLayer { q in
                    q.translateBy(x: wx, y: 153.3 + bob); q.rotate(by: .radians(dx / s / 27))
                    func disc(_ r: CGFloat, _ h: UInt32) { q.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)), with: .color(Color(hex: h))) }
                    disc(18, 0x8C95A3); disc(15.6, 0xEEF1F5)
                    for i in 0..<4 {
                        let a = CGFloat(i) * .pi / 4
                        q.stroke(Path { $0.move(to: CGPoint(x: -13.5 * cos(a), y: -13.5 * sin(a))); $0.addLine(to: CGPoint(x: 13.5 * cos(a), y: 13.5 * sin(a))) }, with: .color(Color(hex: 0x9AA3B1)), lineWidth: 3)
                    }
                    disc(5.3, 0x5B6574)
                }
            }
        }
    }
}
