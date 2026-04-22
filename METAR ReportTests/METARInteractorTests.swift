//
//  METARInteractorTests.swift
//  METAR ReportTests
//
//  Created by Somesh Arora on 4/21/26.
//

import XCTest
@testable import METAR_Report

// MARK: - Interactor Tests
//
// ARCHITECTURAL NOTE: We test the Interactor because it owns ALL business logic.
// The testing strategy follows the MVVMI guide:
//   1. Inject mock services into the Interactor
//   2. Call an Interactor method
//   3. Assert the ViewModel state changed correctly
//
// We do NOT test the View (that's what previews and snapshot tests are for).
// We do NOT test the ViewModel (it has no logic — just setters).
//
// WHY TEST THE INTERACTOR?
//   - It contains formatting logic (temperature, wind, visibility, etc.)
//   - It contains validation logic (empty input, no results)
//   - It contains error handling logic (network failures)
//   All of these are pure business logic that should be verified.

@MainActor
final class METARInteractorTests: XCTestCase {

    // MARK: - Properties
    //
    // `sut` = "System Under Test" — a common testing convention.
    // The mock service lets us control what the "network" returns.
    // The viewModel lets us verify state changes.

    var sut: METARInteractor!
    var viewModel: METARViewModel!
    var mockService: MockMETARService!

    // MARK: - Setup & Teardown
    //
    // setUp() runs before EACH test method. This ensures every test
    // starts with a fresh Interactor, ViewModel, and mock — no state
    // leaks between tests.
    //
    // @MainActor is required because METARViewModel is @MainActor-isolated.

    override func setUp() {
        super.setUp()
        mockService = MockMETARService()
        sut = METARInteractor(metarService: mockService)
        viewModel = METARViewModel()
    }

    override func tearDown() {
        sut = nil
        viewModel = nil
        mockService = nil
        super.tearDown()
    }

    // MARK: - Validation Tests

    /// When the user submits with an empty airport code, the Interactor
    /// should set an error message and NOT call the service.
    func testFetchMETAR_emptyInput_setsError() async {
        // Arrange: airport code is empty (default)
        viewModel.airportCode = ""

        // Act
        await sut.fetchMETAR(viewModel: viewModel)

        // Assert
        XCTAssertNotNil(viewModel.errorMessage, "Should set error for empty input")
        XCTAssertTrue(viewModel.metarDisplays.isEmpty, "Should not have any display data")
        XCTAssertEqual(mockService.fetchMETARCallCount, 0, "Should NOT call the service for empty input")
    }

    /// When the user enters whitespace-only input, treat it as empty.
    func testFetchMETAR_whitespaceInput_setsError() async {
        viewModel.airportCode = "   "

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(mockService.fetchMETARCallCount, 0)
    }

    // MARK: - Successful Fetch Tests

    /// Happy path: service returns valid data, Interactor formats it
    /// and updates the ViewModel.
    func testFetchMETAR_success_setsDisplayModel() async {
        // Arrange
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .success([makeSampleMETARData()])

        // Act
        await sut.fetchMETAR(viewModel: viewModel)

        // Assert
        XCTAssertEqual(viewModel.metarDisplays.count, 1, "Should have one display model")
        XCTAssertEqual(viewModel.metarDisplays.first?.icaoId, "KMCI")
        XCTAssertNil(viewModel.errorMessage, "Should clear error on success")
        XCTAssertFalse(viewModel.isLoading, "Should stop loading after fetch")
    }

    /// Multi-airport: service returns multiple stations.
    func testFetchMETAR_multipleAirports_setsAllDisplayModels() async {
        viewModel.airportCode = "KMCI,KJFK"
        mockService.stubbedResult = .success([
            makeSampleMETARData(icaoId: "KMCI", name: "Kansas City Intl"),
            makeSampleMETARData(icaoId: "KJFK", name: "John F Kennedy Intl")
        ])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(viewModel.metarDisplays.count, 2, "Should have two display models")
        XCTAssertEqual(viewModel.metarDisplays[0].icaoId, "KMCI")
        XCTAssertEqual(viewModel.metarDisplays[1].icaoId, "KJFK")
    }

    /// When the API returns an empty array (invalid airport code),
    /// the Interactor should set an error.
    func testFetchMETAR_noResults_setsError() async {
        viewModel.airportCode = "XXXX"
        mockService.stubbedResult = .success([])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertNotNil(viewModel.errorMessage, "Should set error for no results")
        XCTAssertTrue(viewModel.metarDisplays.isEmpty)
    }

    // MARK: - Error Handling Tests

    /// When the network call fails, the Interactor should catch the error
    /// and set a user-friendly error message.
    func testFetchMETAR_networkError_setsError() async {
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .failure(METARServiceError.httpError(statusCode: 500))

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertNotNil(viewModel.errorMessage, "Should set error on network failure")
        XCTAssertTrue(viewModel.metarDisplays.isEmpty, "Should not have display data on error")
        XCTAssertFalse(viewModel.isLoading, "Should stop loading after error")
    }

    // MARK: - Loading State Tests

    /// Verify that isLoading is set to false after a successful fetch.
    func testFetchMETAR_success_stopsLoading() async {
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .success([makeSampleMETARData()])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertFalse(viewModel.isLoading)
    }

