//
//  MockTAFService.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation

#if DEBUG

final class MockTAFService: TAFServiceProtocol {

    var stubbedResult: Result<[TAFData], Error> = .success([])
    var fetchTAFCallCount = 0
    var lastRequestedIds: String?

    func fetchTAF(for ids: String) async throws -> [TAFData] {
        fetchTAFCallCount += 1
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
