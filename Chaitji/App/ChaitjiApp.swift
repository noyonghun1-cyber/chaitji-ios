import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import FirebaseMessaging
import KakaoSDKCommon
import KakaoSDKAuth
import GoogleSignIn
import UserNotifications

extension Notification.Name { static let openTrips = Notification.Name("openTrips"); static let openedFromPush = Notification.Name("openedFromPush") }

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        #if DEBUG
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        AppCheck.setAppCheckProviderFactory(AppAttestFactory())
        #endif
        FirebaseApp.configure()
        if let key = Bundle.main.object(forInfoDictionaryKey: "KAKAO_APP_KEY") as? String, !key.isEmpty {
            KakaoSDK.initSDK(appKey: key)
        }
        UNUserNotificationCenter.current().delegate = self
        Task { @MainActor in PushCenter.shared.start(); await PushCenter.shared.refresh() }
        // 주행 감지: 중요 위치 변경으로 백그라운드 재실행될 때도 여기서 다시 시작
        Task { @MainActor in DriveTracker.shared.start() }
        Task { @MainActor in try? await Task.sleep(nanoseconds: 1_000_000_000); AdService.shared.start() }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
        Task { @MainActor in await PushCenter.shared.register() }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        if r.notification.request.content.userInfo["openTrips"] as? Bool == true {
            await MainActor.run { NotificationCenter.default.post(name: .openTrips, object: nil) }
        } else if let target = r.notification.request.content.userInfo["target"] as? String {
            await MainActor.run { NotificationCenter.default.post(name: .openedFromPush, object: nil); PushCenter.shared.open(target) }
        }
    }
}

final class AppAttestFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? { AppAttestProvider(app: app) }
}

@main
struct ChaitjiApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var session = SessionStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .onOpenURL { url in
                    if InviteCode.handle(url) { AppRouter.shared.tab = .home; return }
                    if AuthApi.isKakaoTalkLoginUrl(url) { _ = AuthController.handleOpenUrl(url: url) }
                    else { GIDSignIn.sharedInstance.handle(url) }
                }
        }
    }
}
