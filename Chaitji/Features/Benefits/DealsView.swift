import SwiftUI

/// 쿠폰받기 (안드로이드 CouponScreen 과 같은 구성): 제휴 쇼핑몰 할인코드·기획전.
/// 앱에 든 coupons.json 을 먼저 보여주고, 웹에 새 목록이 있으면 바꿔요.
struct DealsView: View {
    struct Deal: Decodable, Hashable {
        let mid, name, title: String
        var cat, label, sub, code, until, tu: String?
        var hideCode: Bool?
        var category: String { cat ?? "기타" }
        var coupon: String? { code?.isEmpty == false ? code : nil }
    }
    private struct File: Decodable { let coupons: [Deal] }

    @EnvironmentObject var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var deals: [Deal] = []
    @State private var category = "전체"
    @State private var mall: String?
    @State private var expanded = Set<String>()
    private let categories = ["전체", "여행", "쇼핑", "패션·뷰티", "식품·건강", "디지털·가전"]
    private let gray = Color(hex: 0x6B7280), page = Color(hex: 0xEFF0F2), blue = Color(hex: 0x2F6DF6)

    private var inCategory: [Deal] { deals.filter { category == "전체" || $0.category == category } }
    /// 쇼핑몰별 묶음 (목록 순서 유지)
    private static func groups(_ d: [Deal]) -> [(id: String, items: [Deal])] {
        var order: [String] = [], map: [String: [Deal]] = [:]
        for x in d { if map[x.mid] == nil { order.append(x.mid) }; map[x.mid, default: []].append(x) }
        return order.map { ($0, map[$0]!) }
    }

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "쿠폰 받기") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) { ForEach(categories, id: \.self) { c in ChipTab(title: c, on: c == category) { category = c; mall = nil } } }.padding(.horizontal, 16)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 0) {
                            chip(nil, "전체")
                            ForEach(Self.groups(inCategory), id: \.id) { g in chip(g.id, g.items[0].name) }
                        }.padding(.horizontal, 10)
                    }.padding(.top, 12)
                    list.padding(.horizontal, 14)
                }.padding(.top, 4).padding(.bottom, 32)
            }
        }
        .background(page.ignoresSafeArea())
        .task { await load() }
    }

    private func load() async {
        if let u = Bundle.main.url(forResource: "coupons", withExtension: "json"), let d = try? Data(contentsOf: u) { deals = Self.parse(d) }
        var r = URLRequest(url: URL(string: "https://chaitji.web.app/coupons.json")!); r.timeoutInterval = 6
        if let (d, res) = try? await URLSession.shared.data(for: r), (res as? HTTPURLResponse)?.statusCode == 200 {
            let fresh = Self.parse(d); if !fresh.isEmpty { deals = fresh }
        }
    }
    /// 기한이 지난 쿠폰은 빼요 (한국 날짜 기준)
    static func parse(_ d: Data) -> [Deal] {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Asia/Seoul"); f.dateFormat = "yyyy-MM-dd"
        let today = f.string(from: Date())
        return ((try? JSONDecoder().decode(File.self, from: d))?.coupons ?? []).filter { ($0.until ?? "").isEmpty || $0.until! >= today }
    }

    private func chip(_ id: String?, _ name: String) -> some View {
        let on = mall == id
        return Button { mall = id } label: {
            VStack(spacing: 7) {
                if let id { MallLogo(id: id, name: name, size: 40) }
                else { Text("ALL").font(.pd(13, .heavy)).foregroundStyle(Brand.text).frame(width: 40, height: 40).box(.white, 10) }
                Text(name).font(.pd(11, on ? .bold : .regular)).foregroundStyle(on ? Brand.text : gray).lineLimit(1)
            }.frame(width: 64).overlay(alignment: .bottom) { if on { Capsule().fill(Brand.dark).frame(width: 20, height: 3).offset(y: 6) } }
                .padding(.bottom, 8).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var list: some View {
        let groups = Self.groups(inCategory.filter { mall == nil || $0.mid == mall })
        if groups.isEmpty {
            Text("지금 받을 수 있는 쿠폰이 없어요.\n새 쿠폰이 나오면 여기에 모아 드릴게요.").font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(4)
                .frame(maxWidth: .infinity).padding(.top, 48)
        }
        ForEach(groups, id: \.id) { g in
            let all = expanded.contains(g.id) || mall == g.id
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    MallLogo(id: g.id, name: g.items[0].name, size: 32)
                    Text(g.items[0].name).font(.pd(18, .heavy)).foregroundStyle(Brand.text); Spacer()
                    if let m = Mall.find(g.id), m.ready {
                        Text("+ \(m.rate) 적립").font(.pd(11, .bold)).foregroundStyle(blue).padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(Color(hex: 0xEAF1FF)))
                    }
                }.padding(.horizontal, 4)
                ForEach(Array((all ? g.items : Array(g.items.prefix(2))).enumerated()), id: \.offset) { _, d in card(d) }
                if !all && g.items.count > 2 {
                    Button { expanded.insert(g.id) } label: {
                        Text("\(g.items.count - 2)개 더 보기 ⌄").font(.pd(14.5, .bold)).foregroundStyle(Color(hex: 0x4B5563)).frame(maxWidth: .infinity, minHeight: 40)
                    }.buttonStyle(.plain)
                }
            }.padding(.top, 18)
        }
        Text("차있지 쿠폰 링크로 들어가야 쿠폰이 적용되고 쇼핑 적립도 함께 받아요.\n쿠폰은 쇼핑몰 사정으로 일찍 끝나거나 바뀔 수 있어요. 자세한 조건은 쇼핑몰에서 확인해 주세요.\n이 링크는 제휴마케팅이 포함된 광고로, 차있지는 판매 수수료를 받을 수 있어요.")
            .font(.pd(12)).foregroundStyle(Brand.muted).lineSpacing(3).padding(.horizontal, 4).padding(.top, 20)
    }

    private func card(_ d: Deal) -> some View {
        let sub = d.sub ?? "", label = d.label ?? ""
        return Button { use(d) } label: {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(sub.isEmpty ? label : "\(label) · \(sub)").font(.pd(12.5)).foregroundStyle(gray).lineSpacing(2)
                    Text(d.title).font(.pd(20, .heavy)).foregroundStyle(Brand.text)
                    if let c = d.coupon {
                        Text(d.hideCode == true ? "코드 복사" : c).font(.pd(14, .bold)).foregroundStyle(Brand.text).padding(.horizontal, 9).padding(.vertical, 3).box(Color(hex: 0xF0F1F3), 7)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color(hex: 0xC8CCD2), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    if let u = d.until, u.count == 10 {
                        let p = u.split(separator: "-").compactMap { Int($0) }
                        if p.count == 3 { Text("\(p[1])/\(p[2])까지").font(.pd(12.5)).foregroundStyle(gray) }
                    }
                }.multilineTextAlignment(.leading).padding(.leading, 16).padding(.trailing, 10).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
                Line().stroke(Color(hex: 0xD5DAE1), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(width: 1.5).padding(.vertical, 14)
                VStack(spacing: 6) {
                    Image(systemName: d.coupon != nil ? "doc.on.doc" : "arrow.right").font(.system(size: 17, weight: .semibold)).foregroundStyle(d.coupon != nil ? .white : blue)
                        .frame(width: 40, height: 40).background(Circle().fill(d.coupon != nil ? blue : Color(hex: 0xEAF1FF)))
                    Text(d.coupon != nil ? "복사하고 가기" : "받으러 가기").font(.pd(11)).foregroundStyle(Color(hex: 0x4B5563))
                }.frame(width: 88)
            }
            .background(Ticket(notchFromRight: 88).fill(.white).shadow(color: .black.opacity(0.06), radius: 3, y: 1))
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(d.name) \(d.title). \(d.coupon != nil ? "코드 복사하고 가기" : "받으러 가기")")
    }

    private func use(_ d: Deal) {
        guard let u = Mall.link(d.mid, to: d.tu, uid: session.user?.uid) else { return }
        guard let c = d.coupon else { UIApplication.shared.open(u); return }
        UIPasteboard.general.string = c
        RewardsStore.shared.toast = "쿠폰 코드를 복사했어요. 결제할 때 붙여 넣어 주세요"
        Task { try? await Task.sleep(nanoseconds: 900_000_000); await UIApplication.shared.open(u) }
    }

    private struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.midX, y: r.minY)); $0.addLine(to: CGPoint(x: r.midX, y: r.maxY)) } } }
    /// 위·아래에 반원 홈이 있는 티켓 모양
    private struct Ticket: Shape {
        let notchFromRight: CGFloat
        func path(in r: CGRect) -> Path {
            let c: CGFloat = 16, n: CGFloat = 9, x = r.maxX - notchFromRight
            return Path { p in
                p.move(to: CGPoint(x: r.minX + c, y: r.minY)); p.addLine(to: CGPoint(x: x - n, y: r.minY))
                p.addArc(center: CGPoint(x: x, y: r.minY), radius: n, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: c)
                p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: c)
                p.addLine(to: CGPoint(x: x + n, y: r.maxY))
                p.addArc(center: CGPoint(x: x, y: r.maxY), radius: n, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
                p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: c)
                p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: c)
                p.closeSubpath()
            }
        }
    }
}
