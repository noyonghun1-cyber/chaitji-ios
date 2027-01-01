import SwiftUI

/// 계정마다 한 번 뜨는 친구초대 배너 창 (안드로이드 InviteWelcomeDialog). 로그인 전 첫 실행에도 한 번 떠요.
/// 확률 안내 숫자는 functions/rewards/scratch.js 의 DEFAULT_BOX_TIERS 와 같아야 해요.
struct InviteWelcomeDialog: View {
    let onInvite: () -> Void
    let onClose: () -> Void
    @State private var showOdds = false
    private let navy = Color(hex: 0x0A1226)

    var body: some View {
        GeometryReader { g in
            // 비율 332:520, 좌우 여백 24, 높이는 화면의 75%까지
            let height = min((g.size.width - 48) * 520 / 332, g.size.height * 0.75)
            let width = height * 332 / 520
            ZStack {
                Color.black.opacity(0.72).ignoresSafeArea()
                VStack(alignment: .trailing, spacing: 4) {
                    card.frame(width: width, height: height).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    Button(action: onClose) {
                        Text("닫기").font(.pd(15, .bold)).foregroundStyle(.white).frame(minWidth: 64, minHeight: 48)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                if showOdds { odds }
            }
        }
        .transition(.opacity)
    }

    private var card: some View {
        ZStack {
            navy
            Color.clear.overlay { Image("invite_banner_shooter").resizable().scaledToFill() }.clipped().accessibilityHidden(true)
            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("친구초대하면").font(.pd(19, .bold)).foregroundStyle(.white)
                    Text("최대 10,000P").font(.pd(43, .heavy)).foregroundStyle(Color(hex: 0xFFD21F)).lineLimit(1).minimumScaleFactor(0.5)
                }.padding(.horizontal, 18).padding(.top, 24)
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    Text("친구가 첫 출석하면 둘 다 상자를 열어요").font(.pd(14.5, .bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                    Button { showOdds = true } label: {
                        Text("확률 안내").font(.pd(12.5)).underline().foregroundStyle(Color(hex: 0xC9D1E0)).frame(minHeight: 40).padding(.horizontal, 16)
                    }
                    Button(action: onInvite) {
                        Text("친구 초대하기").font(.pd(17, .bold)).foregroundStyle(Brand.dark).frame(maxWidth: .infinity, minHeight: 54).box(Brand.yellow, 14)
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 18).padding(.top, 44).padding(.bottom, 18)
                .background(LinearGradient(colors: [navy.opacity(0), navy.opacity(0.9), navy], startPoint: .top, endPoint: .bottom))
            }
        }
    }

    private var odds: some View {
        BrandDialog(title: "상자 확률", confirm: "확인했어요", onCancel: { showOdds = false }, onConfirm: { showOdds = false }) {
            VStack(spacing: 10) {
                Text("상자를 열면 아래 확률로 포인트가 나와요.").font(.pd(14)).foregroundStyle(Brand.muted)
                VStack(spacing: 8) {
                    DialogRow(label: "100~199P", value: "80%", strong: true)
                    DialogRow(label: "200~299P", value: "15%", strong: true)
                    DialogRow(label: "300~399P", value: "4.99%", strong: true)
                    DialogRow(label: "10,000P", value: "0.01%", strong: true)
                    DialogRow(label: "만석 상자", value: "친구 10명마다 3,000P", strong: true)
                }.padding(14).box(Color(hex: 0xF4F5F7), 14)
            }
        }
    }

    // MARK: 언제 띄울지 (계정마다 한 번)
    private static var d: UserDefaults { .standard }

    static func shouldShow(uid: String) -> Bool {
        // 로그인 전에 이미 본 사람이 로그인하면 첫 계정에는 다시 띄우지 않아요
        if uid != "guest" && d.bool(forKey: "banner_seen_guest") && d.string(forKey: "banner_guest_taken") == nil {
            d.set(uid, forKey: "banner_guest_taken"); d.set(true, forKey: "banner_seen_\(uid)")
        }
        return !d.bool(forKey: "banner_seen_\(uid)")
    }
    static func markSeen(uid: String) { d.set(true, forKey: "banner_seen_\(uid)") }
}
