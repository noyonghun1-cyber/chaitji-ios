import SwiftUI
import FirebaseAuth

/// 마이 — 안드로이드 차있지 MyScreen 과 같은 구성
/// 프로필 → 보유 포인트(교환하기 · 포인트 내역 · 내 상품함) → 내 차·주행 → 알림·설정 → 고객 안내 → 계정
struct MyView: View {
    static let site = "https://xn--1u5bq4b00c.kr"
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @ObservedObject private var profile = ProfileStore.shared
    @State private var sheet: MySheet?
    @State private var confirmDelete = false

    enum MySheet: String, Identifiable { case vehicle, profile; var id: String { rawValue } }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("마이").font(.pd(24, .heavy)).foregroundStyle(Brand.text).padding(.leading, 4).padding(.top, 14).padding(.bottom, 16)
                profileCard
                pointsCard.padding(.top, 12)
                HStack(spacing: 10) {
                    shop("ic3d_gift", "교환소", "상품권 바꾸기", main: true) { router.screen = .exchange }
                    shop("ic3d_box", "내 상품함", "받은 상품권", main: false) { if session.requireLogin() { router.screen = .orders } }
                }.padding(.top, 12)

                section("내 차 · 주행", [
                    row("car", "내 차 관리", drive.carName ?? "등록 안 됨") {
                        guard session.requireLogin() else { return }
                        if !drive.hasAlways { router.showLocationGuide = true } else { router.showCarConnect = true }
                    },
                    row("bolt", "주행 적립 설정", drive.isEnabled ? "켜짐" : "꺼짐") { if session.requireLogin() { sheet = .vehicle } },
                ])
                section("알림 · 설정", [
                    row("🔔", "푸시 알림 설정", nil) { router.screen = .push },
                    row("tv", "광고 개인정보 선택", nil) { openSettings() },
                ])
                section("고객 안내", [
                    row("ic3d_chat", "의견·문의하기", nil) { if session.requireLogin() { router.screen = .inquiry } },
                    row("📢", "공지사항", nil) { open("/notice/") },
                    row("❓", "자주 묻는 질문", nil) { open("/faq/") },
                    row("📄", "이용약관", nil) { open("/terms/") },
                    row("🔒", "개인정보처리방침", nil) { open("/privacy-policy/") },
                ])
                if session.isLoggedIn {
                    Text("계정").font(.pd(14, .bold)).foregroundStyle(Brand.muted).padding(.leading, 4).padding(.top, 22).padding(.bottom, 8)
                    VStack(spacing: 0) {
                        plainRow("로그아웃", color: Brand.text) { session.signOut() }
                        Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1).padding(.horizontal, 18)
                        plainRow("회원 탈퇴", color: Color(hex: 0xE5384B)) { confirmDelete = true }
                    }.box()
                }
                if let error = session.error { Text(error).font(.pd(13)).foregroundStyle(.red).padding(.top, 10) }
                Text("차있지 \(version)").font(.pd(12)).foregroundStyle(Brand.muted)
                    .frame(maxWidth: .infinity).padding(.top, 22).padding(.bottom, 30)
            }
            .padding(.horizontal, 16)
        }
        .background(Brand.page.ignoresSafeArea())
        .task(id: session.user?.uid) { if session.isLoggedIn && !store.loaded { await store.load() } }
        .sheet(item: $sheet) { s in
            Group { switch s {
            case .vehicle: VehicleSettingsView()
            case .profile: ProfileEditView()
            } }
            .environmentObject(router).environmentObject(session)
        }
        .overlay {
            if confirmDelete {
                BrandDialog(title: "정말 탈퇴할까요?", cancel: "취소", confirm: "탈퇴하기",
                            onCancel: { confirmDelete = false },
                            onConfirm: { confirmDelete = false; Task { await session.deleteAccount() } }) {
                    Text("탈퇴하면 모은 포인트와 주행기록이 모두 삭제되고 되돌릴 수 없어요.")
                        .font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                }
            }
        }
    }

    private func open(_ path: String) { if let u = URL(string: Self.site + path) { UIApplication.shared.open(u) } }
    private func openSettings() { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }

    // MARK: 프로필
    private var profileCard: some View {
        HStack(spacing: 14) {
            Image("app_logo").resizable().frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(session.isLoggedIn ? (profile.displayName(session.user) ?? "차있지 드라이버") : "로그인이 필요해요")
                    .font(.pd(20, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                Text(session.isLoggedIn ? "오늘도 안전 운전하세요" : "로그인하고 포인트를 모아 보세요").font(.pd(13)).foregroundStyle(Brand.muted)
            }
            Spacer(minLength: 6)
            Button { if session.isLoggedIn { sheet = .profile } else { session.showLogin = true } } label: {
                Text(session.isLoggedIn ? "닉네임 변경" : "로그인").font(.pd(14, .bold))
                    .foregroundStyle(session.isLoggedIn ? Color(hex: 0x5B6574) : Brand.dark)
                    .padding(.horizontal, 14).frame(minHeight: 40).box(session.isLoggedIn ? Color(hex: 0xF0F2F5) : Brand.yellow, 12)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 18).padding(.vertical, 18).box(.white, 20)
    }

    private var pointsCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("보유 포인트").font(.pd(13)).foregroundStyle(Color(hex: 0x9AA3AF))
                Text(session.isLoggedIn ? store.account.balance.pointText : "— P").font(.pd(26, .heavy)).foregroundStyle(.white)
            }
            Spacer()
            Button { if session.requireLogin() { router.screen = .history } } label: {
                Text("포인트 내역").font(.pd(14, .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10).box(Color(hex: 0x232B38), 12)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 20).padding(.vertical, 18).box(Brand.dark, 20)
    }

    /// 교환소 · 내 상품함 큰 버튼
    private func shop(_ icon: String, _ title: String, _ note: String, main: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(icon).resizable().scaledToFit().frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.pd(16, .heavy)).foregroundStyle(Brand.text).lineLimit(1)
                    Text(note).font(.pd(12)).foregroundStyle(main ? Color(hex: 0x5C4600) : Brand.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 14).padding(.trailing, 10).padding(.vertical, 16).box(main ? Brand.yellow : .white, 20)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    // MARK: 메뉴
    private struct Row: Identifiable { let id = UUID(); let emo: String; let title: String; let value: String?; let action: () -> Void }
    private func row(_ emo: String, _ title: String, _ value: String?, _ action: @escaping () -> Void) -> Row {
        Row(emo: emo, title: title, value: value, action: action)
    }

    private func section(_ title: String, _ rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.pd(14, .bold)).foregroundStyle(Brand.muted).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1).padding(.leading, 64) }
                    Button(action: r.action) {
                        HStack(spacing: 12) {
                            Group {
                                if r.emo.hasPrefix("ic3d_") { Image(r.emo).resizable().scaledToFit().frame(width: 28, height: 28) }
                                else if r.emo.allSatisfy(\.isASCII) { Emo(r.emo, 28) }
                                else { Text(r.emo).font(.system(size: 20)) }
                            }.frame(width: 40, height: 40).box(Color(hex: 0xF3F5F8), 12)
                            Text(r.title).font(.pd(16, .bold)).foregroundStyle(Brand.text)
                            Spacer()
                            if let v = r.value { Text(v).font(.pd(14)).foregroundStyle(Brand.muted) }
                            Text("›").font(.pd(20)).foregroundStyle(Brand.navInactive)
                        }
                        .padding(.horizontal, 14).frame(height: 64).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.box()
        }.padding(.top, 22)
    }

    private func plainRow(_ title: String, color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack { Text(title).font(.pd(16, .bold)).foregroundStyle(color); Spacer() }
                .padding(.horizontal, 18).frame(height: 56).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

// MARK: - 내 차량 (아이폰은 블루투스 대신 위치 '항상 허용'으로 주행 기록)
struct VehicleSettingsView: View {
    @ObservedObject private var drive = DriveTracker.shared
    @EnvironmentObject var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("내 차량 및 주행 적립").font(.pd(20, .bold)).foregroundStyle(Brand.navy).padding(.top, 24)
            Text("내 차를 등록하고 위치를 '항상 허용'으로 두면, 그 차로 운전할 때 자동으로 거리를 기록해요. 22km마다 최대 16P가 쌓여요. 부드럽게 운전할수록 등급이 올라가요.")
                .font(.pd(14)).foregroundStyle(Brand.muted)
            Toggle(isOn: Binding(get: { drive.isEnabled }, set: { drive.isEnabled = $0; if $0 && !drive.hasAlways { dismiss(); router.showLocationGuide = true } })) {
                Text("내 차로 운전하면 자동으로 거리 기록").font(.pd(16, .bold)).foregroundStyle(Brand.navy)
            }.tint(Brand.dark).padding(16).box(Color(hex: 0xF7F8FA), 14)
            HStack { Text("위치 권한").font(.pd(15)).foregroundStyle(Brand.muted); Spacer(); LocationStatusChip(status: drive.authStatus) }
                .padding(16).box(Color(hex: 0xF7F8FA), 14)
            if !drive.hasAlways {
                YellowButton(title: "위치 '항상 허용'으로 바꾸기") { dismiss(); router.showLocationGuide = true }
            }
            Spacer()
        }.padding(.horizontal, 20).presentationDetents([.medium])
    }
}

struct ProfileEditView: View {
    @EnvironmentObject var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("닉네임 변경").font(.pd(20, .bold)).foregroundStyle(Brand.text).padding(.top, 24)
            Text("홈과 마이에 보이는 이름이에요.").font(.pd(14)).foregroundStyle(Brand.muted)
            TextField("닉네임 (2~20자)", text: $name).font(.pd(16)).padding(14).box(Color(hex: 0xF7F9FC), 14, stroke: Brand.line)
            if let error { Text(error).font(.pd(13)).foregroundStyle(.red) }
            YellowButton(title: "저장") {
                let n = name.trimmingCharacters(in: .whitespaces)
                guard (2...20).contains(n.count), let u = Auth.auth().currentUser else { error = "닉네임은 2~20자로 입력해 주세요."; return }
                Task {
                    do { try await ProfileStore.shared.save(u, n); RewardsStore.shared.toast = "닉네임을 변경했어요."; dismiss() }
                    catch { self.error = "닉네임을 저장하지 못했어요." }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20).presentationDetents([.height(320)])
        .onAppear { name = ProfileStore.shared.displayName(session.user) ?? "" }
    }
}
