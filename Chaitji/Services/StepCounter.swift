import CoreMotion
import Foundation

/// 오늘(한국 날짜) 걸음 수. 아이폰은 CMPedometer 가 자정부터의 걸음을 직접 알려줘서
/// 안드로이드처럼 누적·흔들기 필터를 따로 둘 필요가 없어요 (애플이 이미 걸음만 셉니다).
@MainActor
final class StepCounter: ObservableObject {
    static let shared = StepCounter()
    @Published var todaySteps = 0
    @Published var authorized = CMPedometer.authorizationStatus() == .authorized
    private let pedometer = CMPedometer()
    private static let maxDaily = 100_000

    var isAvailable: Bool { CMPedometer.isStepCountingAvailable() }

    private var startOfDay: Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return cal.startOfDay(for: Date())
    }

    func start() {
        guard isAvailable else { return }
        let from = startOfDay
        pedometer.queryPedometerData(from: from, to: Date()) { [weak self] data, _ in
            Task { @MainActor in self?.apply(data) }
        }
        pedometer.startUpdates(from: from) { [weak self] data, _ in
            Task { @MainActor in self?.apply(data) }
        }
    }

    func stop() { pedometer.stopUpdates() }

    private func apply(_ data: CMPedometerData?) {
        authorized = CMPedometer.authorizationStatus() == .authorized
        guard let n = data?.numberOfSteps.intValue else { return }
        todaySteps = min(n, Self.maxDaily)
    }
}
