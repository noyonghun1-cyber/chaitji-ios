import SwiftUI

/// 안드로이드 MainActivity.showTripClaims 팝업: 등급·점수 + "📺 광고 보고 NP 더 받기" / "NP 받기" / "나중에"
struct TripClaimPopup: View {
    let trip: PendingTrip
    let count: Int
    @ObservedObject private var store = RewardsStore.shared

    private var km: String { String(format: "%.1f", trip.km).replacingOccurrences(of: ".0", with: "") }
    private var hoursLeft: Int { max(1, Int(ceil(trip.expiresAt.timeIntervalSinceNow / 3600))) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { close() }
            VStack(spacing: 0) {
                Emo("car", 96)
                    .frame(width: 120, height: 120).background(Circle().fill(Brand.softYellow))
                Text("🚗 \(km)km 주행 완료!").font(.pd(21, .heavy)).foregroundStyle(Brand.text).padding(.top, 16)
                if (1...4).contains(trip.grade) { gradeBox.padding(.top, 14) }
                Text("\(trip.points)P를 받을 수 있어요\n\(hoursLeft)시간 안에 받지 않으면 사라져요" + (count > 1 ? "\n(받을 주행 \(count)건)" : ""))
                    .font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3).padding(.top, 12)
                VStack(spacing: 8) {
                    if trip.adBonus > 0 {
                        button("📺 광고 보고 \(trip.adBonus)P 더 받기", bg: Brand.blue, fg: .white) {
                            close(); Task { await store.claimTrip(trip, adBonus: true) }
                        }
                    }
                    button("\(trip.points)P 받기", bg: Brand.yellow, fg: Brand.text) {
                        close(); Task { await store.claimTrip(trip) }
                    }
                    button("나중에", bg: Color(hex: 0xEEF1F6), fg: Brand.text) { close() }
                }.padding(.top, 20)
            }
            .padding(22)
            .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 26))
            .padding(.horizontal, 26)
        }
        .transition(.opacity)
    }

    private var gradeBox: some View {
        let colors: [UInt32] = [0x1E9E55, 0x2F6DF6, 0xE07A00, 0xE5384B]
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text("\(trip.grade)등급").font(.pd(13, .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(Color(hex: colors[trip.grade - 1])))
                Text("운전 점수 \(trip.score.map { "\($0)" } ?? "-")점").font(.pd(15, .bold)).foregroundStyle(Brand.text)
            }
            Text("급가속 \(trip.harshAccel ?? 0)회 · 급감속 \(trip.harshBrake ?? 0)회").font(.pd(13)).foregroundStyle(Brand.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12).box(Color(hex: 0xF4F6FA), 14)
    }

    private func button(_ title: String, bg: Color, fg: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.pd(16, .bold)).foregroundStyle(fg)
                .frame(maxWidth: .infinity).frame(height: 52).background(bg).clipShape(RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(.plain)
    }

    private func close() { withAnimation(.easeOut(duration: 0.15)) { store.tripPopup = nil } }
}
