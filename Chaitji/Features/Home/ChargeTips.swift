import SwiftUI

/// 홈 "알아두면 돈 되는 운전 팁" 5개 (안드로이드 차있지 ChargeTips.kt 와 같은 글)
struct ChargeTip: Identifiable {
    enum Action { case drive, benefits }
    let id: String
    let cardTitle: String
    let icon: String
    let top: UInt32, bottom: UInt32
    let tag: String
    let headline: String
    let lead: String
    let minutes: Int
    let sections: [(String, String)]
    let summary: [String]
    var actionLabel: String? = nil
    var action: Action? = nil

    static let all: [ChargeTip] = [
        ChargeTip(id: "eco", cardTitle: "기름값 아끼는\n경제 운전 습관", icon: "ic_tip_money", top: 0xFFF0B3, bottom: 0xFFD54A,
                  tag: "유류비 절약", headline: "같은 거리를 달려도\n기름값이 덜 드는 운전법",
                  lead: "급하게 출발하고 급하게 서는 습관만 줄여도 연비가 눈에 띄게 좋아져요. 차있지 운전 점수도 함께 올라가요.",
                  minutes: 2, sections: [
                    ("출발은 부드럽게", "신호가 바뀌자마자 가속 페달을 깊게 밟으면 연료가 가장 많이 들어요. 처음 5초는 천천히 속도를 올려 보세요."),
                    ("멀리 보고 미리 감속", "앞차와 신호를 멀리 보고 가속 페달에서 일찍 발을 떼면 브레이크를 덜 밟고 연료도 아껴요."),
                    ("정속 주행이 가장 효율적", "고속도로에서는 시속 80~100km 사이로 일정하게 달릴 때 연비가 가장 좋아요. 크루즈 컨트롤을 활용해 보세요."),
                    ("트렁크는 가볍게", "필요 없는 짐을 싣고 다니면 그만큼 연료가 더 들어요. 루프박스도 쓰지 않을 땐 떼어 두세요."),
                  ], summary: ["출발 5초는 천천히", "멀리 보고 미리 감속", "급가속·급감속 줄이면 등급 UP"],
                  actionLabel: "내 운전 등급 보기", action: .drive),
        ChargeTip(id: "winter", cardTitle: "겨울철 차량\n이것만 챙기세요", icon: "ic_tip_snow", top: 0xE3ECFF, bottom: 0xB9CCFF,
                  tag: "겨울 필수", headline: "추운 날,\n차가 멈추지 않게 챙길 것들",
                  lead: "기온이 떨어지면 배터리 방전, 타이어 공기압 저하, 앞유리 결빙 같은 문제가 한꺼번에 찾아와요. 미리 점검하면 출근길이 편해요.",
                  minutes: 2, sections: [
                    ("배터리 상태를 확인하세요", "시동이 평소보다 늦게 걸리면 배터리가 약해졌다는 신호예요. 겨울이 오기 전에 정비소에서 점검해 보세요."),
                    ("타이어 공기압은 조금 더", "기온이 내려가면 공기압도 떨어져요. 한 달에 한 번은 공기압을 확인하고 적정값을 맞춰 주세요."),
                    ("워셔액은 겨울용으로", "여름용 워셔액은 얼 수 있어요. 겨울용으로 바꿔 두면 눈길에도 시야를 확보할 수 있어요."),
                    ("출발 전 유리 성에 제거", "성에를 다 지우지 않고 출발하면 위험해요. 히터를 앞유리 쪽으로 틀고 잠시 기다려 주세요."),
                  ], summary: ["배터리 미리 점검", "공기압 한 달에 한 번", "겨울용 워셔액으로 교체"]),
        ChargeTip(id: "battery", cardTitle: "방전 걱정 없는\n배터리 관리법", icon: "ic_tip_battery", top: 0xDDF5E4, bottom: 0xA8E3BC,
                  tag: "차량 관리", headline: "아침에 시동이 안 걸릴 때,\n미리 막는 방법",
                  lead: "자동차 배터리는 오래 세워 두거나 짧은 거리만 반복해서 달리면 쉽게 방전돼요. 작은 습관으로 수명을 늘릴 수 있어요.",
                  minutes: 2, sections: [
                    ("일주일에 한 번은 30분 이상", "짧은 거리만 오가면 충전이 다 되지 않아요. 가끔은 30분 이상 달려 배터리를 충분히 채워 주세요."),
                    ("내릴 때 실내등·블랙박스 확인", "실내등이나 상시 녹화 블랙박스는 배터리를 계속 써요. 오래 세워 둘 땐 저전압 차단을 설정해 두세요."),
                    ("교체 주기는 3~4년", "배터리는 보통 3~4년이면 성능이 떨어져요. 정비할 때 전압을 함께 확인해 보세요."),
                  ], summary: ["가끔은 30분 이상 주행", "블랙박스 저전압 차단", "3~4년마다 점검"]),
        ChargeTip(id: "parking", cardTitle: "주정차 과태료\n피하는 법", icon: "ic_tip_parking", top: 0xFFE1D9, bottom: 0xFFB4A1,
                  tag: "생활 꿀팁", headline: "잠깐 세웠는데 과태료?\n꼭 알아둘 주정차 규칙",
                  lead: "잠깐이라고 생각해도 단속 구역에서는 바로 과태료가 나올 수 있어요. 자주 헷갈리는 곳만 기억해 두세요.",
                  minutes: 2, sections: [
                    ("절대 금지 구역 6곳", "소화전 주변, 교차로 모퉁이, 버스 정류소, 횡단보도, 어린이 보호구역 정문 앞, 인도는 1분만 세워도 단속될 수 있어요."),
                    ("노란 선 색깔을 보세요", "실선 두 줄은 주정차 금지, 실선 한 줄은 시간·요일에 따라 허용, 점선은 5분 이내 정차만 가능해요."),
                    ("단속 알림 서비스 신청", "지자체 주정차 단속 알림 서비스에 등록하면 단속 전에 문자로 알려 줘요."),
                  ], summary: ["소화전·횡단보도 앞은 금지", "노란 실선 두 줄은 금지", "단속 알림 문자 신청"]),
        ChargeTip(id: "highway", cardTitle: "장거리 운전\n졸음 막는 법", icon: "ic_tip_road", top: 0xEDE6FF, bottom: 0xC9B8FF,
                  tag: "여행 전 필독", headline: "고속도로 장거리,\n안전하게 가는 법",
                  lead: "장거리 운전에서 가장 위험한 건 졸음이에요. 미리 쉬는 곳을 정해 두면 피곤함도 덜하고 훨씬 안전해요.",
                  minutes: 2, sections: [
                    ("2시간마다 쉬어 가세요", "2시간 또는 200km마다 휴게소나 졸음쉼터에서 10분 이상 쉬어 주세요."),
                    ("창문을 자주 열어 환기", "실내 공기가 탁해지면 금방 졸려요. 30분에 한 번은 창문을 열어 환기해 주세요."),
                    ("출발 전 타이어·연료 점검", "고속도로에 오르기 전에 연료를 넉넉히 채우고 타이어 공기압을 확인하세요."),
                    ("붐비는 시간은 피해서", "명절·주말 오전은 정체가 심해요. 출발 시간을 조금만 바꿔도 운전 시간이 크게 줄어요."),
                  ], summary: ["2시간마다 10분 휴식", "30분마다 환기", "출발 전 연료·공기압 확인"]),
    ]
}

