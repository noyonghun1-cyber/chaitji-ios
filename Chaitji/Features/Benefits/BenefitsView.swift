import SwiftUI

/// 홈 바로가기 (안드로이드 shortcutGrid 와 같은 순서). 교환소·내 상품함은 마이에 있어요.
/// 포인트 충전소는 아이폰을 지원하는 광고사가 정해지기 전이라 넣지 않고, 그 자리에 친구초대를 뒀어요.
struct BenefitShortcuts: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared

    var openCharge: () -> Void = {}

    var body: some View {
        let a = store.account, on = session.isLoggedIn && store.loaded
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                tile("scratch", "복권긁기", bubble: on && store.scratchTickets > 0 ? "\(store.scratchTickets)장" : nil) { open(.scratch) }
                tile("roulette", "행운룰렛", bubble: on && a.rouletteEnabled && !a.rouletteSpun ? "1회" : nil) { open(.roulette) }
                tile("tv", "광고적립", bubble: on && a.adsEnabled && a.adCount < a.adDailyLimit ? "\(a.adCount)/\(a.adDailyLimit)" : nil) { if session.requireLogin() { Task { await store.watchAd() } } }
                // 하루3번은 아래 "매일매일 받기"에 있어요
                tile("puppy", "댕댕육아") { open(.puppy) }
            }
            GridRow {
                tile("store", "쇼핑적립", badge: "NEW!") { router.screen = .shopping }
                tile("ticket", "쿠폰받기", badge: "NEW!") { router.screen = .coupons }
                Button(action: openCharge) {
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("포인트\n충전소").font(.pd(15, .heavy)).foregroundStyle(Brand.dark)
                            Text("미션하고 더 받기").font(.pd(11)).foregroundStyle(Color(hex: 0x6B7280)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: 0)
                        Image("ic3d_coins").resizable().scaledToFit().frame(width: 52, height: 52)
                    }.padding(.leading, 14).padding(.trailing, 10).frame(maxWidth: .infinity, minHeight: 92).box(.white, 16)
                }.buttonStyle(.plain).accessibilityLabel("포인트 충전소").gridCellColumns(2)
            }
        }
    }

    private func open(_ s: BenefitScreen) { if session.requireLogin() { router.screen = s } }
    private func tile(_ icon: String, _ title: String, badge: String? = nil, bubble: String? = nil, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image("ic3d_" + icon).resizable().scaledToFit().frame(width: 40, height: 40)
                    .frame(width: 64, height: 56, alignment: .bottom)
                    .overlay(alignment: .top) {
                        if bubble == nil, let badge {
                            Text(badge).font(.pd(9, .heavy)).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 1.5)
                                .background(Capsule().fill(Brand.blue)).fixedSize()
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if let bubble {
                            Text(bubble).font(.pd(10, .heavy)).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Capsule().fill(Brand.red)).overlay(Capsule().stroke(.white, lineWidth: 2)).fixedSize()
                        }
                    }
                Text(title).font(.pd(12, .bold)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.8)
            }.padding(.top, 6).padding(.bottom, 10).frame(maxWidth: .infinity, minHeight: 92).box(.white, 16)
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
}

/// 인기 상품권 카드 (폭 168, 위 168 정사각형에 상품 사진을 꽉 차게, 사진이 없으면 파스텔 + 이모지)
struct VoucherCard: View {
    let item: CatalogItem
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Color(hex: Self.pastel(item.category))
                Emo(Self.emo(item.category), 64)
                if let url = item.imageUrl {
                    AsyncImage(url: url) { img in ZStack { Color.white; img.resizable().scaledToFit() } } placeholder: { Color.clear }
                }
            }.frame(width: 168, height: 168).clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(item.brand).font(.pd(12)).foregroundStyle(Brand.muted).lineLimit(1)
                Text(item.title.replacingOccurrences(of: "모바일상품권", with: "모바일상품권 ").replacingOccurrences(of: "  ", with: " "))
                    .font(.pd(14, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                Text("\(item.points.ko)P").font(.pd(15, .bold)).foregroundStyle(Brand.text).padding(.top, 2)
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
