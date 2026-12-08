import Foundation
import Observation

@MainActor
@Observable
final class RecordingController {
    private(set) var permission: LocationPermission
    private(set) var motionPermission: MotionPermission
    private(set) var automaticEnabled = false
    private(set) var stopReminderVisible = false
    private(set) var activeTrip: Trip?
    private(set) var completedTrips: [Trip] = []
    var lastCompletedTrip: Trip? { completedTrips.first }
    var completedCount: Int { completedTrips.count }
    private(set) var settings = DetectionSettings()
    private(set) var notificationIssue: LocalizedStringResource?
    private(set) var settingsIssue: LocalizedStringResource?
    private(set) var isLoaded = false
    private(set) var isBusy = false
    private(set) var wantsRecording = false
    private(set) var isForeground = true
    private(set) var locationUnavailable = false
    private(set) var storageFailed = false
    private(set) var problem: LocalizedStringResource?

    @ObservationIgnored private var store: LocalTripStore?
    @ObservationIgnored private let source: any LocationSource
    @ObservationIgnored private let motionSource: any MotionSource
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let notifications: any StopNotificationService
    @ObservationIgnored private var segmentGeneration = 0
    @ObservationIgnored private var lastPointGeneration: Int?
    @ObservationIgnored private var operation: Task<Void, Never>?
    @ObservationIgnored private var detector: DrivingDetector?
    @ObservationIgnored private var motionEvidence: MotionEvidence?
    @ObservationIgnored private var detectionGeneration = 0
    @ObservationIgnored private var locationSessionStarted = false
    @ObservationIgnored private var lastLocationDelivery: Date?

    init(
        store: LocalTripStore? = nil,
        source: (any LocationSource)? = nil,
        motionSource: (any MotionSource)? = nil,
        notifications: (any StopNotificationService)? = nil,
        now: @escaping () -> Date = { Date() }
    ) {
        let locationSource = source ?? CoreLocationSource()
        let activitySource = motionSource ?? CoreMotionSource()
        self.store = store
        self.source = locationSource
        self.motionSource = activitySource
        self.now = now
        self.notifications = notifications ?? LocalStopNotificationService()
        permission = locationSource.permission
        motionPermission = activitySource.permission
        locationSource.onPermissionChange = { [weak self] permission in
            guard let self else { return }
            self.permission = permission
            self.segmentGeneration += 1
            self.resetDetection()
            self.updateSensors()
        }
        locationSource.onPoints = { [weak self] points in self?.receive(points) }
        locationSource.onUnavailable = { [weak self] in
            self?.locationUnavailable = true
            self?.segmentGeneration += 1
            self?.resetDetection()
            self?.motionEvidence = nil
            self?.motionSource.stop()
            self?.updateSensors()
        }
        activitySource.onEvidence = { [weak self] evidence in
            guard let self else { return }
            if self.motionEvidence?.kind != evidence?.kind { self.resetDetection() }
            self.motionEvidence = evidence
        }
        activitySource.onPermissionChange = { [weak self] permission in
            guard let self else { return }
            self.motionPermission = permission
            if permission != .authorized {
                self.motionEvidence = nil
                self.resetDetection()
            }
            if permission == .denied || permission == .restricted || permission == .unavailable {
                self.disableAutomatic()
            }
        }
    }

    var canStart: Bool {
        isLoaded && !isBusy && !storageFailed && activeTrip == nil
            && permission == .authorized && isForeground
    }

    var canEnableAutomatic: Bool {
        canStart && !automaticEnabled
            && (motionPermission == .authorized || motionPermission == .notDetermined)
    }

    var canResume: Bool {
        guard let trip = activeTrip else { return false }
        return !isBusy && !storageFailed && !wantsRecording && trip.endedAt == nil
            && trip.route.count < RouteFilter.maximumPoints
            && permission == .authorized && isForeground
    }