/// 홈 팁 카드 152×196 (그라데이션 + 기울어진 아이콘)
struct ChargeTipCard: View {
    let tip: ChargeTip
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: tip.top), Color(hex: tip.bottom)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(tip.icon).resizable().scaledToFit().frame(width: 96, height: 96).rotationEffect(.degrees(-10))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 6).padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 10) {
                Text(tip.tag).font(.pd(11, .bold)).foregroundStyle(Brand.text)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Color.white.opacity(0.75)))
                Text(tip.cardTitle).font(.pd(16, .heavy)).foregroundStyle(Brand.text).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }.padding(14)
        }
        .frame(width: 152, height: 196)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// 팁 전체 화면 글
struct ChargeTipArticle: View {
    let tip: ChargeTip
    let close: () -> Void
    @EnvironmentObject var router: AppRouter

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    VStack(alignment: .leading, spacing: 0) {
                        Text(tip.lead).font(.pd(16)).foregroundStyle(Brand.text).lineSpacing(5)
                        ForEach(tip.sections.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(i + 1)").font(.pd(14, .heavy)).foregroundStyle(Brand.dark)
                                    .frame(width: 26, height: 26).background(Circle().fill(Brand.yellow))
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(tip.sections[i].0).font(.pd(17, .bold)).foregroundStyle(Brand.text)
                                    Text(tip.sections[i].1).font(.pd(15)).foregroundStyle(Color(hex: 0x4A5568)).lineSpacing(5)
                                }
                            }.padding(.top, 24)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text("🚗 이것만 기억하세요").font(.pd(16, .heavy)).foregroundStyle(Brand.text)
                            ForEach(tip.summary, id: \.self) { Text("✓  \($0)").font(.pd(15, .bold)).foregroundStyle(Brand.text) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(18).box(Color(hex: 0xFFF7D1), 16).padding(.top, 28)
                        Text("차종과 지역에 따라 실제 내용은 다를 수 있어요.").font(.pd(12)).foregroundStyle(Brand.muted).padding(.top, 14)
                    }
                    .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 24)
                }
            }
            VStack(spacing: 8) {
                if let label = tip.actionLabel, let action = tip.action {
                    YellowButton(title: label) {
                        close()
                        router.tab = action == .drive ? .drive : .benefits
                    }
                }
                Button(action: close) {
                    Text("닫기").font(.pd(16, .bold)).foregroundStyle(Brand.text)
                        .frame(maxWidth: .infinity).frame(height: 52).box(Color(hex: 0xEEF1F6), 14)
                }.buttonStyle(.plain)
            }
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
            .background(Color.white)
        }
        .background(Color.white.ignoresSafeArea())
    }

    private var header: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: tip.top), Color(hex: tip.bottom)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea(edges: .top)
            Image(tip.icon).resizable().scaledToFit().frame(width: 132, height: 132).rotationEffect(.degrees(-10))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 14).padding(.bottom, 10)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Button(action: close) {
                    Text("‹").font(.pd(34)).foregroundStyle(Brand.text).frame(width: 44, height: 44, alignment: .leading)
                }.accessibilityLabel("뒤로")
                Text(tip.tag).font(.pd(12, .bold)).foregroundStyle(Brand.text)
                    .padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(Color.white.opacity(0.75))).padding(.top, 14)
                Text(tip.headline).font(.pd(25, .heavy)).foregroundStyle(Brand.text).lineSpacing(3).padding(.top, 12)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 90)
                Text("읽는 데 \(tip.minutes)분").font(.pd(13, .bold)).foregroundStyle(Color(hex: 0x4A5568)).padding(.top, 10)
            }
            .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 26)
        }
    }
}
