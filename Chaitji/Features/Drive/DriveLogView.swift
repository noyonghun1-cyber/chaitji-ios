import SwiftUI

/// 주행기록 탭 — 안드로이드 차있지 DriveLogScreen 과 같은 구성
/// 다크 헤더(이번 주 km + 7일 막대) → 이번 달 요약 카드 → 운전 등급표 → 최근 주행 30개 (받을 수 있는 주행은 받기 버튼)
struct DriveLogView: View {
    @EnvironmentObject var session: SessionStore
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var store = RewardsStore.shared
    @ObservedObject private var drive = DriveTracker.shared
    @State private var trips: [TripLog]?
    @State private var error: String?
    @State private var loading = false

    private static let seoul = TimeZone(identifier: "Asia/Seoul")!
    private static func formatter(_ f: String) -> DateFormatter {
        let d = DateFormatter(); d.locale = Locale(identifier: "ko_KR"); d.timeZone = seoul; d.dateFormat = f; return d
    }
    private static let dayFormat = formatter("M.d (E)")
    private static let timeFormat = formatter("HH:mm")
    private static let monthFormat = formatter("yyyyMM")

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                summary.padding(.horizontal, 16).padding(.top, -36)
                VStack(alignment: .leading, spacing: 0) {
                    gradeCard.padding(.top, 18)
                    Text("최근 주행").font(.pd(19, .heavy)).foregroundStyle(Brand.text).padding(.leading, 4).padding(.top, 22).padding(.bottom, 10)
                    list
                    Text("1km 이상, 5분 이상 달린 주행만 기록돼요. 주행이 끝나고 24시간 안에 받지 않은 포인트는 사라져요.")
                        .font(.pd(12)).foregroundStyle(Brand.muted).lineSpacing(3).padding(.horizontal, 4).padding(.top, 14)
                }
                .padding(.horizontal, 16).padding(.bottom, 28)
            }
        }
        .background { VStack(spacing: 0) { Brand.dark.frame(height: 300); Brand.page }.ignoresSafeArea() }
        .refreshable { await reload() }
        .task(id: "\(session.user?.uid ?? "")-\(router.tab == .drive)") { if router.tab == .drive { await reload() } }
        .onChange(of: store.tripPopup == nil) { closed in if closed && router.tab == .drive { Task { await reload() } } }
    }

    private func reload() async {
        guard session.isLoggedIn else { trips = nil; error = nil; return }
        guard !loading else { return }
        loading = true; defer { loading = false }
        if !store.loaded { await store.load() }
        do { trips = try await RewardsAPI().listTrips(); error = nil }
        catch { if trips == nil { self.error = error.localizedDescription } }
    }

    // MARK: 다크 헤더
    private var header: some View {
        let week = drive.weekMeters(todayServerMeters: store.account.driveMetersToday)
        let total = Double(week.reduce(0) { $0 + $1.meters }) / 1000
        let maxM = max(1, week.map(\.meters).max() ?? 1)
        let chip: String = drive.tracking ? "🔵 주행 기록 중"
            : drive.carConnected ? "🚗 \(drive.carName ?? "내 차") · 연결됨"
            : drive.carName != nil ? "🚗 \(drive.carName ?? "내 차") · 대기"
            : drive.ready ? "🔵 주행 적립 켜짐" : "내 차 연결하기 ›"
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("주행기록").font(.pd(24, .heavy)).foregroundStyle(.white)
                Spacer()
                Button { Task { await reload() } } label: {
                    Text("새로고침").font(.pd(13, .bold)).foregroundStyle(Color(hex: 0x9AA3AF)).padding(10)
                }
            }
            HStack {
                Text("이번 주 주행").font(.pd(14)).foregroundStyle(Color(hex: 0x9AA3AF))
                Spacer()
                Button { connectCar() } label: { Text(chip).font(.pd(13, .bold)).foregroundStyle(Brand.yellow) }
            }.padding(.top, 14)
            (Text(String(format: "%.1f", total)).font(.pd(38, .heavy)).foregroundColor(.white)
             + Text(" km").font(.pd(19, .heavy)).foregroundColor(.white))
                .padding(.top, 6)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(week, id: \.self) { d in
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        Text(d.meters > 0 ? String(format: "%.0f", Double(d.meters) / 1000) : "")
                            .font(.pd(11, .bold)).foregroundStyle(Color(hex: 0x9AA3AF))
                        RoundedRectangle(cornerRadius: 6)
                            .fill(d.isToday ? Brand.yellow : Color(hex: 0x2E3746))
                            .frame(width: 18, height: d.meters > 0 ? max(6, CGFloat(d.meters) / CGFloat(maxM) * 56) : 4)
                        Text(d.label).font(.pd(12, d.isToday ? .bold : .regular))
                            .foregroundStyle(d.isToday ? Brand.yellow : Color(hex: 0x9AA3AF)).padding(.top, 2)
                    }.frame(maxWidth: .infinity)
                }
            }.frame(height: 96).padding(.top, 16)
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 54)
        .background(Brand.dark)
    }

    private func connectCar() {
        guard session.requireLogin() else { return }
        if !drive.isEnabled { drive.isEnabled = true }
        if !drive.hasAlways { router.showLocationGuide = true } else { router.showCarConnect = true }
    }

    // MARK: 이번 달 요약
    private var summary: some View {
        let thisMonth = Self.monthFormat.string(from: Date())
        let rows = (trips ?? []).filter { Self.monthFormat.string(from: $0.endedAt) == thisMonth }
        let km = Double(rows.reduce(0) { $0 + $1.distanceMeters }) / 1000
        let points = rows.filter { $0.status == "claimed" }.reduce(Int64(0)) { $0 + $1.claimedPoints }
        let scores = rows.compactMap(\.score)
        let avg = scores.isEmpty ? "-" : "\(scores.reduce(0, +) / scores.count)점"
        return HStack(spacing: 0) {
            stat("이번 달 주행", "\(rows.count)회")
            divider
            stat("총 거리", String(format: "%.1fkm", km))
            divider
            stat("받은 포인트", points.pointText)
            divider
            stat("평균 점수", avg)
        }
        .padding(.horizontal, 8).padding(.vertical, 16)
        .box(.white, 20)
        .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
    }

    private var divider: some View { Rectangle().fill(Brand.line).frame(width: 1, height: 34) }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.pd(12)).foregroundStyle(Brand.muted)
            Text(value).font(.pd(17, .heavy)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }

    // MARK: 운전 등급표
    private var gradeCard: some View {
        let rows: [(String, String, String)] = [
            ("1등급", "0~3회 · 95~100점", "100%"),
            ("2등급", "4~8회 · 85~94점", "75%"),
            ("3등급", "9~16회 · 70~84점", "50%"),
            ("4등급", "17회 이상 · 0~69점", "25%"),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            Text("운전 등급별 적립").font(.pd(16, .heavy)).foregroundStyle(Brand.text)
            Text("22km마다 급가속·급감속 횟수로 등급이 정해져요. 부드럽게 달릴수록 포인트가 많아요.")
                .font(.pd(13)).foregroundStyle(Brand.muted).lineSpacing(3).padding(.top, 6).padding(.bottom, 6)
            ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                HStack(spacing: 12) {
                    GradeChip(grade: i + 1, text: r.0, size: 13)
                    Text(r.1).font(.pd(14)).foregroundStyle(Brand.text)
                    Spacer()
                    Text(r.2).font(.pd(14, .heavy)).foregroundStyle(Brand.text)
                }.padding(.vertical, 9)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).box(.white, 20)
    }

    // MARK: 최근 주행
    @ViewBuilder private var list: some View {
        if !session.isLoggedIn {
            note("로그인하면 주행기록을 볼 수 있어요", "로그인하기") { session.showLogin = true }
        } else if let trips {
            if trips.isEmpty {
                let noCar = drive.carName == nil && !drive.ready
                note(noCar ? "아직 주행 기록이 없어요\n내 차를 연결하면 달린 만큼 포인트가 쌓여요"
                           : "아직 주행 기록이 없어요\n1km 이상 달려 보세요",
                     noCar ? "내 차 연결하기" : nil) { connectCar() }
            } else {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(trips.enumerated()), id: \.element.id) { i, t in
                        let day = Self.dayFormat.string(from: t.endedAt)
                        if i == 0 || Self.dayFormat.string(from: trips[i - 1].endedAt) != day {
                            Text(day).font(.pd(13, .bold)).foregroundStyle(Brand.muted).padding(.leading, 4).padding(.top, i == 0 ? 0 : 6)
                        }
                        row(t)
                    }
                }
            }
        } else if let error {
            note(error, "다시 시도") { Task { await reload() } }
        } else {
            note("주행기록을 불러오는 중…", nil) {}
        }
    }

    private func row(_ t: TripLog) -> some View {
        let minutes = max(1, t.durationSec / 60)
        let start = t.startedAt.map { Self.timeFormat.string(from: $0) + " – " } ?? ""
        let harsh = (t.harshAccel != nil || t.harshBrake != nil) ? " · 급가속 \(t.harshAccel ?? 0) · 급감속 \(t.harshBrake ?? 0)" : ""
        return HStack(spacing: 12) {
            Emo("car", 28).frame(width: 46, height: 46).box(Brand.softYellow, 14)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(String(format: "%.1fkm", t.km)).font(.pd(17, .heavy)).foregroundStyle(Brand.text)
                    if (1...4).contains(t.grade) { GradeChip(grade: t.grade, text: "\(t.grade)등급", size: 11) }
                }
                Text("\(start)\(Self.timeFormat.string(from: t.endedAt)) · \(minutes)분\(harsh)")
                    .font(.pd(12)).foregroundStyle(Brand.muted).lineLimit(2)
            }
            Spacer(minLength: 6)
            trailing(t)
        }
        .padding(.leading, 16).padding(.trailing, 14).padding(.vertical, 14)
        .box(.white, 18)
    }

    @ViewBuilder private func trailing(_ t: TripLog) -> some View {
        if t.status == "pending" && t.expiresAt > Date() && t.points > 0 {
            PillButton(title: "\(t.points)P 받기", active: true) {
                let p = store.account.pendingTrips.first { $0.id == t.id } ?? t.pending
                withAnimation { store.tripPopup = p }
            }
        } else if t.status == "claimed" {
            VStack(alignment: .trailing, spacing: 2) {
                Text("+\(t.claimedPoints.formatted())P").font(.pd(15, .heavy)).foregroundStyle(Color(hex: 0x1F6FEB))
                if t.doubled { Text("광고 2배").font(.pd(11, .bold)).foregroundStyle(Color(hex: 0x1F6FEB)) }
            }
        } else if t.status == "capped" {
            Text("오늘 한도\n도달").font(.pd(12, .bold)).foregroundStyle(Brand.muted).multilineTextAlignment(.trailing)
        } else {
            Text("\(t.points)P\n기한 지남").font(.pd(12, .bold)).foregroundStyle(Brand.muted).multilineTextAlignment(.trailing)
        }
    }

    private func note(_ message: String, _ button: String?, _ action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Emo("car", 64)
            Text(message).font(.pd(14, .bold)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3)
            if let button { PillButton(title: button, active: true, action: action).padding(.top, 4) }
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        .box(.white, 18)
    }
}

/// 운전 등급 색 칩 (1 초록 · 2 파랑 · 3 주황 · 4 빨강)
struct GradeChip: View {
    let grade: Int
    let text: String
    var size: CGFloat = 13
    private var colors: (UInt32, UInt32) {
        switch grade { case 1: (0x1E9E55, 0xE6F7EC); case 2: (0x2F6DF6, 0xE8F0FF); case 3: (0xE07A00, 0xFFF1DE); default: (0xE5384B, 0xFFE9EC) }
    }
    var body: some View {
        Text(text).font(.pd(size, .heavy)).foregroundStyle(Color(hex: colors.0))
            .padding(.horizontal, size > 12 ? 9 : 6).padding(.vertical, size > 12 ? 4 : 2)
            .background(RoundedRectangle(cornerRadius: size > 12 ? 8 : 6).fill(Color(hex: colors.1)))
    }
}