    /// Verify that isLoading is set to false even after a failed fetch.
    func testFetchMETAR_failure_stopsLoading() async {
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .failure(METARServiceError.invalidResponse)

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertFalse(viewModel.isLoading)
    }

    // MARK: - Input Formatting Tests

    /// Verify the Interactor uppercases the airport code before sending
    /// it to the service.
    func testFetchMETAR_lowercaseInput_uppercasesBeforeFetch() async {
        viewModel.airportCode = "kmci"
        mockService.stubbedResult = .success([makeSampleMETARData()])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(mockService.lastRequestedIds, "KMCI", "Should uppercase the airport code")
    }

    /// Verify the service receives the correct comma-separated IDs.
    func testFetchMETAR_multipleAirports_sendsCommaSeparatedIds() async {
        viewModel.airportCode = "kmci, kjfk"
        mockService.stubbedResult = .success([])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(mockService.lastRequestedIds, "KMCI, KJFK")
    }

    // MARK: - Service Interaction Tests

    /// Verify the service is called exactly once per fetch.
    func testFetchMETAR_callsServiceOnce() async {
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .success([makeSampleMETARData()])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(mockService.fetchMETARCallCount, 1)
    }

    /// Verify previous results are cleared before a new fetch.
    func testFetchMETAR_clearsPreviousResults() async {
        // First fetch
        viewModel.airportCode = "KMCI"
        mockService.stubbedResult = .success([makeSampleMETARData()])
        await sut.fetchMETAR(viewModel: viewModel)
        XCTAssertEqual(viewModel.metarDisplays.count, 1)

        // Second fetch — should clear first result before fetching
        viewModel.airportCode = "KJFK"
        mockService.stubbedResult = .success([])
        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertTrue(viewModel.metarDisplays.isEmpty, "Previous results should be cleared")
    }

    // MARK: - Formatting Tests
    //
    // These test the Interactor's formatting logic indirectly by checking
    // the display model output. Each formatter is a pure function, so
    // we can verify it through the display model.

    func testFormatting_temperature() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(temp: 25.6, dewp: 13.9)
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        let display = viewModel.metarDisplays.first
        XCTAssertEqual(display?.temperature, "25.6°C / 78.1°F")
        XCTAssertEqual(display?.dewPoint, "13.9°C / 57.0°F")
    }

    func testFormatting_wind() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(wdir: 210, wspd: 15, wgst: 23)
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        let display = viewModel.metarDisplays.first
        XCTAssertEqual(display?.wind, "210° at 15 kts, gusting 23 kts")
    }

    func testFormatting_windNoGust() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(wdir: 180, wspd: 10, wgst: nil)
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        let display = viewModel.metarDisplays.first
        XCTAssertEqual(display?.wind, "180° at 10 kts")
    }

    func testFormatting_visibility() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(visib: .string("10+"))
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        let display = viewModel.metarDisplays.first
        XCTAssertEqual(display?.visibility, "10+ SM")
    }

    func testFormatting_visibilityNumeric() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(visib: .number(5.0))
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        let display = viewModel.metarDisplays.first
        XCTAssertEqual(display?.visibility, "5 SM")
    }

    func testFormatting_flightCategory() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(fltCat: "VFR")
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(viewModel.metarDisplays.first?.flightCategory, "VFR")
    }

    func testFormatting_clearSkies() async {
        viewModel.airportCode = "KMCI"
        let data = makeSampleMETARData(cover: "CLR", clouds: [])
        mockService.stubbedResult = .success([data])

        await sut.fetchMETAR(viewModel: viewModel)

        XCTAssertEqual(viewModel.metarDisplays.first?.cloudCover, "Clear (CLR)")
    }

    // MARK: - Test Helpers
    //
    // Factory method for creating test data. Uses default values for all
    // fields so individual tests only need to specify the fields they care about.
    // This keeps tests focused and readable.

    private func makeSampleMETARData(
        icaoId: String = "KMCI",
        name: String = "Kansas City Intl, MO, US",
        temp: Double? = 25.6,
        dewp: Double? = 13.9,
        wdir: Int? = 210,
        wspd: Int? = 15,
        wgst: Int? = 23,
        visib: StringOrNumber? = .string("10+"),
        altim: Double? = 1015,
        fltCat: String? = "VFR",
        cover: String? = "CLR",
        clouds: [CloudLayer]? = [],
        rawOb: String? = "METAR KMCI 211853Z 21015G23KT 10SM CLR 26/14 A2997",
        reportTime: String? = "2026-04-21T19:00:00.000Z"
    ) -> METARData {
        METARData(
            icaoId: icaoId,
            name: name,
            receiptTime: nil,
            obsTime: nil,
            reportTime: reportTime,
            temp: temp,
            dewp: dewp,
            wdir: wdir,
            wspd: wspd,
            wgst: wgst,
            visib: visib,
            altim: altim,
            slp: nil,
            fltCat: fltCat,
            cover: cover,
            clouds: clouds,
            metarType: "METAR",
            rawOb: rawOb,
            lat: 39.2975,
            lon: -94.7309,
            elev: 308
        )
    }
}
