import Foundation

/// 링크프라이스 승인 + 캐시백 허용 쇼핑몰 (안드로이드 ShoppingScreen.malls 와 같은 목록, 2026-12-23 기준)
struct Mall: Identifiable, Hashable {
    let name, category: String
    /// 링크프라이스가 주는 최대 커미션(%). 회원에게는 share 만큼 돌려줘요.
    let commission: Double
    let id: String
    /// 로고 바탕색 (흰색이면 nil)
    let bg: UInt32?
    /// false = 제휴 승인 대기
    let ready: Bool
    init(_ name: String, _ category: String, _ commission: Double, _ id: String, bg: UInt32? = nil, ready: Bool = true) {
        self.name = name; self.category = category; self.commission = commission; self.id = id; self.bg = bg; self.ready = ready
    }
    var rate: String { "최대 " + String(format: "%.1f", commission * Self.share).replacingOccurrences(of: ".0", with: "") + "%" }

    static let share = 0.5
    static let affiliateId = "A100712832"
    static let categories = ["전체", "종합", "식품", "패션", "뷰티", "디지털", "여행", "도서", "기타"]
    static func logo(_ id: String) -> String { "logo_" + (id.first?.isNumber == true ? "n" : "") + id.lowercased() }
    static func find(_ id: String) -> Mall? { all.first { $0.id == id } }

