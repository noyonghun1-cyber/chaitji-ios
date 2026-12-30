import SwiftUI

/// 포인트 교환소 (안드로이드 ExchangeScreen.kt 포팅). 가격·잔액·주문은 서버가 관리.
struct ExchangeView: View {
    /// 차있지: 하단 "상품권" 탭으로 쓸 때는 뒤로 버튼 대신 제목을 보여 줍니다.
    var asTab = false
    /// 탭이 보일 때마다 다시 불러오기 (탭 모드)
    var active = true
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var session: SessionStore
    @State private var catalog: Catalog?
    @State private var error: String?
    @State private var category = "all"
    @State private var brand: String?
    @State private var cheapFirst = false
    @State private var confirm: CatalogItem?
    @State private var showOrders = false
    @State private var toast: String?
    @State private var doneItem: CatalogItem?
    private let api = RewardsAPI()

    private let categories: [(String, String, String)] = [
        ("all", "전체", "square.grid.2x2.fill"), ("cafe", "카페", "cup.and.saucer.fill"), ("store", "편의점", "bag.fill"),
        ("voucher", "상품권", "giftcard.fill"), ("bakery", "베이커리", "birthday.cake.fill"), ("chicken", "치킨", "flame.fill"),
        ("burger", "햄버거", "takeoutbag.and.cup.and.straw.fill"), ("pizza", "피자", "circle.grid.cross.fill"),
    ]

