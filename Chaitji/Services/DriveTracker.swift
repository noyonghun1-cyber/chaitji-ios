import Foundation
import UIKit
import CoreLocation
import CoreMotion
import AVFoundation
import UserNotifications
import FirebaseAuth

/// 블루투스(또는 CarPlay)로 연결된 오디오 기기 = 내 차 후보
struct CarAudioPort: Identifiable, Hashable { let id: String; let name: String; let isCarPlay: Bool }

/// 주행 적립 (아이폰 방식). 등록한 내 차(블루투스)나 CarPlay 에 연결된 주행만 기록해요.
///   아이폰은 앱이 페어링된 블루투스 목록을 볼 수 없어서, 차에 연결된 상태에서 "지금 연결된 기기"를 골라 등록해요.
/// 아이폰은 블루투스 연결만으로 앱이 깨어나지 않아서, 주차한 곳을 벗어날 때(지오펜스)와
/// "중요 위치 변경" 때 깨어나 차 연결을 확인하고 기록을 시작해요. 늦게 깨어나면 움직임 기록으로 시작을 되살려요.
/// 연결이 끊기고 자동차가 아닌 상태(정지·걷기)가 3분 이어지면 주행 종료 → 서버(rewardsRecordTrip)에 기록 → 알림 → 앱에서 받기.
/// 규칙은 안드로이드 DriveTracker.kt 와 동일: 1km·5분 미만 제외, 22~08시 종료분은 08시에 알림, 20시간 뒤 1회 재알림.
@MainActor
final class DriveTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = DriveTracker()

    static let endDelay: TimeInterval = 3 * 60
    static let minMeters = 1000
    static let minSeconds = 5 * 60

    @Published private(set) var tracking = false
    @Published private(set) var currentMeters: Double = 0
    @Published var authStatus: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()
    private let motion = CMMotionActivityManager()
    private let defaults = UserDefaults(suiteName: "drive_tracker") ?? .standard
    private var last: CLLocation?
    /// 급가속/급감속 판단용 직전 위치 (속도 정확도가 좋은 것만)
    private var speedPrev: CLLocation?
    private var lastAccelAt = Date.distantPast
    private var lastBrakeAt = Date.distantPast
    private var notDrivingSince: Date?
    @Published private(set) var carName: String?
    @Published private(set) var carConnected = false
    private var carEndCheck: Timer?
    /// 주차한 곳을 벗어났을 때 차 연결을 잠깐 살펴보는 중이면 그 끝 시각
    private var probeUntil: Date?

    var isEnabled: Bool {
        get { defaults.object(forKey: "enabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "enabled"); newValue ? start() : stopAll() }
    }
    var hasAlways: Bool { authStatus == .authorizedAlways }
    /// 애플은 '항상 허용' 팝업을 앱당 한 번만 보여줘요. 이미 물어봤으면 설정 화면으로 안내해야 해요.
    var askedAlways: Bool {
        get { defaults.bool(forKey: "asked_always") }
        set { defaults.set(newValue, forKey: "asked_always") }
    }
    /// 이번에 항상 허용으로 바뀌었을 때 화면에 한 번 알려주기 위한 신호
    @Published var justGrantedAlways = false
    var ready: Bool { isEnabled && hasAlways && CMMotionActivityManager.isActivityAvailable() }

    override init() {
        super.init()
        authStatus = manager.authorizationStatus
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // 1초마다 위치: 급가속·급감속은 1초 사이 속도 변화로 셈 (주행 중에만 켜짐)
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        carName = defaults.string(forKey: "car_name")
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshAuth(); self?.checkCarRoute() }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.checkCarRoute() }
        }
    }

    /// 설정 앱에서 돌아왔을 때 다시 확인
    func refreshAuth() {
        let before = authStatus
        authStatus = manager.authorizationStatus
        if before != .authorizedAlways && authStatus == .authorizedAlways { justGrantedAlways = true }
        start()
    }

    /// 안내 팝업에서 '계속'을 눌렀을 때. 처음이면 애플 팝업, 이미 물어봤으면 false(→ 설정으로 안내)
    @discardableResult
    func requestAlwaysStep() -> Bool {
        switch manager.authorizationStatus {
        case .notDetermined: requestPermissions(); return true
        case .authorizedWhenInUse where !askedAlways: askedAlways = true; manager.requestAlwaysAuthorization(); return true
        case .authorizedAlways: return true
        default: return false
        }
    }

    /// 마이/혜택에서 '주행 적립 켜기' 누를 때: 사용 중 → 항상 허용 순서로 요청 (애플 정책상 2단계)
    func requestPermissions() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: askedAlways = true; manager.requestAlwaysAuthorization()
        default: break
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        motion.queryActivityStarting(from: Date().addingTimeInterval(-60), to: Date(), to: .main) { _, _ in }
    }

    /// 앱 시작 시 호출 (백그라운드 재실행 포함)
    func start() {
        guard ready else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startMonitoringSignificantLocationChanges()
        motion.startActivityUpdates(to: .main) { [weak self] a in
            guard let self, let a else { return }
            self.handle(activity: a)
        }
        retryPendingUpload()
        if defaults.string(forKey: "trip_id") != nil { resumeTrip() }
        checkCarRoute()
    }

    // MARK: 내 차 블루투스
    /// 지금 연결된 블루투스·CarPlay 오디오 기기
    static func connectedAudioPorts() -> [CarAudioPort] {
        let kinds: [AVAudioSession.Port] = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .carAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs
            .filter { kinds.contains($0.portType) }
            .map { CarAudioPort(id: $0.uid, name: $0.portName, isCarPlay: $0.portType == .carAudio) }
    }

    func registerCar(_ p: CarAudioPort) {
        defaults.set(p.id, forKey: "car_uid"); defaults.set(p.name, forKey: "car_name")
        carName = p.name
        if !isEnabled { isEnabled = true }
        checkCarRoute()
    }

    func unregisterCar() {
        defaults.removeObject(forKey: "car_uid"); defaults.removeObject(forKey: "car_name")
        carName = nil
        checkCarRoute()
    }

    /// 등록한 차(또는 CarPlay)에 연결되면 주행 시작, 끊기면 3분 뒤 종료 확인
    func checkCarRoute() {
        let ports = Self.connectedAudioPorts()
        let uid = defaults.string(forKey: "car_uid")
        let on = uid != nil ? ports.contains { $0.id == uid || $0.name == carName } : ports.contains { $0.isCarPlay }
        let was = carConnected
        carConnected = on
        guard isEnabled, hasAlways else { return }
        if on {
            carEndCheck?.invalidate(); carEndCheck = nil
            notDrivingSince = nil
            defaults.removeObject(forKey: "disconnected_at")
            if !tracking { beginTrip() }
        } else if was, tracking {
            let since = notDrivingSince ?? Date()
            notDrivingSince = since
            defaults.set(since.timeIntervalSince1970, forKey: "disconnected_at")
            carEndCheck?.invalidate()
            carEndCheck = Timer.scheduledTimer(withTimeInterval: Self.endDelay + 5, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.tracking, !self.carConnected, let end = self.notDrivingSince,
                          Date().timeIntervalSince(end) >= Self.endDelay else { return }
                    self.finishTrip()
                }
            }
        }
    }

    // MARK: 주차한 곳을 벗어나면 바로 깨우기
    private static let parkedId = "parked", parkedRadius = 150.0

    /// 주행이 끝난 곳(또는 멈춰 있는 곳)에 지오펜스를 둬요. 벗어나면 아이폰이 앱을 깨워 줘요.
    private func park(at l: CLLocation?) {
        guard hasAlways, isEnabled, let l, l.horizontalAccuracy >= 0, l.horizontalAccuracy <= 200,
              CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else { return }
        let r = CLCircularRegion(center: l.coordinate, radius: Self.parkedRadius, identifier: Self.parkedId)
        r.notifyOnEntry = false; r.notifyOnExit = true
        manager.startMonitoring(for: r)
        defaults.set([l.coordinate.latitude, l.coordinate.longitude], forKey: "parked_at")
    }

    private func unpark() {
        manager.monitoredRegions.filter { $0.identifier == Self.parkedId }.forEach(manager.stopMonitoring(for:))
    }

    nonisolated func locationManager(_ m: CLLocationManager, didExitRegion region: CLRegion) {
        guard region.identifier == "parked" else { return }
        Task { @MainActor in
            guard self.ready, !self.tracking else { return }
            // 시동 직후엔 블루투스가 조금 늦게 붙어서 2분 동안 위치를 받으며 확인해요. 차가 아니면(산책 등) 바로 꺼져요.
            self.probeUntil = Date().addingTimeInterval(120)
            self.manager.startUpdatingLocation()
            self.checkRecentActivity()
        }
    }

    /// 늦게 깨어난 주행: 움직임 기록에서 '자동차'가 시작된 때를 찾아 시작 시각을 되돌리고,
    /// 주차했던 곳에서 지금까지의 직선거리만큼 더해요 (실제 달린 거리보다 많아질 수 없어요).
    private func recoverStart(from fix: CLLocation) {
        guard !defaults.bool(forKey: "recovered") else { return }
        defaults.set(true, forKey: "recovered")
        guard let trip = defaults.string(forKey: "trip_id"), let p = defaults.array(forKey: "parked_at") as? [Double], p.count == 2 else { return }
        let begun = Date(timeIntervalSince1970: defaults.double(forKey: "started_at"))
        let floor = max(begun.addingTimeInterval(-20 * 60), Date(timeIntervalSince1970: defaults.double(forKey: "last_trip_end")))
        guard floor < begun else { return }
        let meters = fix.distance(from: CLLocation(latitude: p[0], longitude: p[1]))
        motion.queryActivityStarting(from: floor, to: begun, to: .main) { [weak self] list, _ in
            guard let self, let list, self.defaults.string(forKey: "trip_id") == trip else { return }
            // 지금 주행과 이어진 '자동차' 구간의 첫 시각 (걷기가 나오면 그 뒤부터)
            var start: Date?
            for a in list where a.confidence != .low {
                if a.walking || a.running || a.cycling { start = nil }
                else if a.automotive, start == nil { start = a.startDate }
            }
            guard let start, start >= floor, start < begun else { return }
            let seconds = begun.timeIntervalSince(start)
            guard seconds >= 20, meters >= 100, meters / seconds <= 110 / 3.6 else { return }
            self.defaults.set(start.timeIntervalSince1970, forKey: "started_at")
            self.currentMeters += meters
            self.defaults.set(self.currentMeters, forKey: "meters")
        }
    }

    private func stopAll() {
        unpark(); probeUntil = nil
        manager.stopMonitoringSignificantLocationChanges()
        manager.stopUpdatingLocation()
        motion.stopActivityUpdates()
        clearTrip()
    }

    // MARK: 시작 / 종료 판단
    private func handle(activity a: CMMotionActivity) {
        let driving = a.automotive && a.confidence != .low
        if driving {
            // 등록한 차(또는 CarPlay)에 연결된 주행만 기록 (버스·지하철·택시 적립 방지, 안드로이드와 같은 규칙)
            if !tracking {
                checkCarRoute()
                return
            }
            // 차 연결이 이미 끊겼으면 '자동차' 판정으로 종료 시각을 지우지 않아요 (내려서 버스로 갈아탄 경우)
            guard carConnected else {
                if let end = notDrivingSince, Date().timeIntervalSince(end) >= Self.endDelay { finishTrip() }
                return
            }
            notDrivingSince = nil
            defaults.removeObject(forKey: "disconnected_at")
        } else if tracking, !carConnected, a.stationary || a.walking || a.running || a.cycling {
            let since = notDrivingSince ?? Date()
            notDrivingSince = since
            defaults.set(since.timeIntervalSince1970, forKey: "disconnected_at")
            if Date().timeIntervalSince(since) >= Self.endDelay { finishTrip() }
        }
    }

    /// 백그라운드로 깨어났을 때 최근 활동을 다시 확인
    private func checkRecentActivity() {
        if !tracking { checkCarRoute() }
        guard CMMotionActivityManager.isActivityAvailable() else { return }
        motion.queryActivityStarting(from: Date().addingTimeInterval(-5 * 60), to: Date(), to: .main) { [weak self] list, _ in
            guard let self, let list else { return }
            list.forEach(self.handle(activity:))
            if self.tracking, let end = self.notDrivingSince, Date().timeIntervalSince(end) >= Self.endDelay { self.finishTrip() }
        }
    }

    private func beginTrip() {
        if defaults.string(forKey: "trip_id") == nil {
            defaults.set(Self.newTripId(), forKey: "trip_id")
            defaults.set(Date().timeIntervalSince1970, forKey: "started_at")
            defaults.set(0.0, forKey: "meters")
            defaults.set(0, forKey: "harsh_accel"); defaults.set(0, forKey: "harsh_brake")
            retryPendingUpload()
        }
        probeUntil = nil
        unpark()
        resumeTrip()
    }

    private func resumeTrip() {
        tracking = true
        currentMeters = defaults.double(forKey: "meters")
        manager.startUpdatingLocation()
    }

    private func finishTrip() {
        manager.stopUpdatingLocation()
        tracking = false
        guard let tripId = defaults.string(forKey: "trip_id") else { return clearTrip() }
        let startedAt = Date(timeIntervalSince1970: defaults.double(forKey: "started_at"))
        let endTs = defaults.double(forKey: "disconnected_at")
        let endedAt = endTs > 0 ? Date(timeIntervalSince1970: endTs) : Date()
        let meters = Int(defaults.double(forKey: "meters").rounded())
        let seconds = Int(endedAt.timeIntervalSince(startedAt))
        let transit = Self.looksLikeTransit(meters: meters, stopsTotal: defaults.integer(forKey: "stops_total"),
                                            stopsShort: defaults.integer(forKey: "stops_short"))
        let accel = defaults.integer(forKey: "harsh_accel"), brake = defaults.integer(forKey: "harsh_brake")
        park(at: last ?? manager.location)
        defaults.set(endedAt.timeIntervalSince1970, forKey: "last_trip_end")
        clearTrip()
        guard meters >= Self.minMeters, seconds >= Self.minSeconds, !transit else { return }
        addLocalMeters(meters, endedAt: endedAt)
        upload(tripId: tripId, meters: meters, seconds: seconds, startedAt: startedAt, endedAt: endedAt,
               harshAccel: accel, harshBrake: brake)
    }

    /// ② 대중교통(버스·지하철) 같은 정차 패턴: 30초 안팎의 짧은 정차가 자주·규칙적으로 반복.
    /// 신호 대기는 보통 1분 넘게 서니까, 짧은 정차가 대부분(70%↑)이고 1km마다 1번 이상일 때만 걸러요 (느슨한 기준).
    static func looksLikeTransit(meters: Int, stopsTotal: Int, stopsShort: Int) -> Bool {
        guard stopsShort >= 6, stopsTotal > 0 else { return false }
        let km = max(0.1, Double(meters) / 1000)
        return Double(stopsShort) / Double(stopsTotal) >= 0.7 && Double(stopsShort) / km >= 1.0
    }

    private func clearTrip() {
        ["trip_id", "started_at", "meters", "disconnected_at", "stops_total", "stops_short", "harsh_accel", "harsh_brake", "recovered"]
            .forEach(defaults.removeObject(forKey:))
        last = nil; speedPrev = nil; notDrivingSince = nil; currentMeters = 0; tracking = false
    }

    // MARK: 위치
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            PushCenter.shared.checkSteps()
            if !self.tracking {
                self.checkRecentActivity()
                if self.tracking { return }
                if let until = self.probeUntil, Date() >= until {
                    self.probeUntil = nil
                    self.manager.stopUpdatingLocation()
                    self.park(at: locations.last)      // 차가 아니었으면 지금 있는 곳에 다시 걸어 둬요
                } else if self.probeUntil == nil, !self.manager.monitoredRegions.contains(where: { $0.identifier == Self.parkedId }) {
                    self.park(at: locations.last)      // 처음 켰을 때
                }
                return
            }
            for fix in locations {
                guard fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= 50 else { continue }
                self.detectHarsh(fix)
                guard let prev = self.last else { self.last = fix; self.recoverStart(from: fix); continue }
                let meters = fix.distance(from: prev)
                let seconds = max(1, fix.timestamp.timeIntervalSince(prev.timestamp))
                // ① GPS가 2분 넘게 끊겼다가 500m 넘게 떨어진 곳에서 다시 잡히면 (지하철·터널 순간이동) 그 구간은 버림
                if seconds > 120 && meters > 500 { self.last = fix; continue }
                // ③ 시속 150km 넘는 구간 (KTX 등) 은 버림
                if meters / seconds > 150 / 3.6 { self.last = fix; continue }
                // 서 있을 때 GPS 흔들림은 주행 거리가 아님
                if fix.speed >= 0, fix.speed < 0.5, meters < 15 { continue }
                // 1초마다 오니까 짧은 이동은 5m가 모일 때까지 기다렸다가 더함
                guard meters >= 5 else { continue }
                // ② 정차 기록: 거의 안 움직인 채 15초~5분 있다가 다시 출발하면 한 번 선 것으로 셈
                if meters / seconds < 1, (15...300).contains(seconds) {
                    self.defaults.set(self.defaults.integer(forKey: "stops_total") + 1, forKey: "stops_total")
                    if seconds <= 50 { self.defaults.set(self.defaults.integer(forKey: "stops_short") + 1, forKey: "stops_short") }
                }
                self.currentMeters += meters
                self.defaults.set(self.currentMeters, forKey: "meters")
                self.last = fix
            }
            self.checkRecentActivity()
        }
    }

    /// 급가속: 시속 10km 이상에서 1초에 10km/h 이상 빨라짐 · 급감속: 1초에 10km/h 이상 느려짐 (GPS 속도 기준).
    /// 0.8~2.5초 간격의 정확한 위치만 쓰고, 같은 종류는 3초에 한 번까지만 셈 (안드로이드와 같은 기준)
    private func detectHarsh(_ fix: CLLocation) {
        let good = fix.speed >= 0 && fix.horizontalAccuracy <= 20 && (fix.speedAccuracy < 0 || fix.speedAccuracy <= 2)
        guard good else { speedPrev = nil; return }
        defer { speedPrev = fix }
        guard let prev = speedPrev else { return }
        let dt = fix.timestamp.timeIntervalSince(prev.timestamp)
        guard dt >= 0.8, dt <= 2.5 else { return }
        let v1 = prev.speed * 3.6, v2 = fix.speed * 3.6
        guard v1 <= 200, v2 <= 200, max(v1, v2) >= 10 else { return }
        let change = (v2 - v1) / dt
        if change >= 10, fix.timestamp.timeIntervalSince(lastAccelAt) > 3 {
            lastAccelAt = fix.timestamp
            defaults.set(defaults.integer(forKey: "harsh_accel") + 1, forKey: "harsh_accel")
        } else if change <= -10, fix.timestamp.timeIntervalSince(lastBrakeAt) > 3 {
            lastBrakeAt = fix.timestamp
            defaults.set(defaults.integer(forKey: "harsh_brake") + 1, forKey: "harsh_brake")
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        Task { @MainActor in
            let before = self.authStatus
            self.authStatus = m.authorizationStatus
            if before != .authorizedAlways && m.authorizationStatus == .authorizedAlways && before != .notDetermined { self.justGrantedAlways = true }
            if m.authorizationStatus == .authorizedWhenInUse && !self.askedAlways { self.askedAlways = true; m.requestAlwaysAuthorization() }
            self.start()
        }
    }

    // MARK: 서버 기록 (재시도 1건 보관)
    func upload(tripId: String, meters: Int, seconds: Int, startedAt: Date, endedAt: Date, harshAccel: Int = 0, harshBrake: Int = 0) {
        guard Auth.auth().currentUser != nil else { return }
        Task {
            do {
                let r = try await RewardsAPI().recordTrip(id: tripId, meters: meters, seconds: seconds, startedAt: startedAt, endedAt: endedAt,
                                                     harshAccel: harshAccel, harshBrake: harshBrake)
                defaults.removeObject(forKey: "pending_upload")
                let points = (r["points"] as? NSNumber)?.int64Value ?? 0
                Self.scheduleNotifications(tripId: tripId, meters: meters, points: points, endedAt: endedAt)
            } catch let e as RewardsError where e.message.contains("서버에 연결") {
                defaults.set([tripId, "\(meters)", "\(seconds)", "\(startedAt.timeIntervalSince1970)", "\(endedAt.timeIntervalSince1970)", "\(harshAccel)", "\(harshBrake)"],
                             forKey: "pending_upload")
            } catch {
                defaults.removeObject(forKey: "pending_upload")   // 규칙 거절은 재시도 안 함
            }
        }
    }

    private func retryPendingUpload() {
        guard let p = defaults.stringArray(forKey: "pending_upload"), p.count == 5 || p.count == 7,
              let m = Int(p[1]), let s = Int(p[2]), let a = Double(p[3]), let b = Double(p[4]) else { return }
        upload(tripId: p[0], meters: m, seconds: s, startedAt: Date(timeIntervalSince1970: a), endedAt: Date(timeIntervalSince1970: b),
               harshAccel: p.count == 7 ? Int(p[5]) ?? 0 : 0, harshBrake: p.count == 7 ? Int(p[6]) ?? 0 : 0)
    }

    static func newTripId() -> String { "trip-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(20).lowercased() }

    // MARK: 알림 ("🚗 XXkm 주행 완료! XXP 받으러 가기" + 20시간 뒤 재알림, 22~08시는 08시로)
    static func notifyTime(_ date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let hour = cal.component(.hour, from: date)
        if (8..<22).contains(hour) { return date }
        let base = hour >= 22 ? cal.date(byAdding: .day, value: 1, to: date)! : date
        return cal.date(bySettingHour: 8, minute: 0, second: 0, of: base)!
    }

    static func scheduleNotifications(tripId: String, meters: Int, points: Int64, endedAt: Date) {
        guard points > 0 else { return }
        var km = String(format: "%.1f", Double(meters) / 1000)
        if km.hasSuffix(".0") { km.removeLast(2) }
        schedule(id: tripId, at: notifyTime(Date()), title: "🚗 \(km)km 주행 완료! \(points)P 받으러 가기", body: "24시간 안에 받아야 사라지지 않아요.")
        schedule(id: tripId + "-reminder", at: notifyTime(endedAt.addingTimeInterval(20 * 3600)),
                 title: "주행 포인트 \(points)P가 곧 사라져요", body: "\(km)km 주행 포인트를 지금 받아 가세요.")
    }

    private static func schedule(id: String, at: Date, title: String, body: String) {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body; c.sound = .default
        c.userInfo = ["openTrips": true]
        let delay = max(1, at.timeIntervalSinceNow)
        let req = UNNotificationRequest(identifier: id, content: c,
                                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false))
        UNUserNotificationCenter.current().add(req)
    }

    /// 받기 완료한 주행은 재알림 취소
    static func markClaimed(_ tripId: String) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: [tripId, tripId + "-reminder"])
        c.removeDeliveredNotifications(withIdentifiers: [tripId, tripId + "-reminder"])
    }

    // MARK: 이번 주 주행 거리 (혜택 탭 막대그래프, 이 폰 기준)
    private static func dayKey(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "'km_'yyyyMMdd"; f.timeZone = TimeZone(identifier: "Asia/Seoul"); return f.string(from: d)
    }

    func addLocalMeters(_ meters: Int, endedAt: Date) {
        let k = Self.dayKey(endedAt)
        defaults.set(defaults.integer(forKey: k) + meters, forKey: k)
    }

    func weekMeters(todayServerMeters: Int) -> [DayBar] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let now = Date()
        let shift = (cal.component(.weekday, from: now) + 5) % 7
        let monday = cal.date(byAdding: .day, value: -shift, to: now)!
        let today = Self.dayKey(now)
        return ["월", "화", "수", "목", "금", "토", "일"].enumerated().map { i, name in
            let k = Self.dayKey(cal.date(byAdding: .day, value: i, to: monday)!)
            let local = defaults.integer(forKey: k)
            return DayBar(label: name, meters: k == today ? max(local, todayServerMeters) : local, isToday: k == today)
        }
    }
}

struct DayBar: Hashable { let label: String; let meters: Int; let isToday: Bool }
