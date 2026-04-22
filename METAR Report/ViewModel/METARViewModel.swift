//
//  METARViewModel.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import Foundation
import Combine

// MARK: - ViewModel
//
// ARCHITECTURAL ROLE: The ViewModel is a @MainActor-isolated state container.
// It holds all the data that the View needs to render, and exposes setter
// methods for the Interactor to update state safely from any thread.
//
// KEY RULES (from MVVMI guide):
//   1. NO LOGIC in setters — they assign and nothing else.
//   2. NO LOGIC in init — only assign default values.
//   3. Setter methods are the ONLY way external code mutates state.
//      This gives compile-time @MainActor safety guarantees.
//   4. The ViewModel never calls the Interactor — data flows one way:
//      Interactor -> ViewModel -> View.
//
// WHY @MainActor?
//   SwiftUI views observe @Published properties on the main thread.
//   By marking the entire class @MainActor, the compiler guarantees
//   that all state mutations happen on the main thread — no runtime
//   crashes from background thread UI updates.

@MainActor
final class METARViewModel: ObservableObject {

    // MARK: - Published State
    //
    // @Published properties automatically notify SwiftUI of changes.
    // When any @Published property changes, SwiftUI re-renders only
    // the views that read that specific property.

    /// The airport code the user is searching for
    @Published var airportCode: String = ""

    /// The formatted METAR data ready for display.
    /// Array to support multiple airports via comma-separated ICAO codes.
    @Published var metarDisplays: [METARDisplayModel] = []

    /// Loading state — drives the ProgressView in the UI
    @Published var isLoading: Bool = false

    /// Error message — shown when a fetch fails.
    /// nil means no error. The Interactor clears this on new fetches.
    @Published var errorMessage: String?

    // MARK: - Setter Methods
    //
    // WHY SETTERS INSTEAD OF DIRECT PROPERTY ACCESS?
    //
    // When the Interactor (which runs off the main thread) needs to update
    // ViewModel state, it calls these setter methods. Because the ViewModel
    // is @MainActor, Swift automatically dispatches the call to the main
    // thread with compile-time verification.

    func setAirportCode(_ code: String) {
        airportCode = code
    }

    func setMetarDisplays(_ displays: [METARDisplayModel]) {
        metarDisplays = displays
    }

    func setIsLoading(_ loading: Bool) {
        isLoading = loading
    }

    func setErrorMessage(_ message: String?) {
        errorMessage = message
    }
}
