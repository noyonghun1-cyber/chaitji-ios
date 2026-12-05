import SwiftUI

/// 앱 디자인에 맞춘 공통 팝업 (안드로이드 RewardsUi 브랜드 다이얼로그와 같은 모양)
struct BrandDialog<Content: View>: View {
    var title: String
    var cancel: String? = nil
    var confirm: String
    var onCancel: () -> Void = {}
    var onConfirm: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { onCancel() }
            VStack(spacing: 16) {
                content()
                Text(title).font(.title3.bold()).foregroundStyle(Brand.ink).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    if let cancel {
                        Button(action: onCancel) {
                            Text(cancel).font(.headline).foregroundStyle(Brand.ink)
                                .frame(maxWidth: .infinity).frame(height: 52)
                                .background(Color(hex: 0xEEF0F3)).clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    Button(action: onConfirm) {
                        Text(confirm).font(.headline).foregroundStyle(Brand.ink)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(Brand.yellow).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .padding(22)
            .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 26))
            .padding(.horizontal, 26)
        }
        .transition(.opacity)
    }
}

/// 회색 박스 안의 "이름 ……… 값" 한 줄
struct DialogRow: View {
    var label: String; var value: String; var strong = false
    var body: some View {
        HStack {
            Text(label).foregroundStyle(Brand.gray)
            Spacer()
            Text(value).fontWeight(strong ? .heavy : .semibold).foregroundStyle(Brand.ink)
        }.font(.subheadline)
    }
}