    /// 제휴 링크. to 가 있으면 그 페이지로 바로 가요.
    static func link(_ id: String, to: String? = nil, uid: String?) -> URL? {
        var ok = CharacterSet.alphanumerics; ok.insert(charactersIn: "-_.~")
        func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: ok) ?? "" }
        var s = "https://click.linkprice.com/click.php?m=\(id)&a=\(affiliateId)"
        if let to, !to.isEmpty { s += "&l=9999&tu=" + enc(to) } else { s += "&l=0000" }
        if let uid, !uid.isEmpty { s += "&u_id=" + enc(uid) }
        return URL(string: s)
    }

    /// 많이 쓰는 쇼핑몰을 위로 (용용 요청 2026-12-23)
    private static let popular = ["aliexpress", "ctrip", "11st", "gmarket", "kurly", "tossshop", "yanolja", "hotelskr", "auction", "lotteon", "emart",
        "himart", "agoda", "expedia", "socar", "gseshop", "ssglive", "adidas", "applecom", "lgecom", "myrealtrip", "klook", "shein", "iherb",
        "yes24", "kbbook", "wconcept", "cjbrand", "hmall", "woori", "nsseshop", "gongyoung", "musinsa"]
    static let all: [Mall] = list.enumerated().sorted { a, b in
        (popular.firstIndex(of: a.element.id) ?? popular.count + a.offset) < (popular.firstIndex(of: b.element.id) ?? popular.count + b.offset)
    }.map(\.element)

    private static let list: [Mall] = [
        .init("알리익스프레스", "종합", 6.3, "aliexpress", bg: nil, ready: false),
        .init("트립닷컴", "여행", 4.9, "ctrip", bg: nil, ready: false),
        .init("11번가", "종합", 1.05, "11st", bg: nil, ready: false),
        .init("컬리", "식품", 3.5, "kurly", bg: 0x672091, ready: false),
        .init("GS SHOP", "종합", 1.6, "gseshop", bg: nil, ready: false),
        .init("신세계라이브쇼핑", "종합", 4.9, "ssglive", bg: nil, ready: false),
        .init("LF몰", "패션", 2.1, "lfmall", bg: nil, ready: false),
        .init("아디다스", "패션", 5.6, "adidas", bg: nil, ready: false),
        .init("크록스", "패션", 2.8, "crocskr", bg: nil, ready: false),
        .init("COS", "패션", 3.81, "coskr", bg: nil, ready: false),
        .init("스와로브스키", "패션", 3.5, "swarovski", bg: nil, ready: false),
        .init("Apple", "디지털", 2.1, "applecom", bg: nil, ready: false),
        .init("LG전자", "디지털", 1.4, "lgecom", bg: nil, ready: false),
        .init("레고", "기타", 1.9, "legokr", bg: nil, ready: false),
        .init("맘큐", "기타", 3.5, "momq", bg: 0x5C4C66, ready: false),
        .init("IHG", "여행", 2.1, "ihghotel", bg: nil, ready: false),
        .init("메이시스", "종합", 2.1, "macys", bg: nil, ready: false),
        .init("클룩", "여행", 10.5, "klook", bg: nil),
        .init("CJ더마켓", "식품", 2.1, "cjbrand", bg: nil),
        .init("샥즈", "디지털", 7.0, "shockzkr", bg: nil),
        .init("쏘카", "여행", 4.2, "socar", bg: nil),
        .init("토스쇼핑", "종합", 3.18, "tossshop", bg: nil),
        .init("아고다", "여행", 4.9, "agoda", bg: nil),
        .init("G마켓", "종합", 0.6, "gmarket", bg: nil),
        .init("NOL(야놀자)", "여행", 2.8, "yanolja", bg: nil),
        .init("롯데온", "종합", 1.4, "lotteon", bg: nil),
        .init("예스24", "도서", 2.1, "yes24", bg: nil),
        .init("W컨셉", "패션", 2.1, "wconcept", bg: nil),
        .init("하이마트", "디지털", 1.26, "himart", bg: nil),
        .init("교보문고", "도서", 2.1, "kbbook", bg: 0x011E60),
        .init("옥션", "종합", 0.6, "auction", bg: nil),
        .init("Hmall", "종합", 1.44, "hmall", bg: nil),
        .init("마이리얼트립", "여행", 14.35, "myrealtrip", bg: nil),
        .init("대상웰라이프", "식품", 10.5, "dswellife", bg: nil),
        .init("하프클럽", "패션", 2.1, "halfclub1", bg: nil),
        .init("포스티", "패션", 2.8, "posty", bg: 0x000000),
        .init("이마트몰", "식품", 1.0, "emart", bg: nil),
        .init("레노버", "디지털", 4.2, "lenovo", bg: 0x231F20),
        .init("라쿠텐 트래블", "여행", 5.09, "rakutentr", bg: nil),
        .init("롯데홈쇼핑", "종합", 1.2, "woori", bg: nil),
        .init("풀무원", "식품", 3.5, "pulmuone", bg: nil),
        .init("NS홈쇼핑", "종합", 2.0, "nsseshop", bg: nil),
        .init("아이허브", "식품", 0.7, "iherb", bg: nil),
        .init("티스테이션", "기타", 3.5, "tstation", bg: nil),
        .init("떠리몰", "식품", 2.1, "thirtymall", bg: 0xFF3963),
        .init("공영홈쇼핑", "종합", 2.1, "gongyoung", bg: nil),
        .init("보리보리", "패션", 2.1, "boribori", bg: 0xFAA71B),
        .init("뉴퍼마켓", "식품", 4.9, "newper", bg: nil),
        .init("이유몰", "식품", 2.8, "eyoumall", bg: 0xED1C24),
        .init("땡처리닷컴", "여행", 4.9, "072com", bg: nil),
        .init("도요타렌터카", "여행", 10.5, "toyotarent", bg: nil),
        .init("유심사", "여행", 12.6, "usimsa", bg: nil),
        .init("슈마커", "패션", 3.5, "smk", bg: nil),
        .init("제주패스", "여행", 7.0, "jejupass", bg: 0x26285D),
        .init("아르켓", "패션", 4.2, "arket", bg: nil),
        .init("H패션몰", "패션", 2.1, "hfashion", bg: nil),
        .init("도시락eSIM", "여행", 12.6, "dosirak1", bg: nil),
        .init("HBX", "패션", 4.2, "hbx", bg: nil),
        .init("리퍼연구소", "디지털", 4.9, "refurlab", bg: nil),
        .init("베네통", "패션", 3.5, "benetton1", bg: 0x00A651),
        .init("클리오", "뷰티", 3.5, "clubclio", bg: 0x242424),
        .init("쉬인", "패션", 9.54, "shein", bg: nil),
        .init("영풍문고", "도서", 2.1, "ypbooks", bg: nil),
        .init("렌즈뱅크", "뷰티", 7.0, "lensbank", bg: nil),
        .init("찰스앤키스", "패션", 5.6, "charlesnk", bg: 0x000000),
        .init("Airalo eSIM", "여행", 10.5, "airalo", bg: nil),
        .init("네이처리퍼블릭", "뷰티", 4.9, "naturerep", bg: nil),
        .init("마샬", "디지털", 3.5, "marshall", bg: 0x000000),
        .init("케이케이데이", "여행", 2.1, "kkday", bg: 0x26BEC9),
        .init("머스트잇", "패션", 1.05, "mustit", bg: nil),
        .init("윙잇", "식품", 7.0, "wingeat", bg: nil),
        .init("제이에스티나", "패션", 3.5, "jestina", bg: nil),
        .init("udemy", "기타", 17.5, "udemy", bg: nil),
        .init("호텔스닷컴", "여행", 4.4, "hotelskr", bg: nil),
        .init("익스피디아", "여행", 3.5, "expedia", bg: nil),
        .init("트래블로카", "여행", 5.6, "traveloka", bg: 0x008EFF),
        .init("레일유럽", "여행", 1.27, "re4akor", bg: nil),
        .init("Go City", "여행", 1.4, "gocity", bg: nil),
        .init("앱스토리몰", "디지털", 1.4, "cappstory", bg: nil),
        .init("피니쉬라인", "패션", 3.18, "finishline", bg: nil),
        .init("애쉬포드", "패션", 4.2, "ashford1", bg: nil),
        .init("모다오페란디", "패션", 2.8, "operandi", bg: nil),
        .init("앤아더스토리즈", "패션", 4.2, "stories", bg: nil),
        .init("안토니올리", "패션", 6.36, "antonioli", bg: nil),
        .init("베이비뵨", "기타", 5.6, "babybjorn", bg: nil),
        .init("파나티컬", "디지털", 4.2, "fanatical", bg: 0x1C1C1C),
        .init("woot", "종합", 7.0, "woot", bg: nil),
    ]
}