    var status: LocalizedStringResource {
        if !isLoaded { return "Načítání deníku" }
        guard let trip = activeTrip else {
            if automaticEnabled {
                if !canObserve { return "Detekce čeká na návrat do aplikace nebo oprávnění" }
                if permission != .authorized { return "Detekce čeká na oprávnění k poloze" }
                if motionEvidence == nil || motionEvidence?.kind == .unknown {
                    return "Detekce čeká na rozpoznání pohybu"
                }
                if locationUnavailable { return "Detekce čeká na použitelnou polohu" }
                return "Automatická detekce zapnuta"
            }
            return "Připraveno k ručnímu záznamu"
        }
        if trip.endedAt != nil { return "Ukončená jízda čeká na uložení" }
        if trip.route.count >= RouteFilter.maximumPoints { return "Dosažen limit testovacího záznamu" }
        if storageFailed { return "Záznam pozastaven – chyba ukládání" }
        if !wantsRecording { return "Nalezena rozpracovaná jízda" }
        if !canObserve { return "Záznam čeká na návrat do aplikace nebo oprávnění" }
        if permission != .authorized { return "Záznam čeká na oprávnění k poloze" }
        if locationUnavailable { return "Poloha není dostupná – jízda zůstává otevřená" }
        return automaticEnabled ? "Automatický záznam je zapnutý" : "Ruční záznam je zapnutý"
    }

    func requestPermission() {
        source.requestPermission()
    }

    func enableAutomatic() {
        motionPermission = motionSource.permission
        guard canEnableAutomatic, detector != nil else { return }
        automaticEnabled = true
        resetDetection()
        problem = nil
        updateSensors()
    }

    func disableAutomatic() {
        automaticEnabled = false
        resetDetection()
        motionEvidence = nil
        motionSource.stop()
        source.setAutomaticMode(false)
        updateSensors()
    }

    private func resetDetection() {
        detectionGeneration += 1
        detector?.resetEvidence()
        stopReminderVisible = false
        notifications.cancel()
    }

    func load() {
        guard !isLoaded, !isBusy else { return }
        isBusy = true
        enqueue { [self] in
            defer { isBusy = false }
            do {
                if store == nil { store = try LocalTripStore.applicationStore() }
                guard let store else { return }
                let archive = try await store.load()
                let unfinished = archive.trips.filter { $0.endedAt == nil }
                guard unfinished.count <= 1 else {
                    problem = "Deník obsahuje více rozpracovaných jízd. Záznam nelze bezpečně spustit."
                    return
                }
                settings = archive.settings
                detector = try DrivingDetector(settings: archive.settings)
                activeTrip = unfinished.first
                let completed = archive.trips.filter { $0.endedAt != nil }
                completedTrips = completed.sorted { $0.startedAt > $1.startedAt }
                isLoaded = true
                storageFailed = false
                problem = nil
            } catch {
                problem = "Deník se nepodařilo načíst. Původní data zůstala zachována."
                storageFailed = true
            }
        }
    }

    var canChangeNotifications: Bool { canChangeSettings }

    var canChangeSettings: Bool {
        isLoaded && !isBusy && !storageFailed && isForeground
            && activeTrip == nil && !automaticEnabled
    }

    func saveDetectionSettings(_ proposed: DetectionSettings, completion: @escaping (Bool) -> Void) {
        guard canChangeSettings else {
            settingsIssue = "Nastavení lze uložit pouze bez rozpracované jízdy a při vypnuté detekci."
            completion(false)
            return
        }
        var updated = proposed
        // Formulář prahů nesmí obejít samostatnou žádost o oprávnění k oznámením.
        updated.stopNotificationEnabled = settings.stopNotificationEnabled
        do {
            try updated.validate()
        } catch {
            settingsIssue = "Nastavení není platné. Zkontroluj rychlosti a pořadí časových prahů."
            completion(false)
            return
        }
        settingsIssue = nil
        isBusy = true
        enqueue { [self] in
            defer { isBusy = false }
            do {
                try await persistSettings(updated)
                completion(true)
            } catch {
                settingsIssue = "Nastavení se nepodařilo uložit. Původní hodnoty zůstaly platné. Zkus uložení znovu."
                completion(false)
            }
        }
    }

