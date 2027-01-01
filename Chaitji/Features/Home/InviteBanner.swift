import SwiftUI

/// 홈 친구초대 배너: 노란 바탕 + 선물상자 (안드로이드 banner_invite 그림과 같음)
struct InviteBanner: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) { Image("banner_invite").resizable().scaledToFit().frame(maxWidth: .infinity) }
            .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("친구 태우면 선물상자, 친구 추천하면 최대 10,000P. 초대하기")
    }
}
