import SwiftUI

/// 로그인 전 홈 포인트 칸 "달리는 길": 차가 동전 4개를 향해 달리는 그림 (안드로이드 GuideRoadView, 움직임 없음)
struct GuideRoad: View {
    var body: some View {
        Canvas { c, size in
            let top = size.height - 20
            c.fill(Path(CGRect(x: 0, y: top, width: size.width, height: 20)), with: .color(Color(hex: 0xE5E7EB)))
            var line = Path()
            line.move(to: CGPoint(x: 0, y: top + 10)); line.addLine(to: CGPoint(x: size.width, y: top + 10))
            c.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 2, dash: [12, 9]))
            // 차는 오른쪽을 보게 좌우로 뒤집어요
            var car = c
            car.translateBy(x: 90, y: 0); car.scaleBy(x: -1, y: 1)
            car.draw(c.resolve(Image("ic_emo_car")), in: CGRect(x: 18, y: 0, width: 54, height: 54))
            // 동전 더미 그림에서 왼쪽 위 "P" 동전만 잘라 써요
            let coins = c.resolve(Image("ic3d_coins"))
            let side: CGFloat = 26, from: CGFloat = 100
            let step = (size.width - 20 - side - from) / 3
            for i in 0..<4 {
                let box = CGRect(x: from + step * CGFloat(i), y: top - side - 4, width: side, height: side)
                let full = side / 0.422
                var one = c
                one.clip(to: Path(ellipseIn: box))
                one.draw(coins, in: CGRect(x: box.minX - full * 0.086, y: box.minY - full * 0.113, width: full, height: full))
            }
        }
        .frame(height: 62).accessibilityHidden(true)
    }
}
