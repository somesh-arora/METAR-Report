//
//  MockMETARService.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

// MARK: - Mock Service
//
// Used in unit tests to control what the "network" returns.
// Instead of hitting the real API, tests configure stubbedResult
// to return specific data or errors, making tests:
//   1. Fast — no network latency
//   2. Deterministic — same input always produces same output
//   3. Offline — no network connection needed
//   4. Isolated — tests don't depend on the API being up

#if DEBUG

final class MockMETARService: METARServiceProtocol {

    // MARK: - Stubbable Results
    //
    // Tests set this before calling the method under test.
    // Example:
    //   mockService.stubbedResult = .success([mockMETARData])
    //   await interactor.fetchMETAR(viewModel: viewModel)
    //   // Assert viewModel state...

    var stubbedResult: Result<[METARData], Error> = .success([])
    var fetchMETARCallCount = 0
    var lastRequestedIds: String?

    // MARK: - Protocol Conformance

    func fetchMETAR(for ids: String) async throws -> [METARData] {
        fetchMETARCallCount += 1
        lastRequestedIds = ids

        switch stubbedResult {
        case .success(let data):
            return data
        case .failure(let error):
            throw error
        }
    }
}

#endif
