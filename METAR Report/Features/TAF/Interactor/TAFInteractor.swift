//
//  TAFInteractor.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Combine
import Foundation

// MARK: - TAF Interactor Protocol

protocol TAFInteractable: ObservableObject {
    func fetchTAF(viewModel: TAFViewModel) async
    func updateAirportCode(_ code: String, viewModel: TAFViewModel) async
}

// MARK: - TAF Interactor Implementation
//
// Same MVVMI pattern as METARInteractor. Owns all business logic:
// fetching, formatting, validation, and error handling for TAF data.

final class TAFInteractor: TAFInteractable, ObservableObject {

    let objectWillChange = ObservableObjectPublisher()

    private let tafService: TAFServiceProtocol

    init(tafService: TAFServiceProtocol) {
        self.tafService = tafService
    }

    // MARK: - Actions

    func fetchTAF(viewModel: TAFViewModel) async {
        let airportCodes = viewModel.airportCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        guard !airportCodes.isEmpty else {
            viewModel.setErrorMessage("Please enter an airport code (e.g., KMCI).")
            return
        }

        // Clear input and previous results
        viewModel.setAirportCode("")
        viewModel.setErrorMessage(nil)
        viewModel.setTafDisplays([])
        viewModel.setIsLoading(true)

        do {
            let tafDataArray = try await tafService.fetchTAF(for: airportCodes)

            guard !tafDataArray.isEmpty else {
                viewModel.setErrorMessage("No TAF data found for \(airportCodes). Check the airport code(s) and try again.")
                viewModel.setIsLoading(false)
                return
            }

            let displayModels = tafDataArray.map { formatTAFForDisplay($0) }
            viewModel.setTafDisplays(displayModels)

        } catch {
            viewModel.setErrorMessage("Failed to fetch TAF: \(error.localizedDescription)")
        }

        viewModel.setIsLoading(false)
    }

    func updateAirportCode(_ code: String, viewModel: TAFViewModel) async {
        let uppercased = code.uppercased()
        viewModel.setAirportCode(uppercased)
    }

    // MARK: - Private Formatting

    private func formatTAFForDisplay(_ data: TAFData) -> TAFDisplayModel {
        TAFDisplayModel(
            icaoId: data.icaoId,
            stationName: data.name ?? "Unknown Station",
            rawTAF: data.rawTAF ?? "Raw TAF unavailable",
            issuedTime: formatTimestamp(data.issueTime),
            validPeriod: formatValidPeriod(from: data.validTimeFrom, to: data.validTimeTo),
            coordinates: formatCoordinates(lat: data.lat, lon: data.lon),
            forecastPeriods: formatForecastPeriods(data.fcsts)
        )
    }

    private func formatForecastPeriods(_ periods: [TAFForecastPeriod]?) -> [TAFForecastPeriodDisplay] {
        guard let periods else { return [] }

        return periods.enumerated().map { index, period in
            TAFForecastPeriodDisplay(
                id: "\(index)-\(period.timeFrom ?? 0)",
                timeRange: formatPeriodTimeRange(from: period.timeFrom, to: period.timeTo),
                changeType: formatChangeIndicator(period.changeIndicator),
                wind: formatWind(direction: period.wdir, speed: period.wspd, gust: period.wgst),
                visibility: formatVisibility(period.visib),
                cloudCover: formatClouds(cover: period.cover, layers: period.clouds),
                flightCategory: period.fltCat ?? "Unknown",
                weather: period.wxString ?? "No significant weather"
            )
        }
    }

    // MARK: - Formatters
    //
    // Many of these are identical to METARInteractor's formatters.
    // In a production app, you'd extract shared formatters into a
    // Foundation-level utility package. For this app, the duplication
    // is acceptable and keeps each feature self-contained.

    private func formatTimestamp(_ timestamp: String?) -> String {
        guard let timestamp else { return "Unknown" }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        guard let date = formatter.date(from: timestamp) else {
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: timestamp) else {
                return timestamp
            }
            return formatDate(date)
        }

        return formatDate(date)
    }

    private func formatValidPeriod(from: Int?, to: Int?) -> String {
        guard let from, let to else { return "Unknown" }

        let fromDate = Date(timeIntervalSince1970: TimeInterval(from))
        let toDate = Date(timeIntervalSince1970: TimeInterval(to))

        let displayFormatter = DateFormatter()
        displayFormatter.dateFormat = "MMM d, HH:mm"
        displayFormatter.timeZone = TimeZone(identifier: "UTC")

        return "\(displayFormatter.string(from: fromDate)) — \(displayFormatter.string(from: toDate)) UTC"
    }

    private func formatPeriodTimeRange(from: Int?, to: Int?) -> String {
        guard let from, let to else { return "Unknown" }

        let fromDate = Date(timeIntervalSince1970: TimeInterval(from))
        let toDate = Date(timeIntervalSince1970: TimeInterval(to))

        let displayFormatter = DateFormatter()
        displayFormatter.dateFormat = "HH:mm"
        displayFormatter.timeZone = TimeZone(identifier: "UTC")

        return "\(displayFormatter.string(from: fromDate)) — \(displayFormatter.string(from: toDate)) UTC"
    }

    private func formatChangeIndicator(_ indicator: String?) -> String {
        switch indicator {
        case "FM": return "From (FM)"
        case "TEMPO": return "Temporary (TEMPO)"
        case "BECMG": return "Becoming (BECMG)"
        case "PROB": return "Probability (PROB)"
        case nil: return "Initial"
        default: return indicator ?? "Unknown"
        }
    }

    private func formatWind(direction: Int?, speed: Int?, gust: Int?) -> String {
        guard let direction, let speed else { return "Calm / Variable" }
        var windString = "\(String(format: "%03d", direction))\u{00B0} at \(speed) kts"
        if let gust {
            windString += ", gusting \(gust) kts"
        }
        return windString
    }

    private func formatVisibility(_ visibility: StringOrNumber?) -> String {
        guard let visibility else { return "--" }
        return "\(visibility.displayValue) SM"
    }

    private func formatClouds(cover: String?, layers: [CloudLayer]?) -> String {
        if let layers, !layers.isEmpty {
            return layers.map { layer in
                let coverStr = layer.cover ?? "UNK"
                if let base = layer.base {
                    return "\(coverStr) at \(base * 100) ft"
                }
                return coverStr
            }.joined(separator: ", ")
        }

        switch cover {
        case "CLR": return "Clear (CLR)"
        case "FEW": return "Few (FEW)"
        case "SCT": return "Scattered (SCT)"
        case "BKN": return "Broken (BKN)"
        case "OVC": return "Overcast (OVC)"
        default: return cover ?? "Unknown"
        }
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
