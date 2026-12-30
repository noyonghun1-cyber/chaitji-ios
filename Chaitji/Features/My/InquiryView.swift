import SwiftUI

/// 마이 > 의견·문의하기 (안드로이드 InquiryScreen): 글을 보내고 내 문의와 답변을 봐요. 답변은 관리자 앱에서 써요.
struct InquiryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "idea"
    @State private var text = ""
    @State private var items: [Inquiry] = []
    @State private var busy = false
    @State private var sent = false
    @FocusState private var typing: Bool
    private let kinds = [("idea", "의견"), ("bug", "불편·오류"), ("point", "포인트·상품권"), ("etc", "기타")]

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "의견·문의하기") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("무엇이든 편하게 알려 주세요").font(.pd(22, .heavy)).foregroundStyle(Brand.text).padding(.horizontal, 4)
                    Text("답변은 이 화면에서 볼 수 있어요.").font(.pd(14)).foregroundStyle(Brand.muted).padding(.horizontal, 4).padding(.top, 6).padding(.bottom, 16)
                    form
                    if !items.isEmpty { Text("내 문의").font(.pd(18, .heavy)).foregroundStyle(Brand.text).padding(.horizontal, 4).padding(.top, 26).padding(.bottom, 10) }
                    VStack(spacing: 10) { ForEach(items) { entry($0) } }
                }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 32)
            }.scrollDismissesKeyboard(.interactively)
        }
        .background(Brand.page.ignoresSafeArea())
        .task { await load() }
        .overlay {
            if sent {
                BrandDialog(title: "잘 받았어요!", confirm: "확인했어요", onCancel: { sent = false }, onConfirm: { sent = false }) {
                    VStack(spacing: 12) {
                        Image("ic3d_chat").resizable().scaledToFit().frame(width: 72, height: 72)
                        Text("확인하고 답변 드릴게요.\n답변은 이 화면에서 볼 수 있어요.").font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                    }
                }
            }
        }
    }

    private var form: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(kinds, id: \.0) { k in
                    let on = kind == k.0
                    Button { kind = k.0 } label: {
                        Text(k.1).font(.pd(13, .bold)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(on ? .white : Color(hex: 0x5B6574))
                            .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 40).background(Capsule().fill(on ? Brand.dark : Brand.page))
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            TextEditor(text: $text).font(.pd(15)).scrollContentBackground(.hidden).focused($typing).frame(height: 170).padding(10).box(Brand.page, 14)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("내용을 적어 주세요. 오류라면 어떤 화면에서 무엇을 눌렀는지 알려 주시면 빨리 고칠 수 있어요.").font(.pd(15)).foregroundStyle(Brand.muted)
                            .padding(.horizontal, 15).padding(.vertical, 18).allowsHitTesting(false)
                    }
                }
                .onChange(of: text) { v in if v.count > 1000 { text = String(v.prefix(1000)) } }
                .accessibilityLabel("문의 내용")
            YellowButton(title: busy ? "보내는 중…" : "보내기", enabled: !busy) { submit() }
            Text("앱 버전과 휴대폰 기종이 함께 전달돼요.").font(.pd(12)).foregroundStyle(Brand.muted)
        }.padding(16).box()
    }

    private func entry(_ q: Inquiry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(q.kind) · \(q.date.formatted(.dateTime.month().day().locale(Locale(identifier: "ko_KR"))))").font(.pd(13)).foregroundStyle(Brand.muted); Spacer()
                Text(q.reply == nil ? "답변 준비 중" : "답변 완료").font(.pd(12, .bold)).foregroundStyle(q.reply == nil ? Brand.muted : Brand.dark)
                    .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(q.reply == nil ? Brand.page : Brand.yellow))
            }
            Text(q.text).font(.pd(15)).foregroundStyle(Brand.text).lineSpacing(3)
            if let r = q.reply { Text(r).font(.pd(15)).foregroundStyle(Brand.text).lineSpacing(3).textSelection(.enabled).padding(14).frame(maxWidth: .infinity, alignment: .leading).box(Brand.page, 14) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).box()
    }

    private func load() async { if let i = try? await RewardsAPI().inquiries() { items = i } }

    private func submit() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 5 else { RewardsStore.shared.toast = "5자 이상 적어 주세요."; return }
        busy = true; typing = false
        Task {
            defer { busy = false }
            var u = utsname(); uname(&u)
            let model = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            do {
                try await RewardsAPI().sendInquiry(kind: kind, text: t, version: v, device: "\(model) / iOS \(UIDevice.current.systemVersion)")
                text = ""; sent = true; await load()
            } catch { RewardsStore.shared.toast = error.localizedDescription }   // 쓴 글은 그대로 남겨요
        }
    }
}
