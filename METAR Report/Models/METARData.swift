//
//  METARData.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - API Response Model
//
// This struct represents the raw JSON response from the Aviation Weather API.
// It conforms to `Decodable` so URLSession can decode it directly.
// It conforms to `Hashable` so it can be used in SwiftUI `ForEach` and
// stored in Sets if needed.
//
// ARCHITECTURAL NOTE: This is a "Data Transfer Object" (DTO). It mirrors the
// API's JSON shape exactly. We do NOT add display logic here — that's the
// Interactor's job. Keeping DTOs pure means:
//   1. They won't break if we add UI-specific fields later.
//   2. They're easy to test with raw JSON fixtures.
//   3. Multiple features can reuse the same DTO without coupling to one UI.

struct METARData: Hashable, Decodable {

    // MARK: - Station Identification

    /// ICAO airport identifier (e.g., "KMCI" for Kansas City International)
    let icaoId: String

    /// Human-readable station name (e.g., "Kansas City Intl, MO, US")
    let name: String?

    // MARK: - Timestamps

    /// ISO 8601 receipt time from the server
    let receiptTime: String?

    /// Unix timestamp of the observation
    let obsTime: Int?

    /// ISO 8601 report time
    let reportTime: String?

    // MARK: - Weather Observations

    /// Temperature in Celsius
    let temp: Double?

    /// Dew point in Celsius
    let dewp: Double?

    /// Wind direction in degrees (0-360)
    let wdir: Int?

    /// Wind speed in knots
    let wspd: Int?

    /// Wind gust speed in knots (nil if no gusts)
    let wgst: Int?

    /// Visibility (string because the API returns "10+" for unlimited visibility)
    /// NOTE: We keep this as String to match the API. The Interactor will
    /// format it for display. Never parse API quirks in the model layer.
    let visib: StringOrNumber?

    /// Altimeter setting in hPa (hectopascals)
    let altim: Double?

    /// Sea level pressure in hPa
    let slp: Double?

    // MARK: - Flight Category & Cloud Cover

    /// Flight category: "VFR", "MVFR", "IFR", "LIFR"
    let fltCat: String?

    /// Cloud cover description (e.g., "CLR", "FEW", "SCT", "BKN", "OVC")
    let cover: String?

    /// Detailed cloud layers
    let clouds: [CloudLayer]?

    // MARK: - METAR Type & Raw Observation

    /// Type of METAR: "METAR" or "SPECI" (special/urgent observation)
    let metarType: String?

    /// The full raw METAR string as transmitted by the station
    /// This is the "source of truth" that pilots actually read.
    let rawOb: String?

    // MARK: - Station Location

    /// Latitude in decimal degrees
    let lat: Double?

    /// Longitude in decimal degrees
    let lon: Double?

    /// Station elevation in meters
    let elev: Double?
}

// MARK: - Cloud Layer

/// Represents a single cloud layer in the METAR report.
/// A station can report multiple layers at different altitudes.
struct CloudLayer: Hashable, Decodable {
    /// Cover type: "FEW", "SCT" (scattered), "BKN" (broken), "OVC" (overcast)
    let cover: String?

    /// Cloud base altitude in hundreds of feet AGL (Above Ground Level)
    let base: Int?
}

// MARK: - StringOrNumber
//
// The Aviation Weather API returns `visib` as either a number (e.g., 10)
// or a string (e.g., "10+"). This custom type handles both cases gracefully.
//
// WHY: Without this, `Decodable` would crash when the API returns a number
// but our model expects a String (or vice versa). This is a common pattern
// when dealing with inconsistent APIs — handle the ambiguity at the model
// layer so the rest of the app doesn't have to worry about it.

enum StringOrNumber: Hashable, Decodable {
    case string(String)
    case number(Double)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        // Try String first since that's the more common case from this API
        if let stringValue = try? container.decode(String.self) {
            self = .string(stringValue)
        } else if let doubleValue = try? container.decode(Double.self) {
            self = .number(doubleValue)
        } else {
            throw DecodingError.typeMismatch(
                StringOrNumber.self,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Expected String or Number for visibility"
                )
            )
        }
    }

    /// Convenience to always get a display-ready string
    var displayValue: String {
        switch self {
        case .string(let value): return value
        case .number(let value):
            // Drop the decimal if it's a whole number (10.0 -> "10")
            return value.truncatingRemainder(dividingBy: 1) == 0
                ? String(Int(value))
                : String(value)
        }
    }
}

// MARK: - Display Model
//
// This is the UI-facing model that the ViewModel holds. It contains
// pre-formatted strings ready for display — no computation needed in the View.
//
// WHY SEPARATE FROM METARData?
//   1. Decouples the API shape from the UI shape. If the API changes, only
//      the DTO and the Interactor's mapping function change — not every View.
//   2. All formatting happens once in the Interactor (off the main thread),
//      not repeatedly in SwiftUI's `body` (which reruns on every state change).
//   3. Makes the View trivially simple — just render pre-formatted strings.
//
// EQUATABLE: Required for deduplication. If the ViewModel uses a property
// wrapper that skips re-publishing when values are equal (like @CustomPublished
// in the MVVMI guide), Equatable prevents unnecessary SwiftUI redraws.

struct METARDisplayModel: Equatable, Identifiable {
    /// Use the ICAO ID as the stable identity for SwiftUI lists
    var id: String { icaoId }

    let icaoId: String
    let stationName: String
    let rawMETAR: String
    let temperature: String
    let dewPoint: String
    let wind: String
    let visibility: String
    let altimeter: String
    let flightCategory: String
    let cloudCover: String
    let metarType: String
    let observationTime: String
    let coordinates: String
}
