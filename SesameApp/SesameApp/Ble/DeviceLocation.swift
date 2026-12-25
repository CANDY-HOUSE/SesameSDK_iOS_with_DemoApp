import CoreLocation

/// One current location fix using existing permission; Biz decides when and where it is uploaded.
final class DeviceLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?
    private static var active: Set<DeviceLocation> = []

    @MainActor
    static func current() async -> [String: Any]? {
        let status = CLLocationManager().authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return nil }
        let request = DeviceLocation()
        active.insert(request)
        defer { active.remove(request) }
        // horizontalAccuracy 為負代表座標無效，整筆不回
        guard let location = await request.fetch(), location.horizontalAccuracy >= 0 else { return nil }
        var fix: [String: Any] = ["longitude": location.coordinate.longitude, "latitude": location.coordinate.latitude]
        if location.horizontalAccuracy > 0 { fix["accuracy"] = location.horizontalAccuracy }
        return fix
    }

    @MainActor
    private func fetch() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyBest
            manager.requestLocation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) { self.complete(nil) }
        }
    }

    private func complete(_ location: CLLocation?) {
        continuation?.resume(returning: location)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        complete(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        complete(nil)
    }
}
