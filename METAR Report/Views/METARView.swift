//
//  METARView.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - Main METAR View
//
// ARCHITECTURAL ROLE: The View is a pure UI declaration. It:
//   1. Observes ViewModel state via @StateObject
//   2. Forwards user actions to the Interactor
//   3. Never contains business logic, formatting, or data transformation
//
// GENERIC OVER INTERACTOR: The View doesn't know whether it's using the
// real METARInteractor or a MockMETARInteractor. This is what makes
// previews and tests possible — we swap in a mock without changing the View.
//
// WHY @StateObject (not @ObservedObject)?
//   @StateObject owns the object — SwiftUI creates it once and keeps it
//   alive across view re-evaluations. @ObservedObject does NOT own the
//   object, so it can be destroyed and recreated unexpectedly.
//   Rule: Use @StateObject for objects the View creates. Use @ObservedObject
//   for objects passed in from a parent.

struct METARView<Interactor: METARInteractable>: View {
    @StateObject private var viewModel: METARViewModel
    @StateObject private var interactor: Interactor

    // MARK: - Init
    //
    // MVVMI RULE: Always use closures for @StateObject initialization.
    // SwiftUI evaluates the View's init multiple times during rendering,
    // but @StateObject only creates the object on the FIRST evaluation.
    // If we passed pre-constructed instances, we'd create throwaway objects
    // on every re-evaluation — wasting memory and potentially causing bugs.

    init(
        viewModel: @escaping @autoclosure () -> METARViewModel,
        interactor: @escaping @autoclosure () -> Interactor
    ) {
        _viewModel = StateObject(wrappedValue: viewModel())
        _interactor = StateObject(wrappedValue: interactor())
    }

