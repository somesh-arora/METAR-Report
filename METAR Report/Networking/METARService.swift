//
//  METARService.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - Service Protocol
//
// ARCHITECTURAL NOTE: We define a protocol for the networking layer so that:
//   1. The Interactor depends on an abstraction, not a concrete implementation.
//   2. We can inject a MockMETARService in tests and previews.
//   3. We can swap the implementation (e.g., switch APIs) without touching
//      any business logic.
//
// SCALING NOTE: This service now delegates HTTP concerns to the shared
// AviationWeatherAPI client. The service's only job is:
//   1. Know which endpoint to call ("metar")
//   2. Know which query params to send
//   3. Decode the response into feature-specific models
//
// This keeps feature services thin and consistent across METAR, TAF, etc.

protocol METARServiceProtocol {
    /// Fetches METAR data for the given ICAO airport identifier(s).
    /// - Parameter ids: Comma-separated ICAO IDs (e.g., "KMCI" or "KMCI,KJFK")
    /// - Returns: An array of METARData from the API
    /// - Throws: Network or decoding errors
    func fetchMETAR(for ids: String) async throws -> [METARData]
}

// MARK: - Production Implementation
//
// Now uses the shared AviationWeatherAPI client instead of raw URLSession.
// This means:
//   - Base URL is centralized (change once, affects all features)
//   - HTTP validation is handled by the shared client
//   - This service only handles endpoint-specific concerns (path + decoding)

final class METARService: METARServiceProtocol {

    // MARK: - Dependencies
    //
    // Depends on the shared API client, not URLSession directly.
    // In a multi-package app, this would be injected via the DI component.
    private let apiClient: AviationWeatherAPIProtocol

    // MARK: - Init
    init(apiClient: AviationWeatherAPIProtocol) {
        self.apiClient = apiClient
    }

    // MARK: - API Call

    func fetchMETAR(for ids: String) async throws -> [METARData] {
        // The shared client handles URL construction, HTTP validation,
        // and error handling. This service just specifies the endpoint
        // and query params, then decodes the response.
        let data = try await apiClient.get(
            endpoint: "metar",
            queryItems: [
                URLQueryItem(name: "ids", value: ids),
                URLQueryItem(name: "format", value: "json")
            ]
        )

        // Decode the JSON array into our feature-specific model.
        let decoder = JSONDecoder()
        return try decoder.decode([METARData].self, from: data)
    }
}

// MARK: - Error Types
//
// Feature-specific errors for cases the shared client doesn't cover
// (e.g., decoding failures specific to METAR data).

enum METARServiceError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL. Please check the airport code."
        case .invalidResponse:
            return "Received an invalid response from the server."
        case .httpError(let statusCode):
            return "Server returned an error (HTTP \(statusCode))."
        }
    }
}
