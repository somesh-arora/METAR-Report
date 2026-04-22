//
//  MockMETARInteractor.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Combine
import Foundation

// MARK: - Mock Interactor
//
// ARCHITECTURAL NOTE: Mocks are essential for:
//   1. SwiftUI Previews — render any state without hitting the real API
//   2. Unit Tests — verify the View calls the right methods
//   3. Demo Mode — show the app without network access
//
// The mock conforms to the same METARInteractable protocol as the real
// Interactor. Because the View is generic over the protocol, it can't
// tell the difference. This is the Liskov Substitution Principle in action.
//
// CONVENTION: Named "Mock<Protocol>" not "<Protocol>Mock".
// Track call counts and arguments for test assertions.
//
// #if DEBUG ensures mocks are stripped from release builds — they add
// no size to the final app binary.

#if DEBUG

final class MockMETARInteractor: METARInteractable, ObservableObject {

    // Explicitly provide the ObservableObject publisher to satisfy
    // the protocol requirement under Swift's concurrency model.
    let objectWillChange = ObservableObjectPublisher()

    // MARK: - Call Tracking
    //
    // These properties let tests verify that the View called the right
    // methods with the right arguments. Example test assertion:
    //   XCTAssertEqual(mockInteractor.fetchMETARCallCount, 1)

    var fetchMETARCallCount = 0
    var updateAirportCodeCallCount = 0
    var lastUpdatedCode: String?

    // MARK: - Protocol Conformance

    func fetchMETAR(viewModel: METARViewModel) async {
        fetchMETARCallCount += 1
        // No-op in mock — tests can check call count
    }

    func updateAirportCode(_ code: String, viewModel: METARViewModel) async {
        updateAirportCodeCallCount += 1
        lastUpdatedCode = code
    }
}

#endif
