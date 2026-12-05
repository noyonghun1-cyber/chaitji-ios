import SwiftUI

/// 혜택 탭 — 안드로이드 RewardsDashboard.buildBenefits 와 같은 구성
/// 다크 헤더(이번 주 주행 막대) → 주행 카드 → 내 포인트 → 8개 바로가기 → 안 받은 포인트 → 인기 상품권
struct BenefitsView: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @ObservedObject private var steps = StepCounter.shared
    @State private var catalog: Catalog?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 14) {
                    tripCard.padding(.top, -36)
                    pointsCard
                    shortcuts
                    AdBannerView()   // 안 받은 포인트는 바로가기 아이콘 위 "+NP"로 보여줘요
                    vouchers
                    Text("포인트는 차있지 앱 안에서만 사용할 수 있어요. 룰렛·이벤트는 차있지이 운영하며 Apple은 후원사가 아니고 관련이 없습니다.")
                        .font(.pd(11)).foregroundStyle(Brand.muted).padding(.top, 6)
                }
                .padding(.horizontal, 16).padding(.bottom, 28)
            }
        }
        .background { VStack(spacing: 0) { Brand.dark.frame(height: 300); Brand.page }.ignoresSafeArea() }
        .refreshable { await reload() }
        .task(id: session.user?.uid) { await reload() }
        .onChange(of: drive.justGrantedAlways) { granted in
            if granted { store.toast = "위치 '항상 허용' 완료! 이제 운전하면 자동으로 기록돼요."; drive.justGrantedAlways = false }
        }
    }

    private func reload() async {
        guard session.isLoggedIn else { return }
        steps.start()
        async let c = try? RewardsAPI().catalog()
        await store.load()
        catalog = await c
    }

    // MARK: 다크 헤더
    private var header: some View {
        let week = drive.weekMeters(todayServerMeters: store.account.driveMetersToday)
        let total = Double(week.reduce(0) { $0 + $1.meters }) / 1000
        let maxM = max(1, week.map(\.meters).max() ?? 1)
        let chip = drive.tracking ? "🔵 주행 기록 중" : drive.ready ? "🔵 주행 적립 켜짐" : "내 차 연결하기 ›"
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("혜택").font(.pd(24, .bold)).foregroundStyle(.white)
                Spacer()
                Button { router.tab = .shop } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 22, weight: .medium)).foregroundStyle(.white).frame(width: 44, height: 44)
                }.accessibilityLabel("상품권 찾기")
                Button { if session.requireLogin() { router.screen = .history } } label: {
                    Text("🔔").font(.system(size: 24)).frame(width: 44, height: 44)
                }.accessibilityLabel("포인트 내역")
            }
            HStack {
                Text("이번 주 주행").font(.pd(14)).foregroundStyle(Color(hex: 0x9AA3AF))
                Spacer()
                Button { connectCar() } label: { Text(chip).font(.pd(14, .bold)).foregroundStyle(Brand.yellow) }
            }.padding(.top, 18)
            (Text(String(format: "%.1f", total).replacingOccurrences(of: ".0", with: "")).font(.pd(38, .heavy)).foregroundColor(.white)
             + Text(" km").font(.pd(19, .heavy)).foregroundColor(Color(hex: 0x9AA3AF)))
                .padding(.top, 6)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(week, id: \.self) { d in
                    VStack(spacing: 6) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 10)
                            .fill(d.isToday && d.meters > 0 ? Brand.yellow : Color(hex: 0x3A4352))
                            .frame(height: d.meters > 0 ? max(10, CGFloat(d.meters) / CGFloat(maxM) * 64) : 6)
                        Text(d.label).font(.pd(12, d.isToday ? .bold : .regular))
                            .foregroundStyle(d.isToday ? .white : Color(hex: 0x9AA3AF))
                    }.frame(maxWidth: .infinity)
                }
            }.frame(height: 96).padding(.top, 14)
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 54)
        .background(Brand.dark)
    }

    private func connectCar() {
        guard session.requireLogin() else { return }
        if !drive.isEnabled { drive.isEnabled = true }
        if !drive.hasAlways { router.showLocationGuide = true }
        else { router.showCarConnect = true }
    }

    // MARK: 주행 카드 (노란 테두리)
    private var tripCard: some View {
        let trips = store.account.pendingTrips
        return VStack(alignment: .leading, spacing: 0) {
            if let trip = trips.first {
                Text("받을 수 있어요").font(.pd(12, .bold)).foregroundStyle(Color(hex: 0x8A6400))
                    .padding(.horizontal, 8).padding(.vertical, 4).box(Color(hex: 0xFFF1B8), 8)
                Text("🚗 \(String(format: "%.1f", trip.km).replacingOccurrences(of: ".0", with: ""))km 주행 완료!")
                    .font(.pd(20, .bold)).foregroundStyle(Brand.text).padding(.top, 10)
                Text(tripTime(trip) + (trips.count > 1 ? " · 외 \(trips.count - 1)건" : ""))
                    .font(.pd(13)).foregroundStyle(Brand.muted).padding(.top, 4)
                YellowButton(title: "\(trip.points)P 받기", enabled: !store.busy.contains("trip-\(trip.id)")) {
                    withAnimation { store.tripPopup = trip }
                }.padding(.top, 16)
            } else {
                Text(drive.ready ? "주행이 끝나면 여기서 받아요" : "달린 만큼 포인트를 받아요").font(.pd(18, .bold)).foregroundStyle(Brand.text)
                Text(drive.ready ? "1km 이상 달리면 주행이 끝난 뒤 알려드려요 · 22km당 \(store.account.drivePointsPer22km)P"
                     : "주행 적립을 켜면 운전할 때마다 22km마다 \(store.account.drivePointsPer22km)P가 쌓여요")
                    .font(.pd(13)).foregroundStyle(Brand.muted).padding(.top, 4)
                if drive.tracking {
                    Text(String(format: "지금 주행 기록 중 · %.1fkm", drive.currentMeters / 1000)).font(.pd(14, .bold)).foregroundStyle(Brand.blue).padding(.top, 10)
                }
                if !drive.ready {
                    LocationStatusChip(status: drive.authStatus).padding(.top, 10)
                    YellowButton(title: "내 차 연결하기", height: 50) { connectCar() }.padding(.top, 14)
                }
            }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .box(.white, 20, stroke: Brand.yellow, width: 2)
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }

    private func tripTime(_ t: PendingTrip) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: "Asia/Seoul")
        let start = t.endedAt.addingTimeInterval(-Double(t.durationSec))
        let left = max(0, Int(t.expiresAt.timeIntervalSinceNow / 3600))
        return "\(f.string(from: start)) ~ \(f.string(from: t.endedAt)) · \(left)시간 남음"
    }

    // MARK: 내 포인트 (다크)
    private var goal: CatalogItem? {
        let items = (catalog?.items ?? []).filter { !$0.soldOut }.sorted { $0.points < $1.points }
        return items.first { $0.points > store.account.balance } ?? items.last
    }

    private var pointsCard: some View {
        let bal = store.account.balance
        let target = goal?.points ?? 5_000
        let left = max(0, target - bal)
        let goalName = goal.map { "\($0.brand) \($0.title.replacingOccurrences(of: "모바일상품권 ", with: "").replacingOccurrences(of: "모바일 금액권 ", with: ""))" } ?? "편의점 3,000원권"
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("내 포인트").font(.pd(13)).foregroundStyle(Color(hex: 0x9AA3AF))
                    (Text(session.isLoggedIn ? bal.formatted() : "—").font(.pd(30, .heavy)).foregroundColor(.white)
                     + Text("P").font(.pd(30, .heavy)).foregroundColor(Brand.yellow))
                }
                Spacer()
                Button { router.tab = .shop } label: {
                    Text("교환하기").font(.pd(15, .bold)).foregroundStyle(Brand.dark).padding(.horizontal, 18).frame(height: 44).box(Brand.yellow, 12)
                }.buttonStyle(.plain)
            }
            HStack {
                Text("\(goalName)까지").font(.pd(13)).foregroundStyle(Color(hex: 0xC9CED6)).lineLimit(1)
                Spacer()
                Text(left == 0 ? "지금 교환 가능" : "\(left.formatted())P 남음").font(.pd(13)).foregroundStyle(Color(hex: 0x9AA3AF))
            }.padding(.top, 18)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: 0x2A3240))
                    Capsule().fill(Brand.yellow).frame(width: g.size.width * min(1, CGFloat(bal) / CGFloat(max(1, target))))
                }
            }.frame(height: 8).padding(.top, 10)
        }
        .padding(22).box(Brand.dark, 20)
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

    // MARK: 인기 상품권
    private var vouchers: some View {
        let items = Array((catalog?.items ?? []).filter { !$0.soldOut }.prefix(8))
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionTitle("인기 상품권")
                Spacer()
                Button { open(.exchange) } label: { Text("전체 ›").font(.pd(14)).foregroundStyle(Brand.muted) }.padding(.bottom, 10)
            }.padding(.top, 10)
            if items.isEmpty {
                Text(session.isLoggedIn ? "상품을 불러오는 중…" : "로그인하면 교환할 수 있는 상품권을 볼 수 있어요")
                    .font(.pd(14)).foregroundStyle(Brand.muted).frame(maxWidth: .infinity, minHeight: 80).box()
                    .onTapGesture { if !session.isLoggedIn { session.showLogin = true } }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(items) { item in
                            Button { open(.exchange) } label: { VoucherCard(item: item) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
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
