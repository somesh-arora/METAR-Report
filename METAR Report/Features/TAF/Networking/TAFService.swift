//
//  TAFService.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - TAF Service Protocol
//
// Same pattern as METARServiceProtocol. The TAF feature's Interactor
// depends on this abstraction, enabling mock injection for tests.

protocol TAFServiceProtocol {
    /// Fetches TAF data for the given ICAO airport identifier(s).
    /// - Parameter ids: Comma-separated ICAO IDs (e.g., "KMCI" or "KMCI,KJFK")
    /// - Returns: An array of TAFData from the API
    /// - Throws: Network or decoding errors
    func fetchTAF(for ids: String) async throws -> [TAFData]
}

// MARK: - Production Implementation
//
// Uses the shared AviationWeatherAPI client — same as METARService.
// Notice how thin this is: the shared client handles HTTP, this service
// just specifies the endpoint ("taf") and decodes the response.

final class TAFService: TAFServiceProtocol {

    private let apiClient: AviationWeatherAPIProtocol

    init(apiClient: AviationWeatherAPIProtocol) {
        self.apiClient = apiClient
    }

    func fetchTAF(for ids: String) async throws -> [TAFData] {
        let data = try await apiClient.get(
            endpoint: "taf",
            queryItems: [
                URLQueryItem(name: "ids", value: ids),
                URLQueryItem(name: "format", value: "json")
            ]
        )

        let decoder = JSONDecoder()
        return try decoder.decode([TAFData].self, from: data)
    }
}
