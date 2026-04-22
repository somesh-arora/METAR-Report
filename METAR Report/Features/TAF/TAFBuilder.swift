//
//  TAFBuilder.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - TAF Builder
//
// Same pattern as METARBuilder — receives the shared API client,
// creates the feature-specific service, and assembles the MVVMI triad.

enum TAFBuilder {

    @MainActor
    static func build(apiClient: AviationWeatherAPIProtocol) -> some View {
        let service = TAFService(apiClient: apiClient)

        return TAFView(
            viewModel: TAFViewModel(),
            interactor: TAFInteractor(tafService: service)
        )
    }
}