    var body: some View {
        let all = catalog?.items ?? []
        let inCategory = category == "all" ? all : all.filter { $0.category == category }
        let brands = inCategory.map(\.brand).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let filtered = brand.map { b in inCategory.filter { $0.brand == b } } ?? inCategory
        let items = cheapFirst ? filtered.sorted { $0.points < $1.points } : filtered

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(categories, id: \.0) { c in
                            Button { category = c.0; brand = nil } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: c.2).font(.title3).frame(height: 30)
                                    Text(c.1).font(.footnote.weight(category == c.0 ? .bold : .regular))
                                }
                                .foregroundStyle(category == c.0 ? Brand.ink : Brand.gray)
                                .frame(width: 64).padding(.vertical, 8)
                                .background(category == c.0 ? Color(hex: 0xFFF6D1) : .clear).clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }.padding(.horizontal, 10).padding(.top, 14)
                }
                if category != "all" && brands.count >= 2 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach([nil] + brands.map { Optional($0) }, id: \.self) { b in
                                let colors = b.map(Self.brandColors) ?? (Color.white, Brand.ink)
                                Button { brand = b } label: {
                                    VStack(spacing: 6) {
                                        Text(b.map(Self.initials) ?? "ALL").font(.footnote.heavy()).foregroundStyle(colors.1)
                                            .frame(width: 48, height: 48).background(colors.0).clipShape(Circle())
                                            .overlay(Circle().stroke(brand == b ? Brand.ink : Color(hex: 0xE3E6EA), lineWidth: brand == b ? 3 : 1))
                                        Text(b ?? "전체").font(.caption).lineLimit(1).foregroundStyle(brand == b ? Brand.ink : Brand.gray)
                                    }.frame(width: 64)
                                }
                            }
                        }.padding(.horizontal, 14).padding(.vertical, 6)
                    }
                }
                Divider().padding(.top, 6)
                HStack { Spacer(); Button(cheapFirst ? "포인트 낮은순 ⌄" : "추천순 ⌄") { cheapFirst.toggle() }.font(.footnote.bold()).foregroundStyle(Brand.gray) }
                    .padding(.horizontal, 20).padding(.top, 12)

                if !session.isLoggedIn {
                    VStack(spacing: 12) {
                        Text("로그인하면 교환할 수 있는 상품권을 볼 수 있어요").foregroundStyle(Brand.gray).multilineTextAlignment(.center)
                        PillButton(title: "로그인", active: true) { session.showLogin = true }
                    }.frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if catalog == nil {
                    Text(error ?? "상품을 불러오는 중…").foregroundStyle(Brand.gray).frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if items.isEmpty {
                    Text("곧 오픈해요\n교환할 수 있는 상품을 준비하고 있어요").multilineTextAlignment(.center)
                        .foregroundStyle(Brand.gray).frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 18) {
                        ForEach(items) { item in Button { tap(item) } label: { card(item) }.buttonStyle(.plain) }
                    }.padding(.horizontal, 20).padding(.top, 8)
                }
                Text("교환한 상품은 영업일 기준 1~2일 안에 내 상품함으로 보내드려요.\n포인트는 교환 즉시 차감되며, 발송 전에는 고객센터로 취소를 요청할 수 있어요.\n상품 교환은 차있지가 제공하며 Apple과 관련이 없습니다.")
                    .font(.caption).foregroundStyle(Brand.gray).padding(20)
            }
        }
        .background(Color.white)
        .task(id: active) { if active && session.isLoggedIn { await load() } }
        .overlay {
            if let item = confirm {
                let bal = catalog?.balance ?? 0
                BrandDialog(title: "\(item.brand) \(item.title)", cancel: "취소", confirm: "교환하기",
                            onCancel: { confirm = nil }, onConfirm: { confirm = nil; Task { await redeem(item) } }) {
                    VStack(spacing: 14) {
                        ZStack { RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF4F5F7)); VoucherArt(item: item).padding(.horizontal, 40).padding(.vertical, 18) }
                            .frame(height: 170)
                        VStack(spacing: 10) {
                            DialogRow(label: "보유 포인트", value: "\(bal.formatted())P")
                            DialogRow(label: "사용 포인트", value: "-\(item.points.formatted())P")
                            Divider()
                            DialogRow(label: "교환 후 남는 포인트", value: "\((bal - item.points).formatted())P", strong: true)
                        }.padding(16).background(Color(hex: 0xF4F5F7)).clipShape(RoundedRectangle(cornerRadius: 14))
                        Text("상품은 영업일 1~2일 안에 내 상품함으로 보내드려요.").font(.caption).foregroundStyle(Brand.gray)
                    }
                }
            }
        }
        .overlay {
            if let item = doneItem {
                BrandDialog(title: "교환 요청 완료", cancel: "확인", confirm: "내 상품함 보기",
                            onCancel: { doneItem = nil }, onConfirm: { doneItem = nil; Task { await load(); showOrders = true } }) {
                    VStack(spacing: 10) {
                        Image(systemName: "gift.fill").font(.system(size: 54)).foregroundStyle(Brand.yellow)
                            .frame(width: 96, height: 96).background(Color(hex: 0xFFF6D1)).clipShape(Circle())
                        Text("\(item.brand) \(item.title) 교환을 접수했어요.\n준비되면 내 상품함에서 확인할 수 있어요.")
                            .font(.subheadline).foregroundStyle(Brand.gray).multilineTextAlignment(.center)
                        DialogRow(label: "남은 포인트", value: "\((catalog?.balance ?? 0).formatted())P", strong: true)
                            .padding(14).background(Color(hex: 0xF4F5F7)).clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
        }
        .animation(.easeOut(duration: 0.15), value: confirm)
        .animation(.easeOut(duration: 0.15), value: doneItem)
        .fullScreenCover(isPresented: $showOrders) { OrdersView(orders: catalog?.orders ?? [], items: catalog?.items ?? []).swipeBack { showOrders = false } }
        .overlay(alignment: .bottom) { ToastView(text: $toast) }
    }

    private var header: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: "gift.fill").font(.system(size: 110)).foregroundStyle(Brand.yellow).rotationEffect(.degrees(-8))
                .padding(.trailing, 20).offset(y: 10)
            VStack(alignment: .leading, spacing: 10) {
                if asTab {
                    Text("상품권").font(.pd(24, .heavy)).foregroundStyle(Brand.ink)
                } else {
                    Button { dismiss() } label: { Image(systemName: "chevron.left").font(.title2.bold()).foregroundStyle(Brand.ink) }
                }
                HStack(spacing: 8) {
                    Text("P").font(.footnote.heavy()).foregroundStyle(Color(hex: 0x7A5A00)).frame(width: 26, height: 26)
                        .background(Brand.yellow).clipShape(Circle()).overlay(Circle().stroke(Color(hex: 0xE8A800), lineWidth: 2))
                    Text(catalog.map { $0.balance.formatted() } ?? "—").font(.system(size: 30, weight: .heavy)).foregroundStyle(Brand.ink)
                }
                Button("내 상품함") { showOrders = true }.font(.footnote.bold()).foregroundStyle(Brand.ink)
                    .padding(.horizontal, 12).padding(.vertical, 7).background(.white).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 22).frame(maxWidth: .infinity, alignment: .leading)
        }
        .clipped()
        .background(LinearGradient(colors: [Color(hex: 0xFFF4C2), Color(hex: 0xFFFBEA)], startPoint: .top, endPoint: .bottom))
    }

    private func card(_ item: CatalogItem) -> some View {
        let left = item.points - (catalog?.balance ?? 0)
        return VStack(alignment: .leading, spacing: 3) {
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xF4F5F7))
                VoucherArt(item: item).frame(height: item.imageUrl == nil ? 92 : 136).padding(.horizontal, item.imageUrl == nil ? 14 : 0)
                if item.soldOut {
                    Text("품절").font(.footnote.bold()).foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(hex: 0x141A24, alpha: 0.5)).clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }.frame(height: 136)
            Text(item.brand).font(.caption).foregroundStyle(Brand.gray).padding(.top, 7)
            Text(item.title).font(.subheadline.bold()).foregroundStyle(Brand.ink).lineLimit(2)
            Text("\(item.points.formatted()) P").font(.subheadline.heavy()).foregroundStyle(Brand.ink)
            Text(left > 0 ? "\(left.formatted())P 더 모으면 교환" : "지금 교환 가능").font(.caption)
                .foregroundStyle(left > 0 ? Brand.gray : Color(hex: 0x12A86B))
        }
    }

    private func tap(_ item: CatalogItem) {
        guard let c = catalog else { return }
        if !c.enabled { toast = "상품 교환은 곧 오픈해요. 포인트를 미리 모아 두세요!" }
        else if item.soldOut { toast = "품절된 상품이에요." }
        else if c.balance < item.points { toast = "\((item.points - c.balance).formatted())P가 더 필요해요." }
        else { confirm = item }
    }

    private func load() async {
        do { catalog = try await api.catalog() } catch { self.error = error.localizedDescription }
    }

    private func redeem(_ item: CatalogItem) async {
        toast = "교환을 요청하는 중이에요…"
        do {
            let d = try await api.redeem(itemId: item.id)
            if let b = (d["balance"] as? NSNumber)?.int64Value {
                catalog?.balance = b
                RewardsStore.shared.account.balance = b
            }
            doneItem = item
        } catch { toast = error.localizedDescription }
    }

    static func brandColors(_ b: String) -> (Color, Color) {
        func c(_ h: UInt32) -> Color { Color(hex: h) }
        if b.hasPrefix("CU") { return (c(0x6B2C91), .white) }
        if b.hasPrefix("GS25") { return (c(0x0A7FC2), .white) }
        let table: [(String, UInt32, UInt32)] = [
            ("세븐", 0x00845A, 0xFFFFFF), ("빽다방", 0xFFB81C, 0x3A2A12), ("컴포즈", 0xFFD400, 0x1E1E1E), ("메가", 0xFFC20E, 0x4A2C12),
            ("이디야", 0x1E2A5E, 0xFFFFFF), ("투썸", 0x2B2B2B, 0xFFFFFF), ("스타벅스", 0x00704A, 0xFFFFFF), ("파리바게뜨", 0x1F3F86, 0xFFFFFF),
            ("던킨", 0xF26B2A, 0xFFFFFF), ("뚜레쥬르", 0x2E5E3E, 0xFFFFFF), ("교촌", 0xE3A72F, 0x2A1E00), ("맥도날드", 0xDA291C, 0xFFC72C),
            ("롯데리아", 0xE2231A, 0xFFFFFF), ("도미노", 0x0B6394, 0xFFFFFF), ("다이소", 0xE60039, 0xFFFFFF), ("구글", 0x1E8E3E, 0xFFFFFF),
            ("컬쳐", 0xE4352C, 0xFFFFFF), ("신세계", 0x3B3B3B, 0xE9D7A6),
        ]
        if b.localizedCaseInsensitiveContains("BHC") { return (c(0xFFC700), c(0x2A1E00)) }
        if let m = table.first(where: { b.contains($0.0) }) { return (c(m.1), c(m.2)) }
        return (c(0x7C5CFA), .white)
    }

    static func initials(_ b: String) -> String {
        if b.hasPrefix("CU") { return "CU" }; if b.hasPrefix("GS25") { return "GS25" }
        if b.localizedCaseInsensitiveContains("BHC") { return "bhc" }
        if b.contains("세븐") { return "7" }; if b.contains("구글") { return "G" }
        return String(b.replacingOccurrences(of: "MGC커피", with: "").prefix(2))
    }
}

