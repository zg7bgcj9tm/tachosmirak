import Foundation
import CoreMotion

enum MotionPermission {
    case notDetermined, authorized, denied, restricted, unavailable
}

@MainActor
protocol MotionSource: AnyObject {
    var permission: MotionPermission { get }
    var onEvidence: ((MotionEvidence?) -> Void)? { get set }
    var onPermissionChange: ((MotionPermission) -> Void)? { get set }
    func start()
    func stop()
}

@MainActor
final class CoreMotionSource: MotionSource {
    var onEvidence: ((MotionEvidence?) -> Void)?
    var onPermissionChange: ((MotionPermission) -> Void)?
    private var isRunning = false
    private var generation = 0

    #if os(iOS)
    private let manager = CMMotionActivityManager()
    #endif

    var permission: MotionPermission {
        #if os(iOS)
        guard CMMotionActivityManager.isActivityAvailable() else { return .unavailable }
        switch CMMotionActivityManager.authorizationStatus() {
        case .notDetermined: return .notDetermined
        case .authorized: return .authorized
        case .denied: return .denied
        case .restricted: return .restricted
        @unknown default: return .unavailable
        }
        #else
        return .unavailable
        #endif
    }

    func start() {
        guard !isRunning else { return }
        guard permission == .authorized || permission == .notDetermined else {
            onPermissionChange?(permission)
            onEvidence?(nil)
            return
        }
        #if os(iOS)
        isRunning = true
        generation += 1
        let session = generation
        manager.startActivityUpdates(to: .main) { [weak self] activity in
            // Callback přichází na hlavní frontu; hodnoty převedeme před actor hopem.
            let kind: MotionKind
            if let activity, activity.confidence != .low, !activity.unknown {
                if activity.walking || activity.running || activity.cycling {
                    kind = .other
                } else if activity.stationary {
                    kind = .stationary
                } else if activity.automotive {
                    kind = .automotive
                } else {
                    kind = .unknown
                }
            } else {
                kind = .unknown
            }
            let receivedAt = Date()
            Task { @MainActor [weak self] in
                guard let self, self.isRunning, self.generation == session else { return }
                self.onPermissionChange?(self.permission)
                self.onEvidence?(MotionEvidence(kind: kind, receivedAt: receivedAt))
            }
        }
        #endif
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        generation += 1
        #if os(iOS)
        manager.stopActivityUpdates()
        #endif
        onEvidence?(nil)
    }
}
