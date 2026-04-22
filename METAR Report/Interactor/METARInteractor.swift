//
//  METARInteractor.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Combine
import Foundation
import SwiftUI

// MARK: - Interactor Protocol
//
// ARCHITECTURAL NOTE: The protocol defines the Interactor's public contract.
// The View is generic over this protocol, which enables:
//   1. Swapping in a MockMETARInteractor for SwiftUI previews
//   2. Swapping in a MockMETARInteractor for unit tests
//   3. Multiple implementations (e.g., a "demo mode" interactor)
//
// The protocol inherits from ObservableObject so SwiftUI can use it with
// @StateObject. In the full MVVMI framework, it would also inherit from
// ViewLifecycleObserver to get onAppear/onDisappear/task hooks.

protocol METARInteractable: ObservableObject {
    /// Fetches METAR data for the airport code currently in the ViewModel.
    /// The Interactor reads the airport code from the ViewModel, fetches data,
    /// formats it, and writes the result back to the ViewModel.
    func fetchMETAR(viewModel: METARViewModel) async

    /// Called when the user types in the search field.
    /// The Interactor handles formatting (uppercasing) before updating the ViewModel.
    func updateAirportCode(_ code: String, viewModel: METARViewModel) async
}

// MARK: - Interactor Implementation
//
// ARCHITECTURAL ROLE: The Interactor is the "brain" of the feature. It owns
// ALL business logic: networking, data transformation, formatting, validation,
// error handling, and analytics.
//
// KEY RULES (from MVVMI guide):
//   1. NEVER mark the Interactor as @MainActor. It runs business logic OFF
//      the main thread. This is the single most important MVVMI rule.
//   2. No logic in init — only assign dependencies.
//   3. Use setter methods to update the ViewModel (compile-time thread safety).
//   4. All formatting and transformation happens HERE, not in the View or ViewModel.
//
// WHY NOT @MainActor?
//   Network calls, JSON parsing, string formatting — all of this work should
//   happen on a background thread. If we marked this @MainActor, every
//   operation would block the main thread, causing UI jank and dropped frames.
//   By keeping the Interactor non-isolated, `async` methods automatically run
//   on Swift's cooperative thread pool (background threads).
//
// DATA FLOW:
//   User taps "Fetch" → View calls interactor.fetchMETAR(viewModel:)
//     → Interactor calls service.fetchMETAR() (network, background thread)
//     → Interactor formats data into METARDisplayModel (background thread)
//     → Interactor calls viewModel.setMetarDisplay() (auto-dispatched to main)
//     → SwiftUI re-renders the View

// NOTE: In a production MVVMI app, the Interactor uses the framework's
// TaskAwareInteractor base class which handles ObservableObject conformance.
// For this standalone app, we keep the class non-isolated (no @MainActor).
// The network call runs off the main thread, and ViewModel setters are
// called without `await` since SwiftUI infers main-actor context.
final class METARInteractor: METARInteractable, ObservableObject {

    // Explicitly provide the ObservableObject publisher to satisfy
    // the protocol requirement under Swift's concurrency model.
    let objectWillChange = ObservableObjectPublisher()

    // MARK: - Dependencies
    //
    // Dependencies are injected via init, not created internally.
    // This is Dependency Injection — it makes the class testable because
    // tests can pass in mocks. The Interactor doesn't know or care whether
    // it's talking to a real API or a mock.

    private let metarService: METARServiceProtocol

    // MARK: - Init
    //
    // MVVMI RULE: No logic in init. Only assign dependencies.
    // No data fetching, no subscriptions, no side effects.
    // Those belong in onAppear or explicit action methods.

    init(metarService: METARServiceProtocol) {
        self.metarService = metarService
    }

    // MARK: - Actions

    func fetchMETAR(viewModel: METARViewModel) async {
        // Read the airport code(s) from the ViewModel.
        // Supports comma-separated codes like "KMCI,KJFK,EGLL".
        //
        // NOTE ON `await`: In a production MVVMI app, the Interactor runs on a
        // background thread (non-isolated) and uses `await` to hop to @MainActor
        // when calling ViewModel setters. However, in this standalone app, Swift 6
        // infers @MainActor on this class because it conforms to ObservableObject
        // (required for @StateObject). Since both the Interactor and ViewModel
        // share the same actor, no actor hop is needed and `await` is unnecessary.
        let airportCodes = viewModel.airportCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        // Validate input. This is business logic — it belongs in the Interactor,
        // not in the View (where you might be tempted to put it in a button action).
        guard !airportCodes.isEmpty else {
            viewModel.setErrorMessage("Please enter an airport code (e.g., KMCI).")
            return
        }

        // Clear the input field after starting the fetch.
        // This provides clear feedback that the request was submitted.
        viewModel.setAirportCode("")

        // Clear previous results and show loading state.
        viewModel.setErrorMessage(nil)
        viewModel.setMetarDisplays([])
        viewModel.setIsLoading(true)

        do {
            // Network call — the API natively supports comma-separated IDs,
            // so "KMCI,KJFK" returns both stations in a single request.
            let metarDataArray = try await metarService.fetchMETAR(for: airportCodes)

            // Check if we got any data back.
            // The API returns an empty array for invalid airport codes.
            guard !metarDataArray.isEmpty else {
                viewModel.setErrorMessage("No METAR data found for \(airportCodes). Check the airport code(s) and try again.")
                viewModel.setIsLoading(false)
                return
            }

            // Transform ALL API models into display models.
            // The .map runs the formatting for each station — all done here
            // in the Interactor, keeping the View's body trivially simple.
            let displayModels = metarDataArray.map { formatMETARForDisplay($0) }

            // Update the ViewModel with the formatted display models.
            viewModel.setMetarDisplays(displayModels)

        } catch {
            // Error handling is business logic — it belongs here, not in the View.
            viewModel.setErrorMessage("Failed to fetch METAR: \(error.localizedDescription)")
        }

        viewModel.setIsLoading(false)
    }