/// 공식 이미지(imageUrl)가 있으면 그걸, 없으면 브랜드 색 카드를 직접 그림 (로고 없이 이름만)
struct VoucherArt: View {
    let item: CatalogItem
    var body: some View {
        // 공식 상품 이미지가 있으면 그 이미지만 크게 (홈 인기 상품권과 같은 모습), 없거나 못 받아오면 브랜드 색 카드
        if let url = item.imageUrl {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    ZStack { Color.white; img.resizable().scaledToFit().padding(4) }
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                case .failure: brandCard
                default: ZStack { Color.white; ProgressView() }.clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        } else {
            brandCard
        }
    }

    private var brandCard: some View {
        let colors = ExchangeView.brandColors(item.brand)
        let isAmount = item.title.contains("상품권") || item.title.contains("금액권") || (item.faceValue > 0 && !item.title.contains("아메리카노"))
        return ZStack {
            RoundedRectangle(cornerRadius: 10).fill(colors.0)
            VStack(alignment: .leading) {
                Text(item.brand).font(.footnote.heavy()).lineLimit(1)
                Spacer()
                HStack(alignment: .bottom) {
                    Text(isAmount ? "모바일 금액권" : "모바일 교환권").font(.system(size: 9, weight: .bold)).opacity(0.8)
                    Spacer()
                    Text(item.faceValue > 0 ? "\(item.faceValue.formatted())원" : item.title).font(.subheadline.heavy()).lineLimit(1).minimumScaleFactor(0.6)
                }
            }.foregroundStyle(colors.1).padding(10)
        }.shadow(color: .black.opacity(0.1), radius: 2, y: 1)
    }
}

