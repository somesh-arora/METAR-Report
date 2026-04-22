//
//  METAR_ReportApp.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - App Entry Point
//
// COMPOSITION ROOT: This is the top-level place where the entire
// dependency graph is assembled. The shared API client is created here
// and flows downward through the tab navigation to each feature Builder.
//
// SCALING NOTE: As the app grows, this is the only place that knows
// about the shared AviationWeatherAPI. Adding a new feature (e.g., PIREP)
// means adding one more tab in AppTabView — the App struct doesn't change.
//
//   AviationWeatherAPI (created here)
//     → AppTabView
//       → METARBuilder → METARService → METARInteractor → METARView
//       → TAFBuilder   → TAFService   → TAFInteractor   → TAFView

@main
struct METAR_ReportApp: App {

    // MARK: - Shared Dependencies
    //
    // Created once at app launch, shared across all features.
    // Using `let` ensures the API client lives for the entire app lifetime.
    private let apiClient: AviationWeatherAPIProtocol = AviationWeatherAPI()

    var body: some Scene {
        WindowGroup {
            AppTabView(apiClient: apiClient)
        }
    }
}
