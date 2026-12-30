import SwiftUI

/// 마이 > 푸시 알림 설정 (안드로이드 PushSettingsScreen 과 같은 구성)
struct PushSettingsView: View {
    @ObservedObject private var push = PushCenter.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "푸시 알림 설정") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !push.systemAllowed {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("🔕 기기 알림이 꺼져 있어요").font(.pd(16, .heavy)).foregroundStyle(Brand.text)
                            Text("알림을 켜야 아래 알림을 받을 수 있어요.").font(.pd(13)).foregroundStyle(Brand.muted)
                            YellowButton(title: "알림 켜기") { Task { await push.turnOn() } }.padding(.top, 6)
                        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).box(Brand.softYellow, 20).padding(.bottom, 14)
                    }
                    section("포인트 알림", PushCenter.kinds.filter { !$0.news })
                    section("소식", PushCenter.kinds.filter(\.news))
                    title("방해 금지")
                    row("🌙 밤 10시 ~ 아침 7시 조용히", "포인트 알림은 보내지 않고, 상품권 소식은 소리 없이 와요",
                        Binding(get: { PushCenter.quietHours }, set: { push.setQuiet($0) }))
                        .padding(.horizontal, 18).padding(.vertical, 6).box(.white, 20)
                    Text("주행 완료 알림은 마이 > 주행 적립 설정에서 관리해요.").font(.pd(12)).foregroundStyle(Brand.muted)
                        .frame(maxWidth: .infinity).padding(.top, 18)
                }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 28)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .task { await push.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in Task { await push.refresh() } }
    }

    private func title(_ t: String) -> some View {
        Text(t).font(.pd(14, .bold)).foregroundStyle(Brand.muted).padding(.leading, 4).padding(.top, 14).padding(.bottom, 8)
    }

    private func section(_ t: String, _ kinds: [PushCenter.Kind]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title(t)
            VStack(spacing: 0) {
                ForEach(kinds) { k in
                    if k.key != kinds.first?.key { Rectangle().fill(Brand.line).frame(height: 1) }
                    row(k.title, k.desc, Binding(get: { PushCenter.isEnabled(k.key) }, set: { push.setEnabled(k.key, $0) }))
                }
            }.padding(.horizontal, 18).padding(.vertical, 6).box(.white, 20)
        }
    }

    private func row(_ t: String, _ d: String, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: 4) {
                Text(t).font(.pd(15, .bold)).foregroundStyle(Brand.text)
                Text(d).font(.pd(12.5)).foregroundStyle(Brand.muted).lineSpacing(2)
            }
        }.tint(Brand.yellow).padding(.vertical, 12)
    }
}
