import SwiftUI

/// 홈 > 「내 주변 찾기」(지도 탭 바로가기)와 「내 차 관리」(차계부 일정 알림) — 안드로이드 HomeCarCard 그대로
struct HomeCarCard: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var book = CarBook.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("내 주변 찾기").font(.pd(17, .bold)).foregroundStyle(Brand.text).padding(.leading, 4).padding(.bottom, 10)
            HStack(spacing: 8) {
                place("⛽", "주유소\n최저가", "gas")
                place("🔌", "전기차\n충전소", "charge")
                place("🅿️", "주차장", "parking")
                place("🔧", "정비소", "repair")
            }
            HStack {
                Text("내 차 관리").font(.pd(17, .bold)).foregroundStyle(Brand.text)
                Spacer()
                Button { router.tab = .book } label: { Text("차계부 ›").font(.pd(13, .bold)).foregroundStyle(Brand.muted) }.buttonStyle(.plain)
            }.padding(.horizontal, 4).padding(.top, 24).padding(.bottom, 10)
            dues
        }
    }

    private func place(_ emoji: String, _ label: String, _ type: String) -> some View {
        Button { router.openMap(type) } label: {
            VStack(spacing: 6) {
                Text(emoji).font(.system(size: 24))
                Text(label).font(.pd(12.5, .bold)).foregroundStyle(Brand.text).multilineTextAlignment(.center).lineSpacing(2)
            }
            .frame(maxWidth: .infinity, minHeight: 84).padding(.vertical, 4)
            .box(.white, 18)
        }.buttonStyle(.plain).accessibilityLabel(label.replacingOccurrences(of: "\n", with: " "))
    }

    @ViewBuilder private var dues: some View {
        let list = book.dues
        VStack(spacing: 0) {
            if list.isEmpty {
                HStack(spacing: 0) {
                    Text("🚗").font(.system(size: 26)).frame(width: 40, alignment: .leading)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("보험 만기일·검사일을 등록해 보세요").font(.pd(15, .bold)).foregroundStyle(Brand.text)
                        Text("때가 되면 미리 알려드려요").font(.pd(12.5)).foregroundStyle(Brand.muted)
                    }
                    Spacer(minLength: 6)
                    bluePill("등록") { router.tab = .book }
                }
                .padding(.leading, 16).padding(.trailing, 14).padding(.vertical, 16)
                .contentShape(Rectangle()).onTapGesture { router.tab = .book }
            } else {
                ForEach(Array(list.prefix(3).enumerated()), id: \.element.id) { i, due in
                    if i > 0 { Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1).padding(.horizontal, 14) }
                    HStack(spacing: 0) {
                        Text(due.emoji).font(.system(size: 22)).frame(width: 36, alignment: .leading)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(due.title).font(.pd(14.5, .bold)).foregroundStyle(Brand.text)
                            Text(due.detail).font(.pd(12.5)).foregroundStyle((due.days ?? 99) <= 30 ? Color(hex: 0xD9480F) : Brand.muted).lineLimit(2)
                        }
                        Spacer(minLength: 6)
                        if let action = due.action {
                            PillButton(title: action, active: true) { act(due.key) }
                        } else if let d = due.days {
                            DdayChip(days: d, plain: true)
                        }
                    }
                    .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 13)
                    .contentShape(Rectangle()).onTapGesture { router.tab = .book }
                }
            }
        }
        .padding(4).box(.white, 20)
    }

    private func bluePill(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.pd(13, .bold)).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(Brand.blue)).fixedSize()
        }.buttonStyle(.plain)
    }

    private func act(_ key: String) {
        switch key {
        case "insurance": router.showInsurance = true
        case "inspection": router.openMap("inspect")
        default: router.openMap("repair")
        }
    }
}

/// D-N 칩
struct DdayChip: View {
    let days: Int
    var plain = false
    var body: some View {
        Text(days == 0 ? "D-DAY" : days > 0 ? "D-\(days)" : "D+\(-days)").font(.pd(13, .heavy)).foregroundStyle(Brand.text)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .box(!plain && days <= 30 ? Brand.softYellow : Color(hex: 0xF0F2F5), 10)
    }
}

/// 보험료 비교 제휴 전 안내 (안드로이드 compareInsurance)
struct InsuranceSoonDialog: View {
    let close: () -> Void
    var body: some View {
        BrandDialog(title: "보험료 비교는 준비 중이에요", confirm: "확인했어요", onCancel: close, onConfirm: close) {
            VStack(spacing: 14) {
                Emo("car", 84)
                Text("곧 차있지에서 여러 보험사 보험료를 한 번에 비교하고 포인트도 받을 수 있게 할게요.\n지금은 만기일이 다가오면 알림으로 먼저 알려드려요.")
                    .font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3)
            }
        }
    }
}
