//
//  AviationWeatherAPI.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - Shared Aviation Weather API Client
//
// ARCHITECTURAL NOTE: As the app scales to multiple features (METAR, TAF,
// PIREP, SIGMET, etc.), each feature needs to call the same base API.
// Extracting the shared networking logic avoids duplication and ensures
// consistent error handling, URL construction, and session management.
//
// This follows the Foundation layer pattern from the feature-package guide:
// Foundation packages are app-agnostic building blocks that feature packages
// depend on. In a multi-package app, this would be its own SPM package
// at `/Foundation/Networking/`.
//
// DEPENDENCY RULE: Foundation depends on nothing. Features depend on Foundation.
//
// ┌──────────────────┐     ┌──────────────────┐
// │  METAR Feature   │     │   TAF Feature    │
// │  METARService    │     │   TAFService     │
// └────────┬─────────┘     └────────┬─────────┘
//          │                        │
//          ▼                        ▼
//   ┌─────────────────────────────────────┐
//   │  Foundation / Networking            │
//   │  AviationWeatherAPI (shared)        │
//   └─────────────────────────────────────┘

/// Protocol for the shared API client. Feature-level services depend on
/// this abstraction, not the concrete implementation. This enables:
///   1. Mocking the entire API layer in feature tests
///   2. Swapping the HTTP client (e.g., adding caching, retries)
///   3. Centralized auth, headers, and error handling
protocol AviationWeatherAPIProtocol {
    /// Performs a GET request to the Aviation Weather API.
    /// - Parameters:
    ///   - endpoint: The API endpoint path (e.g., "metar", "taf")
    ///   - queryItems: Query parameters for the request
    /// - Returns: Raw data from the response
    /// - Throws: `AviationWeatherAPIError` for network or HTTP errors
    func get(endpoint: String, queryItems: [URLQueryItem]) async throws -> Data
}

// MARK: - Production Implementation

final class AviationWeatherAPI: AviationWeatherAPIProtocol {

    // MARK: - Configuration
    //
    // Base URL is centralized here. If the API endpoint changes, we
    // update ONE place, not every feature service.
    private let baseURL = "https://aviationweather.gov/api/data"

    // MARK: - Dependencies
    //
    // URLSession is injectable for testability. Production uses `.shared`.
    private let session: URLSession

    // MARK: - Init
    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - API

    func get(endpoint: String, queryItems: [URLQueryItem]) async throws -> Data {
        // Build URL from base + endpoint + query params.
        // Using URLComponents ensures proper encoding.
        guard var components = URLComponents(string: "\(baseURL)/\(endpoint)") else {
            throw AviationWeatherAPIError.invalidURL(endpoint: endpoint)
        }

        components.queryItems = queryItems

        guard let url = components.url else {
            throw AviationWeatherAPIError.invalidURL(endpoint: endpoint)
        }

        // Perform the request
        let (data, response) = try await session.data(from: url)

        // Validate HTTP status
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AviationWeatherAPIError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw AviationWeatherAPIError.httpError(
                statusCode: httpResponse.statusCode,
                endpoint: endpoint
            )
        }

        return data
    }
}

// MARK: - Shared Error Types
//
// Centralized errors with endpoint context for better debugging.
// Each feature service can catch these and provide feature-specific
// user-facing messages in its own error type.

enum AviationWeatherAPIError: LocalizedError {
    case invalidURL(endpoint: String)
    case invalidResponse
    case httpError(statusCode: Int, endpoint: String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let endpoint):
            return "Invalid URL for endpoint: \(endpoint)"
        case .invalidResponse:
            return "Received an invalid response from the server."
        case .httpError(let statusCode, let endpoint):
            return "Server returned HTTP \(statusCode) for \(endpoint)."
        }
    }
}
