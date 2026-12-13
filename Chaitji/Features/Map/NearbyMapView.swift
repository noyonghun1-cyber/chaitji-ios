import SwiftUI
import MapKit
import CoreLocation
import SafariServices

/// 지도 탭 (안드로이드 MapScreen 과 같은 구성): 위쪽 종류 칩 → 세부 칩 → 지도(가격·이름 핀) → 아래 목록 시트.
/// 장소 데이터는 정보 사이트의 근처 찾기 파일(/geo/{종류}/{격자}.json), 장소를 누르면 상세 페이지를 띄워요.
struct NearbyMapView: View {
    @EnvironmentObject var router: AppRouter
    @StateObject private var model = NearbyModel()
    @State private var region = MKCoordinateRegion(center: NearbyModel.seoul, span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03))
    @State private var tall = false
    @State private var detail: URL?
    @State private var moved = false
    @State private var programmatic = false

    var body: some View {
        GeometryReader { geo in
            let low = geo.size.height * 0.42
            let sheetH = tall ? geo.size.height * 0.78 : low
            ZStack(alignment: .top) {
                Map(coordinateRegion: Binding(get: { region }, set: { r in
                    region = r
                    if !programmatic && model.center != nil { moved = true }
                }), showsUserLocation: true, annotationItems: Array(model.results.prefix(20))) { p in
                    MapAnnotation(coordinate: p.coordinate) {
                        Button { focus(p) } label: {
                            Text(p.pin).font(.pd(13, .bold)).foregroundStyle(model.focused == p.id ? Brand.dark : .white)
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 10).fill(model.focused == p.id ? Brand.yellow : Brand.dark))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: 2))
                                .zIndex(model.focused == p.id ? 1 : 0)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.bottom, low - 20)
                .ignoresSafeArea(edges: .top)
                .onTapGesture { if tall { withAnimation { tall = false } } }

                VStack(alignment: .leading, spacing: 6) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(NearbyModel.types) { t in
                                let on = t.k == model.type.k
                                Button { select(t.k) } label: {
                                    Text("\(t.ico)  \(t.label)").font(.pd(14, .bold)).foregroundStyle(on ? .white : Brand.dark)
                                        .padding(.horizontal, 14).padding(.vertical, 9)
                                        .background(Capsule().fill(on ? Brand.dark : .white).shadow(color: .black.opacity(0.15), radius: 3, y: 1))
                                }.buttonStyle(.plain)
                            }
                        }.padding(.horizontal, 12).padding(.vertical, 3)
                    }
                    if !model.type.subs.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(model.type.subs, id: \.0) { k, label in
                                    let on = model.sub == k
                                    Button { model.sub = on ? "" : k; Task { await search() } } label: {
                                        Text(label).font(.pd(12.5, .bold)).foregroundStyle(on ? Brand.dark : Color(hex: 0x4B5563))
                                            .padding(.horizontal, 12).padding(.vertical, 6)
                                            .background(Capsule().fill(on ? Brand.yellow : .white).shadow(color: .black.opacity(0.12), radius: 2, y: 1))
                                    }.buttonStyle(.plain)
                                }
                            }.padding(.horizontal, 12).padding(.vertical, 2)
                        }
                    }
                    if moved {
                        Button { model.center = region.center; Task { await search() } } label: {
                            Text("↻  이 지역에서 다시 찾기").font(.pd(13.5, .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 16).padding(.vertical, 10)
                                .background(Capsule().fill(Brand.dark).shadow(color: .black.opacity(0.2), radius: 4, y: 2))
                        }.buttonStyle(.plain).frame(maxWidth: .infinity).padding(.top, 8)
                    }
                }.padding(.top, 12)

                if !tall {
                    Button { locate(force: true) } label: {
                        Text("◎").font(.system(size: 22, weight: .bold)).foregroundStyle(Brand.dark)
                            .frame(width: 48, height: 48).background(Circle().fill(.white).shadow(color: .black.opacity(0.18), radius: 4, y: 2))
                    }
                    .accessibilityLabel("내 위치")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 14).padding(.bottom, low + 12)
                }

                sheet.frame(height: sheetH).frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .background(Brand.page)
        .onAppear { if model.center == nil { locate(force: false) } }
        .onChange(of: router.mapType) { k in select(k) }
        .onChange(of: router.tab) { t in if t == .map && model.type.k != router.mapType { select(router.mapType) } }
        .sheet(item: Binding(get: { detail.map { IdentifiedURL(url: $0) } }, set: { detail = $0?.url })) { u in
            SafariView(url: u.url).ignoresSafeArea()
        }
    }

    private struct IdentifiedURL: Identifiable { let url: URL; var id: String { url.absoluteString } }

    private var sheet: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.2)) { tall.toggle() } } label: {
                Capsule().fill(Color(hex: 0xE9EBEF)).frame(width: 40, height: 5).frame(maxWidth: .infinity, minHeight: 26)
            }.buttonStyle(.plain).accessibilityLabel(tall ? "목록 줄이기" : "목록 크게 보기")
            HStack {
                Text("내 주변 \(model.type.label)").font(.pd(18, .heavy)).foregroundStyle(Brand.text)
                Spacer()
                if !model.results.isEmpty { Text("가까운 \(model.results.count)곳").font(.pd(13, .bold)).foregroundStyle(Brand.muted) }
            }.padding(.horizontal, 20).padding(.top, 2).padding(.bottom, 8)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if let m = model.message {
                            Text(m).font(.pd(14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3)
                                .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 12)
                        }
                        ForEach(model.results) { p in
                            row(p).id(p.id)
                                .background(model.focused == p.id ? Brand.softYellow : Color.clear)
                        }
                        Color.clear.frame(height: 16)
                    }
                }
                .onChange(of: model.focused) { id in if let id { withAnimation { proxy.scrollTo(id, anchor: .top) } } }
            }
        }
        .background(Corners(radius: 22, corners: [.topLeft, .topRight]).fill(.white).shadow(color: .black.opacity(0.12), radius: 8, y: -2))
    }

    private func row(_ p: NearbyPlace) -> some View {
        Button { detail = model.detailURL(p) } label: {
            HStack(spacing: 14) {
                Text(model.type.ico).font(.system(size: 22)).frame(width: 46, height: 46).box(Brand.page, 14)
                VStack(alignment: .leading, spacing: 5) {
                    Text(p.name).font(.pd(15.5, .bold)).foregroundStyle(Brand.text).lineLimit(1)
                    HStack(spacing: 6) {
                        ForEach(Array(p.badges.prefix(2)), id: \.self) { b in
                            let free = b.contains("무료")
                            Text(b).font(.pd(11.5, .bold)).foregroundStyle(Color(hex: free ? 0x0C7A43 : 0x4B5563)).lineLimit(1)
                                .padding(.horizontal, 6).padding(.vertical, 2).box(Color(hex: free ? 0xE3F6EC : 0xEEF0F3), 6)
                        }
                        Text(NearbyModel.fmt(p.dist) + (p.meta.isEmpty ? "" : " · \(p.meta)")).font(.pd(12.5)).foregroundStyle(Brand.muted).lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 2) {
                    if !p.top.isEmpty { Text(p.top).font(.pd(15.5, .bold)).foregroundStyle(Brand.text) }
                    if !p.bottom.isEmpty { Text(p.bottom).font(.pd(11.5)).foregroundStyle(Brand.muted) }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    // MARK: 동작
    private func select(_ k: String) {
        guard let t = NearbyModel.types.first(where: { $0.k == k }) else { return }
        if router.mapType != k { router.mapType = k }
        guard t.k != model.type.k else { return }
        model.type = t; model.sub = ""
        if model.center != nil { Task { await search() } }
    }

    private func locate(force: Bool) {
        model.message = "위치를 확인하고 있어요…"
        model.locator.request { loc in
            if let loc {
                model.center = loc.coordinate
                Task { await search() }
            } else if model.center == nil || force {
                model.center = NearbyModel.seoul
                Task { await search(note: "위치 권한을 허용하면 내 주변을 바로 보여드려요. 지금은 서울시청 주변이에요.") }
            }
        }
    }

    private func search(note: String? = nil) async {
        moved = false
        await model.search()
        if let note { model.message = note }
        fit()
    }

    private func fit() {
        guard let c = model.center else { return }
        let pts = model.results.prefix(12).map(\.coordinate) + [c]
        let lats = pts.map(\.latitude), lngs = pts.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2, longitude: (lngs.min()! + lngs.max()!) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.01, (lats.max()! - lats.min()!) * 1.4), longitudeDelta: max(0.01, (lngs.max()! - lngs.min()!) * 1.4))
        programmatic = true
        withAnimation { region = MKCoordinateRegion(center: center, span: span) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { programmatic = false; moved = false }
    }

    private func focus(_ p: NearbyPlace) {
        model.focused = p.id
        programmatic = true
        withAnimation { region.center = p.coordinate }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { programmatic = false }
    }
}

struct NearbyPlace: Identifiable, Equatable {
    let id: String, name: String
    let lat: Double, lng: Double
    let badges: [String]
    let meta: String, top: String, bottom: String
    let dist: Double
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
    var pin: String { top.isEmpty ? String(name.prefix(8)) : top }
}

@MainActor
final class NearbyModel: ObservableObject {
    struct PlaceType: Identifiable { let k, label, ico, path: String; let subs: [(String, String)]; var id: String { k } }

    static let host = "info.xn--1u5bq4b00c.kr"
    static let seoul = CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780)
    static let types: [PlaceType] = [
        PlaceType(k: "gas", label: "주유소", ico: "⛽", path: "/gas/station/", subs: []),
        PlaceType(k: "charge", label: "전기차 충전", ico: "🔌", path: "/charge/station/", subs: [("fast", "급속"), ("free", "무료 주차"), ("h24", "24시간")]),
        PlaceType(k: "parking", label: "주차장", ico: "🅿️", path: "/parking/lot/", subs: [("free", "무료"), ("pub", "공영"), ("h24", "24시간")]),
        PlaceType(k: "repair", label: "정비소", ico: "🔧", path: "/repair/shop/", subs: [("k1", "1급"), ("k2", "2급"), ("k3", "카센터")]),
        PlaceType(k: "inspect", label: "검사소", ico: "✅", path: "/inspect/station/", subs: [("pub", "공단"), ("reg", "정기검사")]),
        PlaceType(k: "rest", label: "휴게소", ico: "☕", path: "/rest/place/", subs: [("area", "휴게소"), ("shelter", "졸음쉼터"), ("ev", "전기차 충전")]),
    ]
    private static let cell = 20.0

    @Published var type = types[0]
    @Published var sub = ""
    @Published var center: CLLocationCoordinate2D?
    @Published var results: [NearbyPlace] = []
    @Published var message: String?
    @Published var focused: String?
    let locator = OneShotLocator()
    private var cache: [String: [Any]] = [:]
    private var generation = 0

    func detailURL(_ p: NearbyPlace) -> URL? {
        let id = p.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? p.id
        return URL(string: "https://\(Self.host)\(type.path)\(id)/")
    }

    func search() async {
        guard let c = center else { return }
        generation += 1
        let gen = generation, t = type, only = sub
        message = "찾고 있어요…"; focused = nil
        do {
            let found = try await near(t, c.latitude, c.longitude, only)
            guard gen == generation else { return }
            results = found
            message = found.isEmpty ? "30km 안에 찾은 곳이 없어요.\n지도를 옮겨서 다시 찾아보세요." : nil
        } catch {
            guard gen == generation else { return }
            results = []; message = "정보를 불러오지 못했어요.\n인터넷 연결을 확인해 주세요."
        }
    }

    private func near(_ t: PlaceType, _ lat: Double, _ lng: Double, _ only: String) async throws -> [NearbyPlace] {
        let keys = Set(try await getJSON("/geo/\(t.k)/index.json").compactMap { $0 as? String })
        let cy = Int(floor(lat * Self.cell)), cx = Int(floor(lng * Self.cell))
        var loaded = Set<String>(), found: [NearbyPlace] = []
        var r = 0
        while true {
            var want: [String] = []
            for y in (cy - r)...(cy + r) { for x in (cx - r)...(cx + r) { let k = "\(y)_\(x)"; if keys.contains(k) && loaded.insert(k).inserted { want.append(k) } } }
            let arrays = try await withThrowingTaskGroup(of: [Any].self) { g -> [[Any]] in
                for k in want { g.addTask { try await self.getJSON("/geo/\(t.k)/\(k).json") } }
                var out: [[Any]] = []; for try await a in g { out.append(a) }; return out
            }
            for arr in arrays {
                for case let p as [Any] in arr {
                    func s(_ i: Int) -> String { i < p.count ? (p[i] as? String ?? (p[i] as? NSNumber)?.stringValue ?? "") : "" }
                    func d(_ i: Int) -> Double { i < p.count ? ((p[i] as? NSNumber)?.doubleValue ?? Double(s(i)) ?? 0) : 0 }
                    if !only.isEmpty && !" \(s(8)) ".contains(" \(only) ") { continue }
                    let plat = d(2), plng = d(3)
                    found.append(NearbyPlace(id: s(0), name: s(1), lat: plat, lng: plng,
                                             badges: s(4).split(separator: "|").map { String($0.split(separator: "~").first ?? "") }.filter { !$0.isEmpty },
                                             meta: Self.strip(String(s(5).split(separator: "|").first ?? "")), top: Self.strip(s(6)), bottom: Self.strip(s(7)),
                                             dist: Self.distM(lat, lng, plat, plng)))
                }
            }
            let inside = found.filter { $0.dist <= Double(r) * 4400 }.count
            if (inside >= 25 || r >= 6) && r >= 1 { break }
            r += 1
        }
        return Array(found.sorted { $0.dist < $1.dist }.prefix(40).filter { $0.dist <= 30_000 })
    }

    nonisolated private func fetch(_ path: String) async throws -> [Any] {
        var req = URLRequest(url: URL(string: "https://\(Self.host)\(path)")!, timeoutInterval: 10)
        req.setValue("ChaitjiApp/1 iOS", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return [] }
        return (try JSONSerialization.jsonObject(with: data) as? [Any]) ?? []
    }

    private func getJSON(_ path: String) async throws -> [Any] {
        if let c = cache[path] { return c }
        let a = try await fetch(path)
        cache[path] = a
        return a
    }

    static func distM(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
        let t = Double.pi / 180, x = (d - b) * t * cos((a + c) / 2 * t), y = (c - a) * t
        return (x * x + y * y).squareRoot() * 6_371_000
    }
    static func fmt(_ m: Double) -> String {
        m < 1000 ? "\(Int((m / 10).rounded()) * 10)m" : m < 10_000 ? String(format: "%.1fkm", m / 1000) : "\(Int((m / 1000).rounded()))km"
    }
    static func strip(_ s: String) -> String {
        guard s.contains("<") || s.contains("&") else { return s.trimmingCharacters(in: .whitespaces) }
        var out = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (k, v) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " "), ("&#8361;", "₩")] { out = out.replacingOccurrences(of: k, with: v) }
        return out.trimmingCharacters(in: .whitespaces)
    }
}

/// 현재 위치 한 번 받기 (권한이 없으면 '앱 사용 중'으로 물어봄, 5초 안에 못 받으면 nil)
final class OneShotLocator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var done: ((CLLocation?) -> Void)?
    private var timer: Timer?

    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyHundredMeters }

    func request(_ done: @escaping (CLLocation?) -> Void) {
        self.done = done
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in self?.finish(self?.manager.location) }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(nil)
        default:
            if let l = manager.location, l.timestamp.timeIntervalSinceNow > -120 { finish(l) } else { manager.requestLocation() }
        }
    }

    private func finish(_ l: CLLocation?) {
        timer?.invalidate(); timer = nil
        let d = done; done = nil
        DispatchQueue.main.async { d?(l) }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        guard done != nil else { return }
        switch m.authorizationStatus {
        case .notDetermined: break
        case .denied, .restricted: finish(nil)
        default: m.requestLocation()
        }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) { if done != nil { finish(locations.last) } }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { if done != nil { finish(m.location) } }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let c = SFSafariViewController(url: url); c.preferredControlTintColor = UIColor(Brand.dark); return c
    }
    func updateUIViewController(_ c: SFSafariViewController, context: Context) {}
}
