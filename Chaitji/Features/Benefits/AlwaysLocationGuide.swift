import SwiftUI
import CoreLocation

/// 위치 '항상 허용' 안내 (안드로이드 1.2.6 안내 화면과 같은 흐름)
/// 1) 왜 필요한지 설명 → 2) 애플 팝업(사용하는 동안 → 항상) → 이미 물어봤거나 거절했으면 설정 화면 안내(항상 강조)
struct AlwaysLocationGuide: View {
    @ObservedObject var drive = DriveTracker.shared
    var onClose: () -> Void

    private var needsSettings: Bool {
        switch drive.authStatus {
        case .denied, .restricted: return true
        case .authorizedWhenInUse: return drive.askedAlways
        default: return false
        }
    }

    var body: some View {
        BrandDialog(title: needsSettings ? "설정에서 '항상'을 선택해 주세요" : "위치를 '항상 허용'으로 바꿔 주세요",
                    cancel: "나중에", confirm: needsSettings ? "설정 열기" : "계속",
                    onCancel: onClose,
                    onConfirm: {
                        if needsSettings || !drive.requestAlwaysStep() {
                            if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                        }
                        onClose()
                    }) {
            VStack(spacing: 14) {
                Image(systemName: "car.fill").font(.system(size: 40)).foregroundStyle(Brand.ink)
                    .frame(width: 84, height: 84).background(Brand.yellow).clipShape(Circle())
                Text("운전할 때 앱을 열지 않아도 주행 거리를 기록하려면 위치 '항상 허용'이 필요해요. 운전 중에만 거리를 재고, 포인트 계산에만 써요.")
                    .font(.subheadline).foregroundStyle(Brand.gray).multilineTextAlignment(.center)
                if needsSettings { settingsMock } else { steps }
            }
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 10) {
            step(1, "첫 팝업에서 '앱을 사용하는 동안 허용'")
            step(2, "다음 팝업에서 '항상 허용으로 변경'")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).background(Color(hex: 0xF4F5F7)).clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func step(_ n: Int, _ t: String) -> some View {
        HStack(spacing: 10) {
            Text("\(n)").font(.caption.heavy()).frame(width: 22, height: 22).background(Brand.yellow).clipShape(Circle())
            Text(t).font(.subheadline).foregroundStyle(Brand.ink)
        }
    }

    /// 설정 > 차있지 > 위치 화면을 흉내 낸 그림, '항상'을 노란색으로 강조
    private var settingsMock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("설정 › 차있지 › 위치").font(.caption.bold()).foregroundStyle(Brand.gray).padding(.bottom, 8)
            ForEach(["안 함", "다음번에 묻기 또는 공유할 때", "앱을 사용하는 동안", "항상"], id: \.self) { o in
                let on = o == "항상"
                HStack {
                    Text(o).font(.subheadline.weight(on ? .bold : .regular)).foregroundStyle(Brand.ink)
                    Spacer()
                    if on { Image(systemName: "checkmark").font(.subheadline.bold()).foregroundStyle(Brand.blue) }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(on ? Brand.yellow.opacity(0.35) : Color.white)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(on ? Brand.yellow : .clear, lineWidth: 2))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(12).background(Color(hex: 0xF4F5F7)).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// 현재 위치 권한 상태 배지
struct LocationStatusChip: View {
    let status: CLAuthorizationStatus
    var body: some View {
        let (t, fg, bg): (String, Color, Color) = {
            switch status {
            case .authorizedAlways: return ("위치 항상 허용 ✓", Color(hex: 0x12A86B), Color(hex: 0xE3F6EC))
            case .authorizedWhenInUse: return ("위치 사용 중에만 허용", Color(hex: 0x9A7300), Color(hex: 0xFFF6D1))
            case .notDetermined: return ("위치 권한 필요", Brand.gray, Color(hex: 0xEEF0F3))
            default: return ("위치 허용 안 됨", Color(hex: 0xD93636), Color(hex: 0xFDE8E8))
            }
        }()
        Text(t).font(.caption.bold()).foregroundStyle(fg).padding(.horizontal, 10).padding(.vertical, 5).background(bg).clipShape(Capsule())
    }
}