    private func persistSettings(_ updated: DetectionSettings) async throws {
        guard let store else { throw CocoaError(.fileNoSuchFile) }
        let updatedDetector = try DrivingDetector(settings: updated)
        try await store.saveSettings(updated)
        settings = updated
        detector = updatedDetector
        resetDetection()
    }

    func setStopNotificationsEnabled(_ enabled: Bool) {
        guard canChangeNotifications else { return }
        isBusy = true
        enqueue { [self] in
            defer { isBusy = false }
            do {
                if enabled, try await !notifications.requestPermission() {
                    notificationIssue = "Oznámení nejsou povolena. Povol je v Nastavení → Oznámení → Tachošmírák."
                    return
                }
                var updated = settings
                updated.stopNotificationEnabled = enabled
                try await persistSettings(updated)
                notificationIssue = nil
            } catch {
                notificationIssue = "Nastavení oznámení se nepodařilo uložit nebo povolit. Záznam jízd zůstává dostupný."
            }
        }
    }

    func start() {
        guard canStart else { return }
        disableAutomatic()
        isBusy = true
        enqueue { [self] in
            defer { isBusy = false }
            await beginTrip(Trip(startedAt: now()))
        }
    }

    private func beginTrip(_ candidate: Trip, automatic: Bool = false) async {
        guard let store else { return }
        do {
            let trip: Trip
            if automatic {
                let archive = try await store.startAutomaticTrip(
                    candidate, window: detector?.settings.mergeWindowSeconds ?? 900
                )
                guard let opened = archive.trips.first(where: { $0.endedAt == nil }) else { return }
                trip = opened
                let completed = archive.trips.filter { $0.endedAt != nil }
                completedTrips = completed.sorted { $0.startedAt > $1.startedAt }
            } else {
                try await store.saveTrip(candidate)
                trip = candidate
            }
            activeTrip = trip
            wantsRecording = true
            segmentGeneration += 1
            lastPointGeneration = trip.route.isEmpty ? nil : segmentGeneration
            locationUnavailable = false
            problem = nil
            updateSensors()
        } catch {
            disableAutomatic()
            problem = "Jízdu se nepodařilo založit. Zkus to znovu před vyjetím."
        }
    }

    func resume() {
        guard canResume else { return }
        disableAutomatic()
        wantsRecording = true
        segmentGeneration += 1
        locationUnavailable = false
        updateSensors()
    }

    func finish() {
        guard activeTrip != nil, !isBusy else { return }
        disableAutomatic()
        isBusy = true
        wantsRecording = false
        source.stop()
        enqueue { [self] in
            defer { isBusy = false }
            await endTrip(at: now(), provisional: false)
        }
    }

    private func endTrip(at date: Date, provisional: Bool) async {
        guard var trip = activeTrip else { return }
        wantsRecording = false
        trip.endedAt = max(date, trip.route.last?.timestamp ?? trip.startedAt)
        trip.isProvisionalEnd = provisional
        activeTrip = trip
        await persistActiveTrip()
        resetDetection()
        updateSensors()
    }

    func retrySave() {
        guard activeTrip != nil, storageFailed, !isBusy else { return }
        isBusy = true
        enqueue { [self] in
            defer { isBusy = false }
            await persistActiveTrip()
        }
    }

    func setForeground(_ foreground: Bool) {
        guard isForeground != foreground else { return }
        isForeground = foreground
        segmentGeneration += 1
        resetDetection()
        // Po návratu potřebujeme nový aktuální stav Core Motion, nikoli stav před uspáním.
        motionEvidence = nil
        motionSource.stop()
        motionPermission = motionSource.permission
        updateSensors()
    }

    private var canObserve: Bool {
        permission == .authorized && !storageFailed
            && (isForeground || (locationSessionStarted && source.supportsBackgroundUpdates))
    }

    private func updateSensors() {
        if automaticEnabled && canObserve {
            motionSource.start()
        } else {
            motionSource.stop()
        }
        source.setAutomaticMode(automaticEnabled)
        if (wantsRecording || automaticEnabled) && canObserve {
            locationSessionStarted = true
            source.start()
        } else {
            locationSessionStarted = false
            source.stop()
        }
    }

