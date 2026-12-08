import Foundation

enum LocalTripStoreError: Error, Equatable {
    case unsupportedSchema(Int)
    case duplicateTripID
    case invalidDirectory
    case unfinishedTripExists
}

struct TripArchive: Codable, Equatable, Sendable {
    var schemaVersion = 3
    var trips: [Trip] = []
    var settings = DetectionSettings()

    func validate() throws {
        guard (1...3).contains(schemaVersion) else {
            throw LocalTripStoreError.unsupportedSchema(schemaVersion)
        }
        try settings.validate()
        guard Set(trips.map(\.id)).count == trips.count else {
            throw LocalTripStoreError.duplicateTripID
        }
        for trip in trips {
            try trip.validate()
        }
    }
}

/// Jedna sdílená instance pro aplikaci serializuje čtení i změny.
/// Celý archiv je vhodný pro malý prototyp; záznam bodů trasy vyžaduje další návrh.
actor LocalTripStore {
    private let directory: URL
    private var archiveURL: URL {
        directory.appendingPathComponent("archive.json")
    }

    init(directory: URL) throws {
        guard directory.isFileURL else {
            throw LocalTripStoreError.invalidDirectory
        }
        self.directory = directory
    }

    static func applicationStore() throws -> LocalTripStore {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return try LocalTripStore(
            directory: support.appendingPathComponent("Tachosmirak", isDirectory: true)
        )
    }

    func load() throws -> TripArchive {
        let data: Data
        do {
            data = try Data(contentsOf: archiveURL)
        } catch CocoaError.fileReadNoSuchFile {
            return TripArchive()
        }
        // Poškozený či novější archiv se nesmí tiše nahradit prázdnou historií.
        var archive = try JSONDecoder().decode(TripArchive.self, from: data)
        try archive.validate()
        // Starý formát se mění až při úspěšném dalším zápisu.
        archive.schemaVersion = 3
        return archive
    }

    func saveTrip(_ trip: Trip) throws {
        try trip.validate()
        var archive = try load()
        if let index = archive.trips.firstIndex(where: { $0.id == trip.id }) {
            archive.trips[index] = trip
        } else {
            archive.trips.append(trip)
        }
        try write(archive)
    }

    /// Rozhodnutí i zápis proběhnou v jediné serializované operaci.
    /// Selhání zápisu ponechá původní předběžně ukončenou jízdu beze změny.
    func startAutomaticTrip(_ candidate: Trip, window: TimeInterval) throws -> TripArchive {
        try candidate.validate()
        var archive = try load()
        guard !archive.trips.contains(where: { $0.endedAt == nil }) else {
            throw LocalTripStoreError.unfinishedTripExists
        }
        let latestIndex = archive.trips.indices.max {
            archive.trips[$0].startedAt < archive.trips[$1].startedAt
        }
        if let index = latestIndex,
           let joined = TripContinuation.joined(previous: archive.trips[index], next: candidate, window: window) {
            archive.trips[index] = joined
        } else {
            archive.trips.append(candidate)
        }
        try write(archive)
        return archive
    }

    func deleteTrip(id: UUID) throws {
        var archive = try load()
        archive.trips.removeAll { $0.id == id }
        try write(archive)
    }

    func saveSettings(_ settings: DetectionSettings) throws {
        try settings.validate()
        var archive = try load()
        archive.settings = settings
        try write(archive)
    }

    private func write(_ archive: TripArchive) throws {
        try archive.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(archive)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Historie nemá být součástí cloudové zálohy aplikace.
        var localDirectory = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try localDirectory.setResourceValues(values)
        #if os(iOS)
        // Záznam pokračuje při zamčení po prvním odemčení zařízení.
        try data.write(to: archiveURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: archiveURL, options: .atomic)
        #endif
    }
}
