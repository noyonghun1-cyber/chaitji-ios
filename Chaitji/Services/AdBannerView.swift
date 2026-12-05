import SwiftUI
import GoogleMobileAds

/// 목록 중간 광고 (안드로이드 충전소 목록·게시판의 "광고" 카드와 같은 자리)
/// 광고를 못 받아오면 칸을 통째로 숨겨요.
struct AdBannerView: View {
    var label = "광고"
    @State private var loaded = false
    @State private var failed = false

    var body: some View {
        if !failed {
            VStack(spacing: 6) {
                Text(label).font(.pd(11)).foregroundStyle(Brand.muted)
                BannerAd(loaded: $loaded, failed: $failed).frame(width: 320, height: 100)
            }
            .padding(.vertical, 8).frame(maxWidth: .infinity)
            .box(.white, 18, stroke: Color(hex: 0xE2E8EF))
            .opacity(loaded ? 1 : 0)
            .frame(height: loaded ? nil : 1)
        }
    }
}

private struct BannerAd: UIViewRepresentable {
    @Binding var loaded: Bool
    @Binding var failed: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> BannerView {
        let v = BannerView(adSize: AdSizeLargeBanner)
        v.adUnitID = Bundle.main.object(forInfoDictionaryKey: "ADMOB_BANNER_UNIT") as? String ?? "ca-app-pub-3940256099942544/2934735716"
        v.delegate = context.coordinator
        DispatchQueue.main.async {
            v.rootViewController = UIApplication.shared.topViewController
            v.load(Request())
        }
        return v
    }

    func updateUIView(_ v: BannerView, context: Context) {}

    final class Coordinator: NSObject, BannerViewDelegate {
        let parent: BannerAd
        init(_ p: BannerAd) { parent = p }
        func bannerViewDidReceiveAd(_ bannerView: BannerView) { parent.loaded = true }
        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) { parent.failed = true }
    }
}
