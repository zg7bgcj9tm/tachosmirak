import SwiftUI
import MapKit

struct TripHistoryView: View {
    let recorder: RecordingController

    var body: some View {
        List {
            if recorder.completedTrips.isEmpty {
                ContentUnavailableView("Zatím žádné uložené jízdy", systemImage: "car",
                                       description: Text("Po ukončení jízdy se zde objeví její přehled."))
            } else {
                ForEach(recorder.completedTrips) { trip in
                    NavigationLink {
                        StoredTripDetailView(recorder: recorder, tripID: trip.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(trip.startedAt, format: .dateTime.day().month().year().hour().minute())
                                .font(.headline)
                            Text(trip.isProvisionalEnd ? "Předběžně ukončená" : "Ukončená")
                                .font(.subheadline)
                            Text("Uložených bodů: \(trip.route.count)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Uložené jízdy")
    }
}

private struct StoredTripDetailView: View {
    let recorder: RecordingController
    let tripID: UUID

    var body: some View {
        if let trip = recorder.completedTrips.first(where: { $0.id == tripID }) {
            TripDetailView(trip: trip)
        } else {
            ContentUnavailableView("Jízda znovu pokračuje", systemImage: "car",
                                   description: Text("Po dalším ukončení bude přehled opět dostupný."))
        }
    }
}

struct TripDetailView: View {
    let trip: Trip
    @State private var summary: RouteSummary?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(trip.isProvisionalEnd ? "Předběžně ukončená jízda" : "Ukončená jízda")
                    .font(.title2.bold())
                Text("Začátek: \(trip.startedAt, format: .dateTime.day().month().year().hour().minute())")
                if let end = trip.endedAt {
                    Text("Konec: \(end, format: .dateTime.day().month().year().hour().minute())")
                }
                if let duration = trip.duration {
                    Text("Doba záznamu: \(duration / 60, format: .number.precision(.fractionLength(1))) min")
                    Text("Doba zahrnuje i zastavení a případné přestávky mezi spojenými jízdami.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if trip.isProvisionalEnd {
                    Text("Při splnění časových a polohových podmínek může navázat další automatická jízda.")
                        .font(.footnote)
                }
                if let summary {
                    RouteOverview(summary: summary)
                } else {
                    ProgressView("Příprava trasy…")
                }
                Text("Uložených bodů: \(trip.route.count)")
                Text("Přehled prohlížej až po zaparkování.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Detail jízdy")
        .task(id: trip.id) { summary = RouteSummary(points: trip.route) }
    }
}

private struct RouteOverview: View {
    let summary: RouteSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if summary.segments.isEmpty {
                ContentUnavailableView("Trasa nebyla zachycena", systemImage: "map",
                                       description: Text("Jízda neobsahuje použitelné body GPS."))
            } else {
                Map(initialPosition: .automatic) {
                    ForEach(summary.segments) { segment in
                        if segment.points.count > 1 {
                            MapPolyline(coordinates: segment.coordinates)
                                .stroke(.blue, lineWidth: 4)
                        } else if let coordinate = segment.coordinates.first {
                            Marker("Samostatný bod", coordinate: coordinate)
                        }
                    }
                    if let first = summary.segments.first?.coordinates.first {
                        Marker("První bod", coordinate: first).tint(.green)
                    }
                    if let last = summary.segments.last?.coordinates.last {
                        Marker("Poslední bod", coordinate: last).tint(.orange)
                    }
                }
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityLabel("Mapa uložených úseků trasy")
                if summary.hasMeasuredDistance {
                    Text("Zachycená vzdálenost: \(summary.distanceMeters / 1000, format: .number.precision(.fractionLength(2))) km")
                } else {
                    Text("Z dostupných bodů nelze určit vzdálenost.")
                }
                Text("Úseků: \(summary.segments.count). Mezery nejsou propojené. Vzdálenost je odhad z GPS, ne údaj tachometru.")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("Mapový podklad poskytuje Apple Maps a může vyžadovat internet. Historii jízd aplikace na server neodesílá.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview("Trasa s mezerou – pouze ukázka") {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let coordinates: [(Double, Double)] = [
        (50.080, 14.410), (50.081, 14.412), (50.082, 14.414),
        (50.087, 14.425), (50.088, 14.427)
    ]
    let points = coordinates.enumerated().map { index, coordinate in
        var point = RoutePoint(latitude: coordinate.0, longitude: coordinate.1,
                               timestamp: start.addingTimeInterval(Double(index * 10)),
                               horizontalAccuracy: 5, speedMetersPerSecond: nil)
        point.startsNewSegment = index == 0 || index == 3
        return point
    }
    NavigationStack {
        TripDetailView(trip: Trip(startedAt: start, endedAt: start.addingTimeInterval(60), route: points))
    }
    .environment(\.locale, Locale(identifier: "cs_CZ"))
}
