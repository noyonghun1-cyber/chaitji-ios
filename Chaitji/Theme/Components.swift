import SwiftUI

/// 일부 모서리만 둥근 사각형 (iOS 16 호환)
struct Corners: Shape {
    var radius: CGFloat
    var corners: UIRectCorner
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: corners,
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}

/// 섹션 제목 19 굵게 (안드로이드 sectionTitle)
struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.pd(19, .bold)).foregroundStyle(Brand.text).padding(.bottom, 10)
    }
}

/// 노란/회색 둥근 버튼 (안드로이드 미션 버튼)
struct PillButton: View {
    let title: String
    var active: Bool = true
    var height: CGFloat = 40
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.pd(15, .bold))
                .foregroundStyle(active ? Brand.dark : Color(hex: 0x5B6574))
                .padding(.horizontal, 16).frame(minWidth: 64, minHeight: height)
                .box(active ? Brand.yellow : Brand.grayButton, 12)
        }.buttonStyle(.plain).disabled(!active)
    }
}

/// 큰 노란 버튼 (전체 폭)
struct YellowButton: View {
    let title: String
    var enabled = true
    var height: CGFloat = 54
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.pd(17, .bold)).foregroundStyle(enabled ? Brand.dark : Color(hex: 0x8A93A0))
                .frame(maxWidth: .infinity, minHeight: height)
                .box(enabled ? Brand.yellow : Color(hex: 0xE8EAEE), 16)
        }.buttonStyle(.plain).disabled(!enabled)
    }
}

/// 파란 그라데이션 버튼 (로그인·길찾기·글쓰기)
struct BlueGradientButton: View {
    let title: String
    var icon: String? = nil
    var height: CGFloat = 52
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { AIcon(icon, 20, tint: .white) }
                Text(title).font(.pd(16, .bold)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .background(LinearGradient(colors: [Color(hex: 0x3F7BF7), Color(hex: 0x2459D8)], startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }.buttonStyle(.plain)
    }
}

/// 상단 뒤로가기 + 제목 (전체 화면용)
struct BackHeader: View {
    var title: String = ""
    var tint: Color = Brand.dark
    var close: () -> Void
    var body: some View {
        HStack(spacing: 6) {
            Button(action: close) {
                Image(systemName: "arrow.left").font(.system(size: 22, weight: .medium)).foregroundStyle(tint)
                    .frame(width: 44, height: 44)
            }.accessibilityLabel("뒤로")
            if !title.isEmpty { Text(title).font(.pd(19, .bold)).foregroundStyle(tint) }
            Spacer()
        }.padding(.horizontal, 8)
    }
}
