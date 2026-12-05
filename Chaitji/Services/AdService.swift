import Foundation
import GoogleMobileAds
import AppTrackingTransparency
import UIKit

/// 보상형 광고 (안드로이드와 같은 흐름: 광고 끝까지 시청 → 서버 claim 호출)
@MainActor
final class AdService: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = AdService()
    private var rewarded: RewardedAd?
    private var earned = false
    private var finish: ((Bool) -> Void)?

    private var unitID: String { Bundle.main.object(forInfoDictionaryKey: "ADMOB_REWARDED_UNIT") as? String ?? "ca-app-pub-3940256099942544/1712485313" }

    /// 앱 시작 시: 추적 허용 팝업(ATT) → 광고 SDK 시작
    func start() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-noATT") { return }
        #endif
        ATTrackingManager.requestTrackingAuthorization { _ in
            Task { @MainActor in
                MobileAds.shared.start(completionHandler: nil)
                await self.preload()
            }
        }
    }

    func preload() async {
        rewarded = try? await RewardedAd.load(with: unitID, request: Request())
        rewarded?.fullScreenContentDelegate = self
    }

    /// 끝까지 보면 true
    func show() async -> Bool {
        if rewarded == nil { await preload() }
        guard let ad = rewarded, let root = UIApplication.shared.topViewController else { return false }
        earned = false
        return await withCheckedContinuation { cont in
            finish = { cont.resume(returning: $0) }
            ad.present(from: root) { [weak self] in self?.earned = true }
        }
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in self.complete() }
    }
    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in self.earned = false; self.complete() }
    }
    private func complete() {
        rewarded = nil
        finish?(earned); finish = nil
        Task { await preload() }
    }
}