    func updateAirportCode(_ code: String, viewModel: METARViewModel) async {
        // Uppercase the airport code as the user types.
        // This is formatting logic — it belongs in the Interactor, not in
        // the ViewModel setter (which must only assign, never transform).
        let uppercased = code.uppercased()
        viewModel.setAirportCode(uppercased)
    }

    // MARK: - Private Formatting
    //
    // All display formatting is centralized here. The View never computes
    // formatted strings — it just renders what the ViewModel provides.
    //
    // WHY?
    //   SwiftUI's `body` is called on the main thread every time state changes.
    //   If you put formatting logic in `body`, it runs repeatedly and can
    //   cause jank. By pre-formatting here (on a background thread), the View
    //   body is a simple, fast render pass.

    private func formatMETARForDisplay(_ data: METARData) -> METARDisplayModel {
        METARDisplayModel(
            icaoId: data.icaoId,
            stationName: data.name ?? "Unknown Station",
            rawMETAR: data.rawOb ?? "Raw METAR unavailable",
            temperature: formatTemperature(data.temp),
            dewPoint: formatTemperature(data.dewp),
            wind: formatWind(direction: data.wdir, speed: data.wspd, gust: data.wgst),
            visibility: formatVisibility(data.visib),
            altimeter: formatAltimeter(data.altim),
            flightCategory: data.fltCat ?? "Unknown",
            cloudCover: formatClouds(cover: data.cover, layers: data.clouds),
            metarType: data.metarType ?? "METAR",
            observationTime: formatObservationTime(data.reportTime),
            coordinates: formatCoordinates(lat: data.lat, lon: data.lon)
        )
    }

    // MARK: - Individual Formatters
    //
    // Each formatter is a small, pure function that takes raw data and returns
    // a display string. Pure functions are trivially testable — pass in a value,
    // assert the output. No mocks, no setup, no side effects.

    private func formatTemperature(_ temp: Double?) -> String {
        guard let temp else { return "--" }
        // Show both Celsius and Fahrenheit for US pilots
        let fahrenheit = (temp * 9.0 / 5.0) + 32.0
        return String(format: "%.1f\u{00B0}C / %.1f\u{00B0}F", temp, fahrenheit)
    }

    private func formatWind(direction: Int?, speed: Int?, gust: Int?) -> String {
        guard let direction, let speed else { return "Calm / Variable" }

        var windString = "\(String(format: "%03d", direction))\u{00B0} at \(speed) kts"

        // Gusts are only reported when significantly above sustained speed
        if let gust {
            windString += ", gusting \(gust) kts"
        }

        return windString
    }

    private func formatVisibility(_ visibility: StringOrNumber?) -> String {
        guard let visibility else { return "--" }
        return "\(visibility.displayValue) SM"
    }

    private func formatAltimeter(_ altim: Double?) -> String {
        guard let altim else { return "--" }
        // Convert hPa to inches of mercury (inHg) for US pilots
        let inHg = altim * 0.02953
        return String(format: "%.2f inHg (%.1f hPa)", inHg, altim)
    }

    private func formatClouds(cover: String?, layers: [CloudLayer]?) -> String {
        // If there are detailed cloud layers, format each one
        if let layers, !layers.isEmpty {
            return layers.map { layer in
                let coverStr = layer.cover ?? "UNK"
                if let base = layer.base {
                    // Cloud bases are in hundreds of feet AGL
                    return "\(coverStr) at \(base * 100) ft"
                }
                return coverStr
            }.joined(separator: ", ")
        }

        // Fall back to the simple cover string
        return expandCloudCover(cover)
    }

    /// Expands abbreviated cloud cover codes to human-readable descriptions.
    /// Pilots know these abbreviations, but we include the full text for
    /// non-pilots who might use the app.
    private func expandCloudCover(_ cover: String?) -> String {
        switch cover {
        case "CLR": return "Clear (CLR)"
        case "FEW": return "Few (FEW)"
        case "SCT": return "Scattered (SCT)"
        case "BKN": return "Broken (BKN)"
        case "OVC": return "Overcast (OVC)"
        default: return cover ?? "Unknown"
        }
    }

    private func formatObservationTime(_ reportTime: String?) -> String {
        guard let reportTime else { return "Unknown" }

        // Parse the ISO 8601 date from the API
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let date = formatter.date(from: reportTime) else {
            // Fall back: try without fractional seconds
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: reportTime) else {
                return reportTime // Return raw string if parsing fails
            }
            return formatDate(date)
        }

        return formatDate(date)
    }

    private func formatDate(_ date: Date) -> String {
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        displayFormatter.timeStyle = .short
        displayFormatter.timeZone = TimeZone(identifier: "UTC")
        return displayFormatter.string(from: date) + " UTC"
    }

    private func formatCoordinates(lat: Double?, lon: Double?) -> String {
        guard let lat, let lon else { return "Unknown" }
        let latDir = lat >= 0 ? "N" : "S"
        let lonDir = lon >= 0 ? "E" : "W"
        return String(format: "%.4f\u{00B0}%@, %.4f\u{00B0}%@",
                       abs(lat), latDir, abs(lon), lonDir)
    }
}
