//
//  TAFData.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - TAF API Response Model
//
// TAF (Terminal Aerodrome Forecast) is a weather forecast for the area
// around an airport. While METARs describe CURRENT conditions, TAFs
// predict FUTURE conditions — typically covering 24-30 hours.
//
// ARCHITECTURAL NOTE: Same pattern as METARData — a pure DTO that mirrors
// the API's JSON shape. No display logic here. The Interactor handles
// all formatting and transformation.
//
// API: https://aviationweather.gov/api/data/taf?ids=KMCI&format=json

struct TAFData: Hashable, Decodable {

    // MARK: - Station Identification

    /// ICAO airport identifier (e.g., "KMCI")
    let icaoId: String

    /// Human-readable station name
    let name: String?

    // MARK: - Timestamps

    /// Time the TAF was issued
    let issueTime: String?

    /// Time the TAF bulletin was received
    let bulletinTime: String?

    /// Start of the valid period (ISO 8601)
    let validTimeFrom: Int?

    /// End of the valid period (ISO 8601)
    let validTimeTo: Int?

    // MARK: - Raw TAF String

    /// The full raw TAF text as transmitted by the station.
    /// This is the primary data that pilots and dispatchers read.
    let rawTAF: String?

    // MARK: - Station Location

    /// Latitude in decimal degrees
    let lat: Double?

    /// Longitude in decimal degrees
    let lon: Double?

    /// Station elevation in meters
    let elev: Double?

    // MARK: - Forecast periods

    /// Individual forecast line groups within the TAF.
    /// Each group covers a time range with specific weather conditions.
    let fcsts: [TAFForecastPeriod]?
}

// MARK: - TAF Forecast Period
//
// A TAF contains multiple forecast periods, each describing weather
// conditions for a specific time window. Change indicators include:
//   - FM (From): Rapid change at a specific time
//   - TEMPO: Temporary fluctuations
//   - BECMG: Gradual change over a period
//   - PROB: Probability of conditions occurring

struct TAFForecastPeriod: Hashable, Decodable {
    /// Change indicator: "FM", "TEMPO", "BECMG", "PROB", or nil for initial
    let changeIndicator: String?

    /// Start time of this forecast period (Unix timestamp)
    let timeFrom: Int?

    /// End time of this forecast period (Unix timestamp)
    let timeTo: Int?

    /// Wind direction in degrees
    let wdir: Int?

    /// Wind speed in knots
    let wspd: Int?

    /// Wind gust speed in knots
    let wgst: Int?

    /// Visibility
    let visib: StringOrNumber?

    /// Cloud cover
    let cover: String?

    /// Cloud layers for this period
    let clouds: [CloudLayer]?

    /// Flight category for this period
    let fltCat: String?

    /// Significant weather (e.g., "RA" for rain, "SN" for snow, "TS" for thunderstorm)
    let wxString: String?

    /// Probability percentage (for PROB groups)
    let probability: Int?
}

// MARK: - Display Model
//
// Pre-formatted TAF data ready for the View to render.
// Follows the same pattern as METARDisplayModel — the Interactor
// transforms TAFData into this struct with all formatting done.

struct TAFDisplayModel: Equatable, Identifiable {
    var id: String { icaoId }

    let icaoId: String
    let stationName: String
    let rawTAF: String
    let issuedTime: String
    let validPeriod: String
    let coordinates: String
    let forecastPeriods: [TAFForecastPeriodDisplay]
}

/// Display model for a single forecast period within the TAF.
struct TAFForecastPeriodDisplay: Equatable, Identifiable {
    let id: String
    let timeRange: String
    let changeType: String
    let wind: String
    let visibility: String
    let cloudCover: String
    let flightCategory: String
    let weather: String
}