    // MARK: - Body
    //
    // The body is intentionally simple. It reads pre-formatted data from
    // the ViewModel and renders it. No computation, no formatting, no
    // conditional logic beyond basic view switching (loading/error/content).
    //
    // This keeps the main thread fast — body is called on every state
    // change, so it must be cheap.

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                Divider()
                contentArea
            }
            .navigationTitle("METAR Report")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Search Bar
    //
    // The search bar delegates ALL logic to the Interactor:
    //   - Text changes → interactor.updateAirportCode (handles uppercasing)
    //   - Submit → interactor.fetchMETAR (handles validation, fetching, formatting)
    //
    // The View doesn't even know that airport codes should be uppercased.
    // That's a business rule, and business rules live in the Interactor.

    @ViewBuilder
    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("KMCI or KMCI,KJFK,EGLL", text: $viewModel.airportCode)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .submitLabel(.search)
                    .onSubmit {
                        // Delegate to Interactor — the View doesn't fetch data itself
                        Task {
                            await interactor.fetchMETAR(viewModel: viewModel)
                        }
                    }

                // Clear button
                if !viewModel.airportCode.isEmpty {
                    Button {
                        viewModel.airportCode = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            Button("Fetch") {
                Task {
                    await interactor.fetchMETAR(viewModel: viewModel)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.airportCode.isEmpty || viewModel.isLoading)
        }
        .padding()
    }

    // MARK: - Content Area
    //
    // Simple state-driven rendering:
    //   - Loading → ProgressView
    //   - Error → Error message with retry
    //   - Data → METAR display card
    //   - Empty → Welcome message
    //
    // No business logic here — just reading ViewModel state.

    @ViewBuilder
    private var contentArea: some View {
        ScrollView {
            if viewModel.isLoading {
                loadingView
            } else if let error = viewModel.errorMessage {
                errorView(error)
            } else if !viewModel.metarDisplays.isEmpty {
                // Display all fetched METARs as a scrollable list of cards.
                // Each card is independent — supports "KMCI,KJFK,EGLL" queries.
                LazyVStack(spacing: 16) {
                    ForEach(viewModel.metarDisplays) { metar in
                        metarCard(metar)
                    }
                }
            } else {
                emptyStateView
            }
        }
    }

    // MARK: - Subviews
    //
    // Each subview is extracted into a computed property or function.
    // This keeps `body` clean and makes each piece independently readable.
    // These are "simple views" per the MVVMI guide — purely presentational
    // with no business logic, so they don't need their own MVVMI stack.

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Fetching METAR data...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 100)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text(verbatim: message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button("Try Again") {
                Task {
                    await interactor.fetchMETAR(viewModel: viewModel)
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .padding(.top, 60)
    }

    /// The main METAR data display card.
    /// All values are pre-formatted by the Interactor — we just render strings.
    private func metarCard(_ metar: METARDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: 16) {

            // Header: Station name and flight category
            headerSection(metar)

            Divider()

            // Raw METAR string — the primary data pilots look at
            rawMETARSection(metar)

            Divider()

            // Formatted weather details in a grid
            weatherDetailsSection(metar)

            Divider()

            // Station info
            stationInfoSection(metar)
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
        .padding()
    }

    private func headerSection(_ metar: METARDisplayModel) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: metar.icaoId)
                    .font(.title)
                    .fontWeight(.bold)
                Text(verbatim: metar.stationName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Flight category badge with color coding
            flightCategoryBadge(metar.flightCategory)
        }
    }

    /// Color-coded flight category badge.
    /// VFR = Green, MVFR = Blue, IFR = Red, LIFR = Magenta
    /// These colors are standard in aviation weather displays.
    private func flightCategoryBadge(_ category: String) -> some View {
        Text(verbatim: category)
            .font(.headline)
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(flightCategoryColor(category))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// Maps flight category to standard aviation colors.
    /// NOTE: This is purely presentational mapping (color for a known enum),
    /// not business logic. It's acceptable in the View layer.
    /// If this needed conditional logic based on user preferences or
    /// experiments, it would move to the Interactor.
    private func flightCategoryColor(_ category: String) -> Color {
        switch category {
        case "VFR": return .green
        case "MVFR": return .blue
        case "IFR": return .red
        case "LIFR": return .purple
        default: return .gray
        }
    }

    private func rawMETARSection(_ metar: METARDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Raw METAR", systemImage: "text.quote")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(verbatim: metar.rawMETAR)
                .font(.system(.body, design: .monospaced))
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func weatherDetailsSection(_ metar: METARDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Weather Details", systemImage: "cloud.sun")
                .font(.headline)
                .foregroundStyle(.secondary)

            // Using a LazyVGrid for a clean two-column layout
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], alignment: .leading, spacing: 12) {
                weatherDetail(icon: "thermometer", label: "Temperature", value: metar.temperature)
                weatherDetail(icon: "humidity", label: "Dew Point", value: metar.dewPoint)
                weatherDetail(icon: "wind", label: "Wind", value: metar.wind)
                weatherDetail(icon: "eye", label: "Visibility", value: metar.visibility)
                weatherDetail(icon: "barometer", label: "Altimeter", value: metar.altimeter)
                weatherDetail(icon: "cloud", label: "Clouds", value: metar.cloudCover)
            }
        }
    }

    private func weatherDetail(icon: String, label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(.blue)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: value)
                    .font(.callout)
                    .fontWeight(.medium)
            }
        }
    }

    private func stationInfoSection(_ metar: METARDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Station Info", systemImage: "mappin.and.ellipse")
                .font(.headline)
                .foregroundStyle(.secondary)

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Observation")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(verbatim: metar.observationTime)
                        .font(.callout)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("Coordinates")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(verbatim: metar.coordinates)
                        .font(.callout)
                }
            }

            HStack {
                Text("Type: \(metar.metarType)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "airplane")
                .font(.system(size: 64))
                .foregroundStyle(.secondary.opacity(0.5))

            Text("Enter an Airport Code")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Search using ICAO codes like KMCI, KJFK, or EGLL.\nSeparate multiple codes with commas (e.g., KMCI,KJFK).")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
        .padding(.top, 60)
    }
}

// MARK: - Preview
//
// Previews use the MockMETARInteractor, demonstrating the power of
// protocol-based injection. We can show any state (loading, error,
// data, empty) without hitting the real API.

#if DEBUG
#Preview("Empty State") {
    METARView(
        viewModel: METARViewModel(),
        interactor: MockMETARInteractor()
    )
}
#endif
