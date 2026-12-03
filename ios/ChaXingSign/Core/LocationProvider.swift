import Foundation
import CoreLocation

final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = LocationProvider()

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<SignLocation?, Never>?
    private var waitingAuthorization = false

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestLocation() async -> SignLocation? {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted { return nil }

        return await withCheckedContinuation { continuation in
            if self.continuation != nil {
                continuation.resume(returning: nil)
                return
            }
            self.continuation = continuation
            if status == .notDetermined {
                waitingAuthorization = true
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
                self?.finish(nil)
            }
        }
    }

    private func finish(_ location: CLLocation?) {
        guard let continuation = self.continuation else { return }
        self.continuation = nil
        waitingAuthorization = false
        guard let location else {
            continuation.resume(returning: nil)
            return
        }
        CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
            let address = self.format(placemarks?.first) ?? "当前位置"
            continuation.resume(
                returning: SignLocation(
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    address: address
                )
            )
        }
    }

    private func format(_ placemark: CLPlacemark?) -> String? {
        guard let placemark else { return nil }
        let parts = [
            placemark.name,
            placemark.locality,
            placemark.subLocality,
            placemark.thoroughfare,
            placemark.subThoroughfare,
        ].compactMap { $0 }.filter { !$0.isEmpty }
        let text = parts.joined(separator: "")
        return text.isEmpty ? nil : text
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard waitingAuthorization else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            waitingAuthorization = false
            manager.requestLocation()
        case .denied, .restricted:
            finish(nil)
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
    }
}