    private func receive(_ points: [RoutePoint]) {
        guard (wantsRecording || automaticEnabled), canObserve else { return }
        let delivery = now()
        if automaticEnabled, let previous = lastLocationDelivery,
           delivery.timeIntervalSince(previous) > 30 {
            // Po možné suspendaci nesmí dřívější Motion stav potvrdit zastavení.
            resetDetection()
            motionEvidence = nil
            motionSource.stop()
            motionSource.start()
        }
        lastLocationDelivery = delivery
        motionPermission = motionSource.permission
        if automaticEnabled && (motionPermission == .denied || motionPermission == .restricted || motionPermission == .unavailable) {
            disableAutomatic()
        }
        let receivedGeneration = segmentGeneration
        let receivedDetectionGeneration = detectionGeneration
        let evidence = motionPermission == .authorized ? motionEvidence : nil
        enqueue { [self] in
            guard !storageFailed else { return }
            for var point in points.sorted(by: { $0.timestamp < $1.timestamp }) {
                var event: DrivingEvent?
                if automaticEnabled && canObserve && !isBusy
                    && receivedDetectionGeneration == detectionGeneration {
                    event = detector?.observe(point, motion: evidence, now: now(), isRecording: activeTrip != nil)
                    if stopReminderVisible && detector?.hasStopReminder != true {
                        stopReminderVisible = false
                        notifications.cancel()
                    }
                }
                if case let .start(startedAt, route) = event, activeTrip == nil {
                    isBusy = true
                    await beginTrip(Trip(startedAt: startedAt, route: route), automatic: true)
                    isBusy = false
                }
                guard var trip = activeTrip, trip.endedAt == nil else { continue }
                if RouteFilter.accepted(point, for: trip, now: now()) {
                    point.startsNewSegment = lastPointGeneration != receivedGeneration || (trip.route.last.map {
                        point.timestamp.timeIntervalSince($0.timestamp) > 30
                    } ?? true)
                    trip.route.append(point)
                    lastPointGeneration = receivedGeneration
                    activeTrip = trip
                    locationUnavailable = false
                    await persistActiveTrip()
                }
                guard !storageFailed else { return }
                if trip.route.count >= RouteFilter.maximumPoints {
                    wantsRecording = false
                    disableAutomatic()
                    source.stop()
                    return
                }
                // Vypnutí režimu během zápisu musí zrušit čekající automatické rozhodnutí.
                guard automaticEnabled && receivedDetectionGeneration == detectionGeneration else { continue }
                switch event {
                case .provisionalEnd(let date):
                    isBusy = true
                    await endTrip(at: date, provisional: true)
                    isBusy = false
                case .stopReminder:
                    stopReminderVisible = true
                    if !isForeground && settings.stopNotificationEnabled {
                        do {
                            try await notifications.sendStopReminder()
                        } catch {
                            notificationIssue = "Tiché upozornění se nepodařilo doručit. Zkontroluj oprávnění k oznámením; záznam pokračuje."
                        }
                    }
                default:
                    break
                }
            }
        }
    }

    private func persistActiveTrip() async {
        guard let trip = activeTrip, let store else { return }
        do {
            try await store.saveTrip(trip)
            storageFailed = false
            problem = nil
            if trip.endedAt != nil {
                completedTrips.removeAll { $0.id == trip.id }
                completedTrips.append(trip)
                completedTrips.sort { $0.startedAt > $1.startedAt }
                activeTrip = nil
            }
        } catch {
            storageFailed = true
            wantsRecording = false
            segmentGeneration += 1
            disableAutomatic()
            source.stop()
            problem = "Poslední změny se nepodařilo uložit. Záznam je pozastaven; po zastavení zkus uložení znovu."
        }
    }

    private func enqueue(_ action: @escaping @MainActor () async -> Void) {
        let previous = operation
        operation = Task {
            await previous?.value
            await action()
        }
    }

    func waitForPendingOperations() async {
        await operation?.value
    }
}
