//
//  MockTAFInteractor.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Combine
import Foundation

#if DEBUG

final class MockTAFInteractor: TAFInteractable, ObservableObject {

    let objectWillChange = ObservableObjectPublisher()

    var fetchTAFCallCount = 0
    var updateAirportCodeCallCount = 0

    func fetchTAF(viewModel: TAFViewModel) async {
        fetchTAFCallCount += 1
    }

    func updateAirportCode(_ code: String, viewModel: TAFViewModel) async {
        updateAirportCodeCallCount += 1
    }
}

#endif
