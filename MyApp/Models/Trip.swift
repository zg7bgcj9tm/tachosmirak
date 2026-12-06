import Foundation

enum TripValidationError: Error, Equatable {
    case invalidDate
    case endBeforeStart
    case invalidRoute
}

/// Chybějící konec znamená rozpracovaný záznam, nikoli detekovaný pohyb.
struct Trip: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let startedAt: Date
    var endedAt: Date?
    var route: [RoutePoint]
    var isProvisionalEnd = false

    init(id: UUID = UUID(), startedAt: Date, endedAt: Date? = nil, route: [RoutePoint] = []) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.route = route
    }

    private enum CodingKeys: String, CodingKey {
        case id, startedAt, endedAt, route, isProvisionalEnd
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        startedAt = try values.decode(Date.self, forKey: .startedAt)
        endedAt = try values.decodeIfPresent(Date.self, forKey: .endedAt)
        // Archiv 0.0.2 ještě body trasy neobsahoval.
        route = try values.decodeIfPresent([RoutePoint].self, forKey: .route) ?? []
        isProvisionalEnd = try values.decodeIfPresent(Bool.self, forKey: .isProvisionalEnd) ?? false
    }

    var duration: TimeInterval? {
        endedAt.map { $0.timeIntervalSince(startedAt) }
    }

    func validate() throws {
        guard startedAt.timeIntervalSinceReferenceDate.isFinite,
              endedAt?.timeIntervalSinceReferenceDate.isFinite != false else {
            throw TripValidationError.invalidDate
        }
        if let endedAt, endedAt < startedAt {
            throw TripValidationError.endBeforeStart
        }
        if isProvisionalEnd && endedAt == nil { throw TripValidationError.invalidDate }
        var previous: Date?
        for point in route {
            guard point.isValid, point.timestamp >= startedAt,
                  endedAt.map({ point.timestamp <= $0 }) ?? true,
                  previous.map({ point.timestamp > $0 }) ?? true else {
                throw TripValidationError.invalidRoute
            }
            previous = point.timestamp
        }
    }
}
