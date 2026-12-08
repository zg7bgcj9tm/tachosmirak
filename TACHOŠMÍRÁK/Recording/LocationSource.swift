import CoreLocation
import Foundation

enum LocationPermission {
    case notDetermined, authorized, denied, restricted
}

@MainActor
protocol LocationSource: AnyObject {
    var permission: LocationPermission { get }
    var supportsBackgroundUpdates: Bool { get }
    var onPermissionChange: ((LocationPermission) -> Void)? { get set }
    var onPoints: (([RoutePoint]) -> Void)? { get set }
    var onUnavailable: (() -> Void)? { get set }
    func requestPermission()
    func setAutomaticMode(_ enabled: Bool)
    func start()
    func stop()
}

extension LocationSource {
    var supportsBackgroundUpdates: Bool { false }
    func setAutomaticMode(_ enabled: Bool) {}
}

@MainActor
final class CoreLocationSource: NSObject, LocationSource, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var onPermissionChange: ((LocationPermission) -> Void)?
    var onPoints: (([RoutePoint]) -> Void)?
    var onUnavailable: (() -> Void)?

    var permission: LocationPermission {
        switch manager.authorizationStatus {
        case .notDetermined: .notDetermined
        case .authorizedAlways, .authorizedWhenInUse: .authorized
        case .denied: .denied
        default: .restricted
        }
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 10
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func setAutomaticMode(_ enabled: Bool) {
        // Při pozorování nečinnosti potřebujeme aktualizace i bez změny vzdálenosti.
        manager.distanceFilter = enabled ? kCLDistanceFilterNone : 10
    }

    var supportsBackgroundUpdates: Bool {
        #if os(iOS)
        (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true
        #else
        false
        #endif
    }

    func start() {
        #if os(iOS)
        manager.allowsBackgroundLocationUpdates = supportsBackgroundUpdates
        manager.showsBackgroundLocationIndicator = true
        #endif
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        #if os(iOS)
        manager.allowsBackgroundLocationUpdates = false
        #endif
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onPermissionChange?(permission)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        onPoints?(locations.map {
            RoutePoint(
                latitude: $0.coordinate.latitude,
                longitude: $0.coordinate.longitude,
                timestamp: $0.timestamp,
                horizontalAccuracy: $0.horizontalAccuracy,
                speedMetersPerSecond: $0.speed >= 0 ? $0.speed : nil
            )
        })
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        // Ani locationUnknown, ani odebrání oprávnění nesmí ukončit jízdu.
        onUnavailable?()
    }
}
