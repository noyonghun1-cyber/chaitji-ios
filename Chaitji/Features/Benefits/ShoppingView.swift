import SwiftUI

/// 쇼핑몰 로고 타일
struct MallLogo: View {
    let id: String
    var name = ""
    var size: CGFloat = 64
    var body: some View {
        let bg = Mall.find(id)?.bg
        ZStack {
            if let img = UIImage(named: Mall.logo(id)) { Image(uiImage: img).resizable().scaledToFit().padding(size >= 56 ? 6 : 4) }
            else { Text(name.prefix(4)).font(.pd(size >= 56 ? 13 : 11, .heavy)).foregroundStyle(Brand.text).minimumScaleFactor(0.6).lineLimit(1) }
        }
        .frame(width: size, height: size)
        .box(bg.map { Color(hex: $0) } ?? .white, size >= 56 ? 18 : 10, stroke: Color(hex: 0xE3E7EC))
        .clipShape(RoundedRectangle(cornerRadius: size >= 56 ? 18 : 10, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// 쇼핑적립 (안드로이드 ShoppingScreen 과 같은 구성): 제휴 쇼핑몰 목록 → 안내 → 쇼핑몰로 이동
struct ShoppingView: View {
    @EnvironmentObject var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var category = "전체"
    @State private var history = ShopHistory()
    @State private var detail: Mall?
    @State private var showHistory = false
    private let brown = Color(hex: 0x6B5B1E), blue = Color(hex: 0x2F6DF6)

    private var malls: [Mall] {
        let q = query.replacingOccurrences(of: " ", with: "").lowercased()
        if q.isEmpty { return Mall.all.filter { category == "전체" || $0.category == category } }
        return Mall.all.filter { $0.name.replacingOccurrences(of: " ", with: "").lowercased().contains(q) || $0.id.contains(q) }
    }

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "쇼핑 적립") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    search
                    if query.isEmpty { summary.padding(.top, 14); tabs.padding(.top, 16) }
                    if malls.isEmpty {
                        Text("\"\(query)\" 쇼핑몰이 아직 없어요").font(.pd(14)).foregroundStyle(Brand.muted).frame(maxWidth: .infinity).padding(.vertical, 40)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3), spacing: 30) {
                        ForEach(malls) { tile($0) }
                    }.padding(.top, 30)
                }.padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 32)
            }.scrollDismissesKeyboard(.immediately)
        }
        .background(Brand.page.ignoresSafeArea())
        .task(id: session.user?.uid) { await load() }
        .fullScreenCover(item: $detail) { MallDetailView(mall: $0).environmentObject(session) }
        .fullScreenCover(isPresented: $showHistory) { ShopHistoryView(history: history) }
    }

    private func load() async { if session.isLoggedIn, let h = try? await RewardsAPI().shopping() { history = h } }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 17)).foregroundStyle(Brand.muted)
            TextField("쇼핑몰 이름으로 찾기", text: $query).font(.pd(15)).autocorrectionDisabled().submitLabel(.search)
            if !query.isEmpty { Button { query = "" } label: { Text("✕").foregroundStyle(Brand.muted).frame(width: 36, height: 36) }.accessibilityLabel("검색어 지우기") }
        }.padding(.leading, 14).padding(.trailing, 8).frame(height: 48).box(.white, 16, stroke: Brand.line)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("쇼핑하고 포인트 받기").font(.pd(19, .heavy)).foregroundStyle(Brand.text)
                    Text("차있지를 거쳐 사면 결제 금액의 일부를 돌려드려요").font(.pd(13)).foregroundStyle(brown)
                }
                Spacer(); Emo("gift", 52)
            }
            Button { if session.isLoggedIn { Task { await load(); showHistory = true } } else { RewardsStore.shared.toast = "로그인하면 쇼핑 적립 내역을 볼 수 있어요." } } label: {
                VStack(spacing: 12) {
                    ShopTotals(history: history)
                    Rectangle().fill(Brand.line).frame(height: 1)
                    HStack { Text("적립 내역 보기").font(.pd(14, .bold)).foregroundStyle(Color(hex: 0x374151)); Spacer(); Text("›").font(.pd(18)).foregroundStyle(Brand.muted) }
                }.padding(.horizontal, 16).padding(.vertical, 14).box(.white, 16)
            }.buttonStyle(.plain)
            step(1, "적립 예정", "구매하면 1~2일 안에 표시")
            step(2, "적립 확정", "구매 확정 후 바로 사용")
        }.padding(20).box(Brand.softYellow, 22)
    }

    private func step(_ n: Int, _ t: String, _ d: String) -> some View {
        HStack(spacing: 6) {
            Text("\(n)").font(.pd(12, .heavy)).foregroundStyle(.white).frame(width: 22, height: 22).background(Circle().fill(Brand.dark)).padding(.trailing, 4)
            Text(t).font(.pd(14, .bold)).foregroundStyle(Brand.text)
            Text(d).font(.pd(13)).foregroundStyle(brown)
        }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) { ForEach(Mall.categories, id: \.self) { c in ChipTab(title: c, on: c == category) { category = c } } }.padding(.horizontal, 16)
        }.padding(.horizontal, -16)
    }

    private func tile(_ m: Mall) -> some View {
        Button {
            if m.ready { detail = m } else { RewardsStore.shared.toast = "\(m.name)은(는) 제휴 승인을 기다리고 있어요." }
        } label: {
            VStack(spacing: 6) {
                MallLogo(id: m.id, name: m.name).shadow(color: .black.opacity(0.08), radius: 3, y: 1).opacity(m.ready ? 1 : 0.55)
                Text(m.name).font(.pd(15, .bold)).foregroundStyle(Color(hex: 0x2B3038)).lineLimit(1)
                if m.ready {
                    HStack(spacing: 5) {
                        Text("P").font(.pd(9, .heavy)).foregroundStyle(Color(hex: 0xA86A00)).frame(width: 17, height: 17).background(Circle().fill(Color(hex: 0xFCD565)))
                        Text(m.rate).font(.pd(15, .bold)).foregroundStyle(blue).lineLimit(1).minimumScaleFactor(0.8)
                    }
                } else { Text("준비 중").font(.pd(15)).foregroundStyle(Color(hex: 0x7B8494)) }
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel(m.ready ? "\(m.name) \(m.rate) 적립" : "\(m.name) 적립 준비 중")
    }
}

/// 분류 탭 한 칸
struct ChipTab: View {
    let title: String, on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.pd(14, on ? .bold : .regular)).foregroundStyle(on ? .white : Color(hex: 0x5B6574))
                .padding(.horizontal, 13).frame(minWidth: 46, minHeight: 34).box(on ? Brand.dark : Color(hex: 0xE3E5E8), 10)
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct ShopTotals: View {
    let history: ShopHistory
    var body: some View {
        HStack {
            cell("적립 예정", history.pending, Brand.text); Rectangle().fill(Brand.line).frame(width: 1, height: 38).padding(.trailing, 8)
            cell("적립 확정", history.confirmed, Color(hex: 0x2F6DF6))
        }
    }
    private func cell(_ t: String, _ v: Int64, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t).font(.pd(13)).foregroundStyle(Brand.muted); Text(v.pointText).font(.pd(20, .heavy)).foregroundStyle(c)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ShopHistoryView: View {
    let history: ShopHistory
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "쇼핑 적립 내역") { dismiss() }
            ScrollView {
                VStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 14) {
                        ShopTotals(history: history)
                        Text("확정된 포인트는 내 포인트에 더해져 상품권 교환에 쓸 수 있어요. 현금 출금은 되지 않아요.").font(.pd(12)).foregroundStyle(Brand.muted)
                    }.padding(18).box()
                    if history.rows.isEmpty {
                        Text("아직 쇼핑 적립 내역이 없어요.\n차있지에서 쇼핑몰로 이동해 구매하면 여기에 표시돼요.").font(.pd(14)).foregroundStyle(Brand.muted)
                            .multilineTextAlignment(.center).lineSpacing(4).padding(.top, 40)
                    }
                    ForEach(history.rows) { row($0) }
                }.padding(16)
            }
        }.background(Brand.page.ignoresSafeArea())
    }
    private func row(_ r: ShopHistory.Row) -> some View {
        let off = r.state == "canceled", ok = r.state == "confirmed"
        return HStack(spacing: 12) {
            MallLogo(id: r.merchantId, name: r.merchantId, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(Mall.find(r.merchantId)?.name ?? r.merchantId).font(.pd(15, .bold)).foregroundStyle(Brand.text)
                Text(r.product).font(.pd(12)).foregroundStyle(Brand.muted).lineLimit(1)
                Text("\(r.day) · \(r.price.formatted())원").font(.pd(12)).foregroundStyle(Brand.muted)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 4) {
                Text(r.points.pointText).font(.pd(15, .heavy)).strikethrough(off).foregroundStyle(off ? Brand.muted : ok ? Color(hex: 0x2F6DF6) : Brand.text)
                Text(ok ? "적립 확정" : off ? "적립 취소" : "적립 예정").font(.pd(11, .bold)).foregroundStyle(ok ? Color(hex: 0x2F6DF6) : off ? Brand.muted : Color(hex: 0xB45309))
                    .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(ok ? Color(hex: 0xEAF1FF) : off ? Color(hex: 0xF3F4F6) : Brand.softYellow))
            }
        }.padding(16).box()
    }
}

