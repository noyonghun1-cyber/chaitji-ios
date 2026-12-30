import SwiftUI

/// 내 차 연결 (안드로이드 "내 차 블루투스 선택"에 해당)
/// 아이폰은 앱이 페어링 목록을 못 보니까, 차에 블루투스·CarPlay로 연결된 상태에서 지금 연결된 기기를 골라 등록해요.
struct CarConnectView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var drive = DriveTracker.shared
    @State private var ports: [CarAudioPort] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("내 차 연결").font(.pd(20, .heavy)).foregroundStyle(Brand.text)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(Brand.muted).frame(width: 40, height: 40)
                }.accessibilityLabel("닫기")
            }
            .padding(.horizontal, 20).padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    statusCard
                    if let name = drive.carName { registeredCard(name) }
                    pickCard
                    permissionCard
                    Text("버스·택시는 적립되지 않게, 등록한 차나 CarPlay에 연결된 주행만 기록해요. 1km 이상 달리면 주행이 끝난 뒤 알려드려요.")
                        .font(.pd(12)).foregroundStyle(Brand.muted).lineSpacing(3)
                }
                .padding(.horizontal, 20).padding(.vertical, 16)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in refresh() }
        .onChange(of: drive.carConnected) { _ in refresh() }
    }

    private func refresh() { ports = DriveTracker.connectedAudioPorts(); drive.checkCarRoute() }

    private var statusCard: some View {
        let (emoji, title, sub): (String, String, String) = {
            if drive.tracking { return ("🚗", "주행 기록 중", String(format: "지금까지 %.1fkm", drive.currentMeters / 1000)) }
            if !drive.hasAlways { return ("📍", "위치 '항상 허용'이 필요해요", "앱을 안 켜도 주행을 기록하려면 꼭 필요해요") }
            if drive.carConnected { return ("✅", "내 차에 연결됨", "출발하면 바로 기록을 시작해요") }
            return ("🔵", "주행 적립 켜짐", drive.carName == nil ? "아래에서 내 차를 등록해 주세요" : "차에 연결되면 기록을 시작해요")
        }()
        return HStack(spacing: 14) {
            Text(emoji).font(.system(size: 30)).frame(width: 56, height: 56).background(Circle().fill(Brand.softYellow))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.pd(17, .bold)).foregroundStyle(Brand.text)
                Text(sub).font(.pd(13)).foregroundStyle(Brand.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(16).box()
    }

    private func registeredCard(_ name: String) -> some View {
        HStack(spacing: 12) {
            Emo("car", 34).frame(width: 48, height: 48).box(Color(hex: 0xF3F5F8), 14)
            VStack(alignment: .leading, spacing: 3) {
                Text("등록한 내 차").font(.pd(12)).foregroundStyle(Brand.muted)
                Text(name).font(.pd(16, .bold)).foregroundStyle(Brand.text).lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(drive.carConnected ? "연결됨" : "연결 안 됨").font(.pd(12, .bold))
                .foregroundStyle(drive.carConnected ? Color(hex: 0x12A86B) : Brand.muted)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(drive.carConnected ? Color(hex: 0xE3F6EC) : Color(hex: 0xEEF0F3)))
            Button { drive.unregisterCar() } label: {
                Text("해제").font(.pd(13, .bold)).foregroundStyle(Brand.red).frame(height: 32).padding(.horizontal, 6)
            }.buttonStyle(.plain)
        }
        .padding(14).box()
    }

    private var pickCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(drive.carName == nil ? "차 블루투스 등록하기" : "다른 차로 바꾸기").font(.pd(16, .bold)).foregroundStyle(Brand.text)
            Text("차에 타서 블루투스(또는 CarPlay)를 연결한 상태에서, 아래에 보이는 내 차를 눌러 주세요.")
                .font(.pd(13)).foregroundStyle(Brand.muted).lineSpacing(3)
            if ports.isEmpty {
                VStack(spacing: 8) {
                    Text("지금 연결된 블루투스 기기가 없어요").font(.pd(14, .bold)).foregroundStyle(Brand.text)
                    Text("차에 연결한 뒤 다시 확인을 눌러 주세요").font(.pd(12)).foregroundStyle(Brand.muted)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 18).box(Color(hex: 0xF4F6FA), 14)
            }
            ForEach(ports) { p in
                Button { drive.registerCar(p); refresh() } label: {
                    HStack(spacing: 12) {
                        Image(systemName: p.isCarPlay ? "car.fill" : "dot.radiowaves.left.and.right")
                            .font(.system(size: 18, weight: .semibold)).foregroundStyle(Brand.blue)
                            .frame(width: 40, height: 40).background(Circle().fill(Color(hex: 0xEAF1FF)))
                        Text(p.name).font(.pd(15, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                        Spacer(minLength: 6)
                        Text(drive.carName == p.name ? "등록됨" : "내 차로 등록").font(.pd(13, .bold))
                            .foregroundStyle(drive.carName == p.name ? Color(hex: 0x12A86B) : Brand.dark)
                            .padding(.horizontal, 12).frame(height: 34)
                            .background(Capsule().fill(drive.carName == p.name ? Color(hex: 0xE3F6EC) : Brand.yellow))
                    }
                    .padding(10).box(Color(hex: 0xF4F6FA), 14)
                }.buttonStyle(.plain)
            }
            Button(action: refresh) {
                Text("다시 확인").font(.pd(14, .bold)).foregroundStyle(Brand.text)
                    .frame(maxWidth: .infinity).frame(height: 44).box(Color(hex: 0xEEF1F6), 12)
            }.buttonStyle(.plain)
        }
        .padding(16).box()
    }

    private var permissionCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("주행 적립").font(.pd(15, .bold)).foregroundStyle(Brand.text)
                Spacer()
                Toggle("", isOn: Binding(get: { drive.isEnabled }, set: { drive.isEnabled = $0 })).labelsHidden().tint(Brand.blue)
            }
            HStack {
                Text("위치 권한").font(.pd(15, .bold)).foregroundStyle(Brand.text)
                Spacer()
                LocationStatusChip(status: drive.authStatus)
                if !drive.hasAlways {
                    Button { dismiss(); router.showLocationGuide = true } label: {
                        Text("바꾸기").font(.pd(13, .bold)).foregroundStyle(Brand.blue)
                    }.buttonStyle(.plain).padding(.leading, 6)
                }
            }
        }
        .padding(16).box()
    }
}