/// 내 상품함: 전체 화면, 쿠폰 카드(이미지·상태 배지·날짜·포인트·쿠폰번호 복사)
struct OrdersView: View {
    @Environment(\.dismiss) private var dismiss
    let orders: [RewardOrder]
    var items: [CatalogItem] = []
    @State private var toast: String?
    @State private var big: RewardOrder?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left").font(.title2.bold()).foregroundStyle(Brand.ink) }
                Text("내 상품함").font(.title2.bold()).foregroundStyle(Brand.ink).padding(.leading, 6)
                Spacer()
            }.padding(.horizontal, 18).padding(.vertical, 12)
            if orders.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "gift").font(.system(size: 46)).foregroundStyle(Brand.gray)
                    Text("아직 교환한 상품이 없어요.").foregroundStyle(Brand.gray)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) { ForEach(orders) { coupon($0) } }.padding(18)
                }
            }
        }
        .background(Brand.surface.ignoresSafeArea())
        .overlay(alignment: .bottom) { ToastView(text: $toast) }
        .fullScreenCover(item: $big) { o in CouponView(order: o, item: match(o)) }
    }

    private func match(_ o: RewardOrder) -> CatalogItem {
        items.first { $0.brand == o.brand && $0.title == o.title }
            ?? CatalogItem(id: o.id, category: "", brand: o.brand, title: o.title, points: o.points, faceValue: 0, soldOut: false, imageUrl: nil)
    }

    private func badge(_ status: String) -> (String, Color, Color) {
        switch status {
        case "sent": return ("사용 가능", Color(hex: 0xE3F6EC), Color(hex: 0x12A86B))
        case "canceled": return ("취소 · 환불", Color(hex: 0xFDE8E8), Color(hex: 0xD93636))
        default: return ("준비 중", Color(hex: 0xFFF6D1), Color(hex: 0x9A7300))
        }
    }

    private func coupon(_ o: RewardOrder) -> some View {
        let b = badge(o.status)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                ZStack { RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF4F5F7)); VoucherArt(item: match(o)).padding(8) }
                    .frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 5) {
                    Text(b.0).font(.caption.bold()).foregroundStyle(b.2).padding(.horizontal, 8).padding(.vertical, 4)
                        .background(b.1).clipShape(Capsule())
                    Text(o.brand).font(.caption).foregroundStyle(Brand.gray)
                    Text(o.title).font(.subheadline.bold()).foregroundStyle(Brand.ink).lineLimit(2)
                    Text("\(o.createdAt.formatted(.dateTime.year().month().day())) · \(o.points.formatted())P")
                        .font(.caption).foregroundStyle(Brand.gray)
                }
                Spacer(minLength: 0)
            }
            if let code = o.code, o.status != "canceled" {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("쿠폰번호").font(.caption2).foregroundStyle(Brand.gray)
                        Text(code).font(.system(.subheadline, design: .monospaced).bold()).foregroundStyle(Brand.ink).textSelection(.enabled)
                    }
                    Spacer()
                    Button { UIPasteboard.general.string = code; toast = "쿠폰번호를 복사했어요." } label: {
                        Text("복사").font(.subheadline.bold()).foregroundStyle(Brand.ink)
                            .padding(.horizontal, 16).padding(.vertical, 9).background(Brand.yellow).clipShape(Capsule())
                    }
                }
                .padding(12).background(Color(hex: 0xF4F5F7)).clipShape(RoundedRectangle(cornerRadius: 12))
                Button { big = o } label: {
                    Text("바코드 크게 보기").font(.subheadline.bold()).foregroundStyle(Brand.ink)
                        .frame(maxWidth: .infinity, minHeight: 46).background(Brand.yellow).clipShape(RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
            } else if o.status != "canceled" {
                Text("영업일 1~2일 안에 쿠폰번호를 보내드려요.").font(.caption).foregroundStyle(Brand.gray)
            }
        }
        .padding(16).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 20))
    }
}
