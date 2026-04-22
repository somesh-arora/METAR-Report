//
//  TAFView.swift
//  METAR Report
//
//  Created by Somesh Arora on 4/21/26.
//

import SwiftUI

// MARK: - TAF View
//
// Same MVVMI pattern as METARView — generic over the Interactor protocol,
// renders pre-formatted data from the ViewModel, delegates all actions.

struct TAFView<Interactor: TAFInteractable>: View {
    @StateObject private var viewModel: TAFViewModel
    @StateObject private var interactor: Interactor

    init(
        viewModel: @escaping @autoclosure () -> TAFViewModel,
        interactor: @escaping @autoclosure () -> Interactor
    ) {
        _viewModel = StateObject(wrappedValue: viewModel())
        _interactor = StateObject(wrappedValue: interactor())
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                Divider()
                contentArea
            }
            .navigationTitle("TAF Forecast")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Search Bar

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
                        Task {
                            await interactor.fetchTAF(viewModel: viewModel)
                        }
                    }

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
                    await interactor.fetchTAF(viewModel: viewModel)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.airportCode.isEmpty || viewModel.isLoading)
        }
        .padding()
    }

    // MARK: - Content Area

    @ViewBuilder
    private var contentArea: some View {
        ScrollView {
            if viewModel.isLoading {
                loadingView
            } else if let error = viewModel.errorMessage {
                errorView(error)
            } else if !viewModel.tafDisplays.isEmpty {
                LazyVStack(spacing: 16) {
                    ForEach(viewModel.tafDisplays) { taf in
                        tafCard(taf)
                    }
                }
            } else {
                emptyStateView
            }
        }
    }

    // MARK: - Subviews

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Fetching TAF data...")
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
                    await interactor.fetchTAF(viewModel: viewModel)
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .padding(.top, 60)
    }

    private func tafCard(_ taf: TAFDisplayModel) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: taf.icaoId)
                    .font(.title)
                    .fontWeight(.bold)
                Text(verbatim: taf.stationName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Divider()

            // Raw TAF
            VStack(alignment: .leading, spacing: 8) {
                Label("Raw TAF", systemImage: "text.quote")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(verbatim: taf.rawTAF)
                    .font(.system(.caption, design: .monospaced))
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            // Validity info
            VStack(alignment: .leading, spacing: 8) {
                Label("Forecast Info", systemImage: "clock")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Issued")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(verbatim: taf.issuedTime)
                            .font(.callout)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Valid Period")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(verbatim: taf.validPeriod)
                            .font(.callout)
                    }
                }
            }

            // Forecast periods
            if !taf.forecastPeriods.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Label("Forecast Periods", systemImage: "calendar.badge.clock")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    ForEach(taf.forecastPeriods) { period in
                        forecastPeriodRow(period)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
        .padding(.horizontal)
    }

    private func forecastPeriodRow(_ period: TAFForecastPeriodDisplay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Time range and change type header
            HStack {
                Text(verbatim: period.timeRange)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()

                HStack(spacing: 4) {
                    Text(verbatim: period.changeType)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // Flight category badge
                    Text(verbatim: period.flightCategory)
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(flightCategoryColor(period.flightCategory))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }

            // Weather details in a compact grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], alignment: .leading, spacing: 6) {
                compactDetail(icon: "wind", value: period.wind)
                compactDetail(icon: "eye", value: period.visibility)
                compactDetail(icon: "cloud", value: period.cloudCover)
                compactDetail(icon: "cloud.rain", value: period.weather)
            }
        }
        .padding()
        .background(Color(.systemGray6).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func compactDetail(icon: String, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(.blue)
                .frame(width: 14)
            Text(verbatim: value)
                .font(.caption)
                .lineLimit(1)
        }
    }

    private func flightCategoryColor(_ category: String) -> Color {
        switch category {
        case "VFR": return .green
        case "MVFR": return .blue
        case "IFR": return .red
        case "LIFR": return .purple
        default: return .gray
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "cloud.sun")
                .font(.system(size: 64))
                .foregroundStyle(.secondary.opacity(0.5))

            Text("Enter an Airport Code")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Search using ICAO codes to get the latest TAF forecast.\nSeparate multiple codes with commas (e.g., KMCI,KJFK).")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
        .padding(.top, 60)
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Empty State") {
    TAFView(
        viewModel: TAFViewModel(),
        interactor: MockTAFInteractor()
    )
}
#endif
