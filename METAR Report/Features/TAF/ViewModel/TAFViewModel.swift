//
//  TAFViewModel.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Combine
import Foundation

// MARK: - TAF ViewModel
//
// Same pattern as METARViewModel — @MainActor state container with
// @Published properties and setter methods. No logic, just state.

@MainActor
final class TAFViewModel: ObservableObject {

    /// The airport code(s) the user is searching for
    @Published var airportCode: String = ""

    /// The formatted TAF data ready for display
    @Published var tafDisplays: [TAFDisplayModel] = []

    /// Loading state
    @Published var isLoading: Bool = false

    /// Error message
    @Published var errorMessage: String?

    // MARK: - Setter Methods

    func setAirportCode(_ code: String) {
        airportCode = code
    }

    func setTafDisplays(_ displays: [TAFDisplayModel]) {
        tafDisplays = displays
    }

    func setIsLoading(_ loading: Bool) {
        isLoading = loading
    }

    func setErrorMessage(_ message: String?) {
        errorMessage = message
    }
}
