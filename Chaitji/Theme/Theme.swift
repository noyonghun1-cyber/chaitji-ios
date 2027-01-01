import SwiftUI

/// 안드로이드 colors.xml / RewardsDashboard 색상 그대로
enum Brand {
    static let yellow = Color(hex: 0xFFCA05)
    static let blue = Color(hex: 0x2F6DF6)
    static let ink = Color(hex: 0x111111)
    static let gray = Color(hex: 0x8A8F98)
    static let surface = Color(hex: 0xF5F6F8)

    // 안드로이드 공통
    static let navy = Color(hex: 0x17263A)          // ev_navy
    static let page = Color(hex: 0xF4F6FA)          // 홈/혜택 배경
    static let dark = Color(hex: 0x141A24)          // 히어로 글자·다크 카드
    static let text = Color(red: 24 / 255, green: 27 / 255, blue: 32 / 255)
    static let muted = Color(red: 113 / 255, green: 119 / 255, blue: 130 / 255)
    static let line = Color(hex: 0xE3E8EF)
    static let navLine = Color(hex: 0xE8EAEE)
    static let navInactive = Color(hex: 0xA6B0BC)
    static let link = Color(red: 50 / 255, green: 107 / 255, blue: 250 / 255)
    static let iosBlue = Color(hex: 0x007AFF)
    static let red = Color(hex: 0xF04452)
    static let softYellow = Color(hex: 0xFFF6D1)
    static let grayButton = Color(hex: 0xF0F2F5)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// 안드로이드와 같은 Pretendard 글꼴 (Regular / Bold / ExtraBold)
extension Font {
    enum PD { case regular, bold, heavy }
    static func pd(_ size: CGFloat, _ w: PD = .regular) -> Font {
        switch w {
        case .regular: return .custom("Pretendard-Regular", fixedSize: size)
        case .bold: return .custom("Pretendard-Bold", fixedSize: size)
        case .heavy: return .custom("Pretendard-ExtraBold", fixedSize: size)
        }
    }
    func heavy() -> Font { weight(.heavy) }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
    /// 흰 배경 + 둥근 모서리 (안드로이드 solid(...) 배경)
    func box(_ color: Color = .white, _ radius: CGFloat = 20, stroke: Color? = nil, width: CGFloat = 1) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color))
            .overlay { if let stroke { RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(stroke, lineWidth: width) } }
    }
}

/// Android 벡터 아이콘 (Assets.xcassets/Android) 을 틴트해서 표시
struct AIcon: View {
    let name: String
    var size: CGFloat = 22
    var tint: Color? = nil
    init(_ name: String, _ size: CGFloat = 22, tint: Color? = nil) { self.name = name; self.size = size; self.tint = tint }
    var body: some View {
        if let tint {
            Image(name).renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size).foregroundStyle(tint)
        } else {
            Image(name).resizable().scaledToFit().frame(width: size, height: size)
        }
    }
}

/// 안드로이드 ic_emo_* 3D 이모지
struct Emo: View {
    let name: String
    var size: CGFloat
    init(_ name: String, _ size: CGFloat = 38) { self.name = name; self.size = size }
    var body: some View { Image("ic_emo_\(name)").resizable().scaledToFit().frame(width: size, height: size) }
}

extension Int64 {
    var pointText: String { ko + "P" }
}

/// 아이폰 지역 설정과 상관없이 숫자는 한국식(1,090)으로 보여줘요
extension BinaryInteger {
    var ko: String { formatted(IntegerFormatStyle<Self>().locale(Locale(identifier: "ko_KR"))) }
}