private struct MallDetailView: View {
    let mall: Mall
    @EnvironmentObject var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var needLogin = false
    private let blue = Color(hex: 0x2F6DF6)

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: mall.name) { dismiss() }
            ScrollView {
                VStack(spacing: 14) {
                    top
                    section("적립 받는 방법", ["아래 \"쇼핑하고 적립받기\" 버튼으로 \(mall.name)에 이동해요",
                        "이동한 뒤 바로 구매해요 (장바구니에 담아 둔 상품도 이 버튼으로 들어가서 결제)",
                        "구매하면 보통 1~2일 안에 \"적립 예정\"으로 표시돼요",
                        "쇼핑몰에서 구매가 확정되면 \"적립 확정\"으로 바뀌고 바로 쓸 수 있어요"], numbered: true)
                    section("적립 포인트는 이렇게 써요", ["적립 확정된 포인트는 내 포인트에 더해져 상품권 교환에 쓸 수 있어요",
                        "적립 예정 포인트는 구매가 확정되기 전이라 아직 쓸 수 없어요",
                        "구매 확정까지 쇼핑몰에 따라 약 1~2달 걸릴 수 있어요", "현금 출금은 되지 않아요"])
                    section("적립 조건을 꼭 확인해 주세요", ["차있지에서 이동한 뒤 구매해야 적립돼요", "다른 쇼핑몰이나 적립 사이트를 거치면 적립되지 않아요",
                        "상품권·e쿠폰 등 적립이 안 되는 상품이 있어요", "사파리의 광고 차단 기능을 쓰면 적립이 안 될 수 있어요", "비회원 구매는 적립이 안 될 수 있어요"])
                    section("적립 전 참고해 주세요", ["쿠폰·포인트·배송비를 뺀 실제 결제 금액 기준으로 적립돼요", "반품·취소·교환하면 적립도 취소되거나 줄어들어요",
                        "적립률은 쇼핑몰 사정에 따라 바뀔 수 있고, 상품·카테고리마다 다를 수 있어요",
                        "7일이 지나도 적립 예정이 보이지 않으면 문의하기로 주문번호를 알려 주세요"])
                    Text("이 링크는 제휴마케팅이 포함된 광고로, 차있지는 판매 수수료를 받을 수 있어요.").font(.pd(12)).foregroundStyle(Brand.muted)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }.padding(16)
            }
            YellowButton(title: "쇼핑하고 적립받기", height: 56) {
                guard let uid = session.user?.uid else { needLogin = true; return }
                if let u = Mall.link(mall.id, uid: uid) { UIApplication.shared.open(u) }
            }.padding(.horizontal, 16).padding(.vertical, 10).background(Color.white.ignoresSafeArea(edges: .bottom))
        }
        .background(Brand.page.ignoresSafeArea())
        .overlay {
            if needLogin {
                BrandDialog(title: "로그인이 필요해요", confirm: "확인했어요", onCancel: { needLogin = false }, onConfirm: { needLogin = false }) {
                    Text("로그인해야 구매 내역을 내 포인트로 적립할 수 있어요.").font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                }
            }
        }
    }

    private var top: some View {
        VStack(spacing: 20) {
            HStack {
                Text("이 쇼핑몰 적립률").font(.pd(15, .bold)).foregroundStyle(Color(hex: 0x4B5563)); Spacer()
                Text("\(mall.rate) 적립").font(.pd(14, .bold)).foregroundStyle(blue).padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(Color(hex: 0xEAF1FF)))
            }
            HStack(alignment: .top) {
                VStack(spacing: 10) { MallLogo(id: mall.id, name: mall.name, size: 56); Text("\(mall.name)\n쇼핑하고") }.frame(maxWidth: .infinity)
                Text("›").font(.pd(26)).foregroundStyle(Brand.muted).padding(.top, 12)
                VStack(spacing: 10) { Emo("bolt", 36).frame(width: 56, height: 56).background(Circle().fill(Brand.softYellow)); Text("구매 확정 후\n포인트 받기") }.frame(maxWidth: .infinity)
            }.font(.pd(14, .bold)).foregroundStyle(Brand.text).multilineTextAlignment(.center).lineSpacing(3)
        }.padding(18).box()
    }

    private func section(_ title: String, _ lines: [String], numbered: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.pd(17, .bold)).foregroundStyle(Brand.text).padding(.bottom, 2)
            ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                HStack(alignment: .top, spacing: 8) {
                    Text(numbered ? "\(i + 1)" : "•").font(.pd(12, .bold)).foregroundStyle(numbered ? blue : Color(hex: 0x9CA3AF)).frame(width: 20, height: 20)
                        .background(Circle().fill(numbered ? Color(hex: 0xEAF1FF) : .clear))
                    Text(l).font(.pd(14)).foregroundStyle(Color(hex: 0x374151)).lineSpacing(3)
                }
            }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).box()
    }
}
