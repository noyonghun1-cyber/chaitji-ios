import UIKit
import KakaoSDKShare
import KakaoSDKTemplate

/// 친구초대 보내기 (안드로이드 InviteScreen.shareKakaoCard 와 같은 카드)
@MainActor
enum InviteShare {
    static func link(_ code: String) -> String { "https://chaitji.web.app/i/\(code)" }

    static func kakao(_ code: String) {
        guard let url = URL(string: link(code)), let image = URL(string: "https://chaitji.web.app/assets/invite-card.png"),
              ShareApi.isKakaoTalkSharingAvailable() else { text(inviteText(code)); return }
        let to = Link(webUrl: url, mobileWebUrl: url)
        let card = FeedTemplate(content: Content(title: "옆자리 비워 놨어, 같이 타자!", imageUrl: image, imageWidth: 800, imageHeight: 400,
                                                 description: "차있지에 가입하고 첫 출석하면 열려요.\n10~1,000P가 들어 있어요.", link: to),
                                buttons: [Button(title: "선물 열러 가기", link: to)])
        ShareApi.shared.shareDefault(templatable: card) { result, _ in
            DispatchQueue.main.async {
                if let r = result { UIApplication.shared.open(r.url) } else { text(inviteText(code)) }
            }
        }
    }

    static func inviteText(_ code: String) -> String {
        "내 차에 자리 하나 비었어. 같이 타자! 🚗\n차있지에 가입하고 첫 출석하면 선물상자가 열려요 (10~1,000P).\n초대 코드: \(code)\n\(link(code))"
    }
    static func nudgeText(_ code: String) -> String {
        "차있지 첫 출석체크만 하면 선물상자가 열려! 🎁\n앱 열고 출석체크 눌러 줘.\n\(link(code))"
    }
    static func bragText(_ code: String, _ amount: Int64) -> String {
        "차있지 복권에서 \(amount.formatted())P 당첨됐어요! 🎉\n이 링크로 가입하고 첫 출석하면 너도 나도 선물상자(10~1,000P)를 받아요!\n초대 코드: \(code)\n\(link(code))"
    }

    /// 아이폰 기본 공유 창
    static func text(_ s: String) {
        guard let top = UIApplication.shared.topViewController else { return }
        let v = UIActivityViewController(activityItems: [s], applicationActivities: nil)
        v.popoverPresentationController?.sourceView = top.view
        top.present(v, animated: true)
    }
}
