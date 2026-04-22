//
//  AppTabView.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - App Tab Navigation
//
// ARCHITECTURAL NOTE: As the app scales from one feature (METAR) to
// multiple features (METAR, TAF, and eventually more), we need a
// navigation layer to switch between them.
//
// This view is a "simple view" per the MVVMI guide — it has no business
// logic, no ViewModel, no Interactor. It's purely presentational with
// local UI state (the selected tab). Each tab's content is built by
// its respective feature Builder.
//
// WHY TabView?
//   METAR and TAF are independent features that a user might switch
//   between frequently. Tabs provide persistent state — switching from
//   TAF back to METAR doesn't lose the METAR results.
//
// DEPENDENCY FLOW:
//   App creates AviationWeatherAPI (shared client)
//     → passes to AppTabView
//       → passes to METARBuilder.build(apiClient:) for the METAR tab
//       → passes to TAFBuilder.build(apiClient:) for the TAF tab
//
//   The shared client is created ONCE and shared across all features.
//   This is the "composition root" pattern — dependencies flow downward.

struct AppTabView: View {

    // MARK: - Dependencies
    //
    // The shared API client, created by the app's composition root
    // and passed down to each feature Builder.
    let apiClient: AviationWeatherAPIProtocol

    // MARK: - Local State
    //
    // Tab selection is local UI state — no ViewModel needed.
    // The MVVMI guide says: "Use simple views when state is limited
    // to animation or local UI."
    @State private var selectedTab: AppTab = .metar

    // MARK: - Tab Definitions
    //
    // Using an enum for tabs provides type safety and makes it easy
    // to add new tabs as the app grows (e.g., .pirep, .sigmet, .map).

    enum AppTab: String {
        case metar
        case taf
    }

    // MARK: - Body

    var body: some View {
        TabView(selection: $selectedTab) {
            // METAR tab — current conditions
            METARBuilder.build(apiClient: apiClient)
                .tabItem {
                    Label("METAR", systemImage: "cloud.sun")
                }
                .tag(AppTab.metar)

            // TAF tab — forecasts
            TAFBuilder.build(apiClient: apiClient)
                .tabItem {
                    Label("TAF", systemImage: "calendar.badge.clock")
                }
                .tag(AppTab.taf)
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    AppTabView(apiClient: AviationWeatherAPI())
}
#endif
