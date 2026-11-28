import Foundation
import MapKit
import Observation

struct PlannerCommute: Identifiable {
    var id: String
    var destination: String
    var start: Date
    var end: Date
    var bufferMinutes: Int
    var attribution = "Apple Maps estimate"
}
@MainActor @Observable final class PlannerTravelService {
    var routes: [PlannerCommute] = []
    var message = "Enable travel estimates and set a starting address in Daily Routine."
    var loading = false
    private var requestID = UUID()

    func refresh(items: [BriefingItem], preferences: PlannerPreferences) async {
        let token=UUID(); requestID=token
        routes = []; loading=false
        guard preferences.travelEnabled else { message = "Travel estimates are off."; return }
        guard !preferences.travelOrigin.trimmingCharacters(in:.whitespaces).isEmpty else {
            message = "Set a starting address to estimate travel."; return
        }
        let located = items.filter { !$0.isAllDay && $0.date != nil && $0.end != nil && !$0.detail.isEmpty }
            .sorted { $0.date! < $1.date! }
        guard let first = located.first, let last = located.last else {
            message = "No destination is available for this day's events."; return
        }
        loading = true
        defer { if requestID == token { loading = false } }
        do {
            let home = try await search(preferences.travelOrigin)
            var trips: [PlannerCommute] = []
            var origin = home
            for item in located {
                try Task.checkCancellation()
                let destination = try await search(item.detail)
                let arrival = item.date!.addingTimeInterval(-Double(preferences.arrivalBuffer * 60))
                let seconds = try await duration(from:origin,to:destination,mode:preferences.travelMode,arrival:arrival)
                trips.append(.init(id:item.id + ".outbound",destination:item.title,
                    start:arrival.addingTimeInterval(-seconds),end:arrival,bufferMinutes:preferences.arrivalBuffer))
                origin = destination
            }
            let departure = last.end!
            let seconds = try await duration(from:origin,to:home,mode:preferences.travelMode,departure:departure)
            trips.append(.init(id:last.id + ".return",destination:"Return",start:departure,
                               end:departure.addingTimeInterval(seconds),bufferMinutes:0))
            try Task.checkCancellation()
            guard requestID == token else { return }
            routes = trips
            let overlaps=trips.contains { trip in items.contains { item in
                guard let start=item.date,let end=item.end else { return false }
                return start < trip.end && end > trip.start
            } }
            message = "Route estimates from Apple Maps. Conditions can change; buffers are separate."
            if overlaps { message += " A route overlaps a commitment; review departure times before travelling." }
            if first.date! < Date() { message += " These are estimates for the selected schedule, not recorded trips." }
        } catch is CancellationError { }
        catch { guard requestID == token, !Task.isCancelled else { return }; message = "Route unavailable. " + error.localizedDescription }
    }
    private func search(_ text: String) async throws -> MKMapItem {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        let response = try await MKLocalSearch(request:request).start()
        guard let item=response.mapItems.first else { throw ProviderError.unavailable("Address not found.") }
        return item
    }
    private func duration(from:MKMapItem,to:MKMapItem,mode:String,arrival:Date? = nil,departure:Date? = nil) async throws -> TimeInterval {
        let request=MKDirections.Request()
        request.source=from; request.destination=to
        request.transportType=mode == "walking" ? .walking : mode == "transit" ? .transit : .automobile
        request.arrivalDate=arrival; request.departureDate=departure
        let response=try await MKDirections(request:request).calculate()
        guard let route=response.routes.first else { throw ProviderError.unavailable("No supported route.") }
        return max(60,(route.expectedTravelTime/60).rounded()*60)
    }
}
