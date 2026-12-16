import CoreLocation
import CoreMotion
import Observation
import LoungeKit

/// Follows the walker so the blue dot and the minutes left update as they move.
///
/// GPS inside terminals is often off by 20–50 m, so each fix is snapped to the route. When fixes
/// are poor, steps counted by the motion chip push the dot forward along the route instead.
@MainActor
@Observable
final class WalkTracker: NSObject, CLLocationManagerDelegate {
    private(set) var fix: CLLocation?
    /// Floor from CLLocation (0 = ground), only where the airport supports it.
    private(set) var floor: Int?
    private(set) var progress: RouteProgress?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()
    private let pedometer = CMPedometer()
    private var tracker: RouteTracker?
    private var metersAtLastGoodFix = 0.0
    private var pedometerMetersAtLastGoodFix = 0.0
    private var pedometerMeters = 0.0

    /// A fix worse than this (meters) is not trusted on its own indoors.
    private let goodAccuracy = 25.0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .otherNavigation
        authorization = manager.authorizationStatus
    }

    func start(route: Route?) {
        tracker = route.flatMap(RouteTracker.init(route:))
        progress = nil
        metersAtLastGoodFix = 0
        pedometerMetersAtLastGoodFix = 0
        pedometerMeters = 0
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.startUpdatingLocation()
        if CMPedometer.isDistanceAvailable() {
            pedometer.startUpdates(from: .now) { [weak self] data, _ in
                guard let meters = data?.distance?.doubleValue else { return }
                Task { @MainActor in self?.onSteps(meters) }
            }
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
        pedometer.stopUpdates()
    }

    var minutesLeft: Double? {
        guard let tracker, let progress else { return nil }
        return tracker.minutesLeft(progress)
    }

    /// The step being walked, for the directions banner.
    var currentStep: RouteStep? {
        guard let tracker else { return nil }
        let i = progress?.stepIndex ?? 0
        return tracker.route.steps.indices.contains(i) ? tracker.route.steps[i] : nil
    }

    private func onFix(_ loc: CLLocation) {
        fix = loc
        floor = loc.floor?.level
        guard let tracker, loc.horizontalAccuracy >= 0 else { return }
        let p = tracker.progress(at: Coordinate(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude))
        if loc.horizontalAccuracy <= goodAccuracy || progress == nil {
            progress = p
            metersAtLastGoodFix = p.metersDone
            pedometerMetersAtLastGoodFix = pedometerMeters
        }
    }

    private func onSteps(_ meters: Double) {
        pedometerMeters = meters
        // Only dead-reckon when GPS has gone quiet or bad.
        guard let tracker, let p = progress else { return }
        if let f = fix, f.horizontalAccuracy <= goodAccuracy, f.timestamp.timeIntervalSinceNow > -10 { return }
        let along = min(p.metersTotal, metersAtLastGoodFix + (pedometerMeters - pedometerMetersAtLastGoodFix))
        progress = tracker.progress(alongMeters: along)
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in self.onFix(last) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorization = status }
    }
}
