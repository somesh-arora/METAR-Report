//
//  METARBuilder.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - Builder (Assembly Layer)
//
// ARCHITECTURAL ROLE: The Builder resolves dependencies and constructs the
// View + ViewModel + Interactor triad. It's the ONLY place where concrete
// types are wired together.
//
// WHY AN ENUM?
//   Enums with no cases cannot be instantiated. This makes the intent clear:
//   METARBuilder is a namespace for static factory methods, not an object.
//   You can never accidentally create `let builder = METARBuilder()`.
//
// WHY @MainActor?
//   The build method creates SwiftUI views, which must be constructed on
//   the main thread.
//
// RULES (from MVVMI guide):
//   1. No logic in the Builder — no conditionals, no data transforms.
//   2. Pass individual dependencies to the Interactor, not a DI container.
//   3. Use closures for @StateObject initialization.
//
// SCALABILITY: The Builder now accepts the shared API client from the
// app's composition root, rather than creating its own networking.
// This enables all features (METAR, TAF, etc.) to share the same
// HTTP client, ensuring consistent configuration and session management.

enum METARBuilder {

    @MainActor
    static func build(apiClient: AviationWeatherAPIProtocol) -> some View {
        // Create the feature-specific service using the shared API client.
        let service = METARService(apiClient: apiClient)

        // Assemble the MVVMI triad.
        return METARView(
            viewModel: METARViewModel(),
            interactor: METARInteractor(metarService: service)
        )
    }
}
