import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @EnvironmentObject var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var emailMode = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack { Spacer(); Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Brand.ink) } }
                Image(systemName: "bolt.fill").font(.system(size: 44, weight: .black)).foregroundStyle(Brand.ink)
                    .frame(width: 84, height: 84).background(Brand.yellow).clipShape(RoundedRectangle(cornerRadius: 22))
                Text("차있지").font(.title.bold())
                Text("로그인하고 주행·걸음·출석 포인트를 모아보세요").font(.subheadline).foregroundStyle(Brand.gray)
                    .padding(.bottom, 12)

                SignInWithAppleButton(.signIn) { session.prepareApple($0) } onCompletion: { r in
                    Task { await session.finishApple(r) }
                }
                .signInWithAppleButtonStyle(.black).frame(height: 52).clipShape(RoundedRectangle(cornerRadius: 12))

                loginButton("카카오로 시작하기", bg: Color(hex: 0xFEE500), fg: .black, icon: "message.fill") { await session.signInKakao() }
                loginButton("네이버로 시작하기", bg: Color(hex: 0x03C75A), fg: .white, icon: "n.square.fill") { await session.signInNaver() }
                loginButton("Google로 시작하기", bg: .white, fg: .black, icon: "g.circle.fill", border: true) { await session.signInGoogle() }

                if emailMode {
                    TextField("이메일", text: $email).textContentType(.emailAddress).keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never).padding().background(Brand.surface).clipShape(RoundedRectangle(cornerRadius: 12))
                    SecureField("비밀번호 (6자 이상)", text: $password).padding().background(Brand.surface).clipShape(RoundedRectangle(cornerRadius: 12))
                    HStack {
                        loginButton("로그인", bg: Brand.ink, fg: .white) { await session.signInEmail(email, password) }
                        loginButton("회원가입", bg: Brand.surface, fg: Brand.ink) { await session.createEmail(email, password) }
                    }
                } else {
                    Button("이메일로 로그인") { emailMode = true }.font(.footnote).foregroundStyle(Brand.gray).padding(.top, 4)
                }

                if let error = session.error {
                    Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
                }
            }
            .padding(24)
        }
        .disabled(session.busy)
        .overlay { if session.busy { ProgressView().controlSize(.large) } }
    }

    private func loginButton(_ title: String, bg: Color, fg: Color, icon: String? = nil, border: Bool = false,
                             action: @escaping () async -> Void) -> some View {
        Button { Task { await action() } } label: {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title).fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(fg).background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(border ? 0.15 : 0)))
        }
    }
}
