import SwiftUI

/// 홈 8개 바로가기 (안드로이드 차있지: 예전 혜택 탭의 아이콘 그리드가 홈으로 들어옴)
/// 지금 받을 수 있는 포인트는 아이콘 위 빨간 "+NP"로 보여줘요.
struct BenefitShortcuts: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @ObservedObject private var steps = StepCounter.shared

    var body: some View { shortcuts }

    private func connectCar() {
        guard session.requireLogin() else { return }
        if let t = store.account.pendingTrips.first { withAnimation { store.tripPopup = t }; return }
        router.tab = .car
    }

    // MARK: 8개 바로가기
    private var shortcuts: some View {
        let items: [(String, String, String?, Color, () -> Void)] = [
            ("calendar", "출석체크", "매일", Brand.red, { open(.attendance) }),
            ("shoe", "만보기", nil, .clear, { open(.steps) }),
            ("car", "주행적립", "NEW!", Brand.blue, { connectCar() }),
            ("ferris", "행운룰렛", nil, .clear, { open(.roulette) }),
            ("tv", "광고적립", nil, .clear, { if session.requireLogin() { Task { await store.watchAd() } } }),
            ("bolt", "하루3번", nil, .clear, { open(.steps) }),
            ("gift", "교환소", nil, .clear, { open(.exchange) }),
            ("voucher", "내 상품함", nil, .clear, { open(.orders) }),
        ]
        let points = tilePoints
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 4), spacing: 18) {
            ForEach(items.indices, id: \.self) { i in
                let it = items[i]
                let p = points[it.1] ?? 0
                Button(action: it.4) {
                    VStack(spacing: 8) {
                        Emo(it.0, 46).frame(width: 60, height: 56)
                            .overlay(alignment: .topTrailing) {
                                if p > 0 {
                                    Text("+\(p.formatted())P").font(.pd(11, .heavy)).foregroundStyle(.white)
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Capsule().fill(Brand.red))
                                        .overlay(Capsule().stroke(.white, lineWidth: 2))
                                        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                        .fixedSize().offset(x: 12, y: -8)
                                }
                            }
                            .overlay(alignment: .top) {
                                if let b = it.2, p == 0 {
                                    Text(b).font(.pd(11, .bold)).foregroundStyle(.white)
                                        .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(it.3)).offset(y: -6)
                                }
                            }
                        Text(it.1).font(.pd(14, .bold)).foregroundStyle(Brand.text)
                    }.frame(maxWidth: .infinity)
                }.buttonStyle(.plain)
            }
        }
        .padding(.vertical, 22).padding(.horizontal, 6)
        .box()
    }

    private func open(_ s: BenefitScreen) { if session.requireLogin() { router.screen = s } }

    /// 타일별 지금 받을 수 있는 포인트 ("+5P" 빨간 말풍선)
    private var tilePoints: [String: Int64] {
        guard session.isLoggedIn else { return [:] }
        let tileOf = ["만보기": "만보기", "주행": "주행적립", "출석": "출석체크", "하루3번": "하루3번"]
        return store.unclaimedParts(todaySteps: steps.todaySteps).reduce(into: [:]) { r, p in r[tileOf[p.0] ?? p.0, default: 0] += p.1 }
    }

}

/// 안드로이드 인기 상품권 카드 (폭 168, 위 118 파스텔 + 이미지/이모지)
struct VoucherCard: View {
    let item: CatalogItem
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Color(hex: Self.pastel(item.category))
                Emo(Self.emo(item.category), 64)
                if let url = item.imageUrl {
                    AsyncImage(url: url) { img in img.resizable().scaledToFit().padding(10).background(Color.white) } placeholder: { Color.clear }
                }
            }.frame(height: 118).clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(item.brand).font(.pd(12)).foregroundStyle(Brand.muted).lineLimit(1)
                Text(item.title.replacingOccurrences(of: "모바일상품권", with: "모바일상품권 ").replacingOccurrences(of: "  ", with: " "))
                    .font(.pd(14, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                Text("\(item.points.formatted())P").font(.pd(15, .bold)).foregroundStyle(Brand.text).padding(.top, 2)
            }.padding(14)
        }
        .frame(width: 168)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    static func pastel(_ c: String) -> UInt32 {
        switch c {
        case "store": return 0xE8F7EE
        case "cafe": return 0xEAF1FF
        case "bakery": return 0xFFF1E3
        case "chicken", "burger", "pizza": return 0xFFE9EA
        default: return 0xF1ECFF
        }
    }
    static func emo(_ c: String) -> String {
        switch c {
        case "store": return "store"; case "cafe": return "coffee"; case "bakery": return "bread"
        case "chicken": return "chicken"; case "burger": return "burger"; case "pizza": return "pizza"
        default: return "voucher"
        }
    }
}

struct HistoryView: View {
    let entries: [RewardEntry]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "포인트 내역") { dismiss() }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(entries) { e in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(e.title).font(.pd(15, .bold)).foregroundStyle(Brand.text)
                                Text(HomeView.date(e.time)).font(.pd(12)).foregroundStyle(Brand.muted)
                            }
                            Spacer()
                            Text((e.amount > 0 ? "+" : "") + e.amount.pointText).font(.pd(16, .bold))
                                .foregroundStyle(e.amount > 0 ? Brand.blue : Color(hex: 0xD94C4C))
                        }.padding(.vertical, 14)
                        Rectangle().fill(Color(hex: 0xEEF0F3)).frame(height: 1)
                    }
                    if entries.isEmpty { Text("아직 내역이 없어요").font(.pd(14)).foregroundStyle(Brand.muted).padding(.top, 60) }
                }.padding(.horizontal, 20)
            }
        }.background(Color.white.ignoresSafeArea())
    }
}

struct ToastView: View {
    @Binding var text: String?
    var body: some View {
        if let t = text {
            Text(t).font(.pd(14, .bold)).foregroundStyle(.white).multilineTextAlignment(.center)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Capsule().fill(Brand.dark.opacity(0.92))).padding(.bottom, 24).padding(.horizontal, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: t) { try? await Task.sleep(nanoseconds: 2_500_000_000); withAnimation { text = nil } }
        }
    }
}

struct Wedge: Shape {
    var start: Angle, end: Angle
    func path(in r: CGRect) -> Path {
        var p = Path(); let c = CGPoint(x: r.midX, y: r.midY)
        p.move(to: c); p.addArc(center: c, radius: r.width / 2, startAngle: start, endAngle: end, clockwise: false); p.closeSubpath()
        return p
    }
}
