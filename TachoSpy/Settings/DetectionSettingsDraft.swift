import Foundation

enum DetectionParameter: String, CaseIterable, Identifiable {
    case drivingSpeed, confirmation, stoppedSpeed, notificationDelay, provisionalEnd, mergeWindow

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .drivingSpeed: "Rychlost pro jízdu (km/h)"
        case .confirmation: "Potvrzení pohybu (s)"
        case .stoppedSpeed: "Rychlost pro zastavení (km/h)"
        case .notificationDelay: "Tiché upozornění po (s)"
        case .provisionalEnd: "Předběžný konec po (s)"
        case .mergeWindow: "Spojení jízd do (min)"
        }
    }

    var keyPath: WritableKeyPath<DetectionSettings, Double> {
        switch self {
        case .drivingSpeed: \.drivingSpeedKmh
        case .confirmation: \.movementConfirmationSeconds
        case .stoppedSpeed: \.stoppedSpeedKmh
        case .notificationDelay: \.stopNotificationSeconds
        case .provisionalEnd: \.provisionalEndSeconds
        case .mergeWindow: \.mergeWindowSeconds
        }
    }

    var multiplier: Double { self == .mergeWindow ? 60 : 1 }
}

struct DetectionSettingsDraft {
    var values: [DetectionParameter: String]

    init(settings: DetectionSettings) {
        values = Dictionary(uniqueKeysWithValues: DetectionParameter.allCases.map { field in
            let value = settings[keyPath: field.keyPath] / field.multiplier
            return (field, value.formatted(.number.locale(Locale(identifier: "cs_CZ"))
                .grouping(.never).precision(.fractionLength(0...12))))
        })
    }

    func validatedSettings(preserving current: DetectionSettings) throws -> DetectionSettings {
        var result = current
        for field in DetectionParameter.allCases {
            let text = (values[field] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            // Nepřijímáme částečně rozpoznaná čísla ani oddělovače tisíců.
            guard text.range(of: #"^[0-9]+([.,][0-9]+)?$"#, options: .regularExpression) != nil,
                  let number = Double(text.replacingOccurrences(of: ",", with: ".")),
                  number.isFinite else {
                throw SettingsInputError.invalidNumber(field)
            }
            result[keyPath: field.keyPath] = number * field.multiplier
        }
        try result.validate()
        return result
    }

    func validationMessage(preserving settings: DetectionSettings) -> LocalizedStringResource? {
        do {
            _ = try validatedSettings(preserving: settings)
            return nil
        } catch SettingsInputError.invalidNumber(let field) {
            return "Vyplň platné číslo v poli: \(String(localized: field.title)). Použij čárku nebo tečku."
        } catch DetectionSettingsError.invalidSpeed {
            return "Rychlost pro jízdu musí být vyšší než rychlost pro zastavení. Záporné hodnoty nejsou povolené."
        } catch DetectionSettingsError.invalidDuration {
            return "Všechny časové hodnoty musí být konečné a větší než nula."
        } catch {
            return "Upozornění musí předcházet předběžnému konci a okno spojení musí být delší než předběžný konec. Minuty se přepočítávají na sekundy."
        }
    }
}

enum SettingsInputError: Error {
    case invalidNumber(DetectionParameter)
}
