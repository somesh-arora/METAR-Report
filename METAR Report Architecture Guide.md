# Building a METAR Report App from Scratch — Architecture & Approach Guide

**Date:** 2026-04-21
**Author:** Somesh Arora
**Status:** Living Document

---

## Table of Contents

1. [Philosophy — Why Architecture Matters for a "Simple" App](#1-philosophy)
2. [Choosing the Architecture: MVVMI](#2-choosing-the-architecture)
3. [Planning the Feature — What Do We Need?](#3-planning-the-feature)
4. [Build Order — File by File](#4-build-order)
5. [Step 1: Data Models (METARData.swift)](#5-step-1-data-models)
6. [Step 2: Networking Layer (METARService.swift)](#6-step-2-networking-layer)
7. [Step 3: ViewModel (METARViewModel.swift)](#7-step-3-viewmodel)
8. [Step 4: Interactor Protocol & Implementation (METARInteractor.swift)](#8-step-4-interactor)
9. [Step 5: View (METARView.swift)](#9-step-5-view)
10. [Step 6: Builder (METARBuilder.swift)](#10-step-6-builder)
11. [Step 7: App Entry Point (METAR_ReportApp.swift)](#11-step-7-app-entry-point)
12. [Step 8: Mocks (MockMETARInteractor.swift, MockMETARService.swift)](#12-step-8-mocks)
13. [Step 9: Unit Tests (METARInteractorTests.swift)](#13-step-9-unit-tests)
14. [Architecture Decisions Log](#14-architecture-decisions-log)
15. [Lessons Learned — Swift 6 Compiler & ObservableObject](#15-lessons-learned)
16. [Final Project Structure](#16-final-project-structure)
17. [What's Next — Scaling the App](#17-whats-next)

---

## 1. Philosophy — Why Architecture Matters for a "Simple" App

It's tempting to build a METAR lookup app as a single `ContentView` with an `@State` property and a `URLSession.shared.data(from:)` call right in the button action. That works — for about a week. Then you want to add:

- A second API call (TAF forecasts)
- Search history
- Unit tests
- A Widget extension

Without architecture, each addition turns into spaghetti. With architecture, each addition is a new file in an existing pattern.

**The goal is not to write more code. The goal is to write code that's easy to change.**

---

## 2. Choosing the Architecture: MVVMI

We chose **MVVMI (Model-View-ViewModel-Interactor)** because it solves three problems that MVVM alone doesn't:

| Problem with plain MVVM | How MVVMI solves it |
|---|---|
| ViewModels become bloated with business logic, networking, formatting, and analytics | The **Interactor** owns all logic. The ViewModel becomes a thin state container. |
| Business logic runs on the main thread (in a `@MainActor` ViewModel) | The Interactor runs **off the main thread**. Only state assignment happens on main. |
| ViewModels are hard to test because they mix state and logic | The Interactor is **protocol-typed and injectable** — swap in a mock for tests. |

### The Four Roles

```
┌─────────┐  observes state  ┌──────────────┐  mutates via setters  ┌──────────────┐
│  View   │ <────────────── │  ViewModel   │ <──────────────────── │  Interactor  │
│         │ ── user actions → │              │                      │              │
│         │                  └──────────────┘                      │              │
│         │ ── lifecycle (onAppear, button tap) ─────────────────→ │              │
└─────────┘                                                        └──────────────┘
                                                                         │
                                                                   uses services,
                                                                   APIs, formatters
```

| Role | Responsibility | Contains Logic? |
|---|---|---|
| **Model** | Data structures (DTOs, display models) | No |
| **View** | UI layout, forwards user actions | No |
| **ViewModel** | Holds `@Published` state, exposes setters | No |
| **Interactor** | Networking, formatting, validation, error handling | **Yes — all of it** |
| **Builder** | Wires dependencies together | No |

---

## 3. Planning the Feature — What Do We Need?

Before writing any code, we map out what the feature requires:

### User Story
> As a pilot, I want to enter an airport code and see the latest METAR weather report, so I can make go/no-go decisions.

### Requirements
1. Text field for entering ICAO airport code(s)
2. Fetch METAR data from the Aviation Weather API
3. Display formatted weather data (temperature, wind, visibility, clouds, etc.)
4. Handle errors gracefully (invalid code, network failure)
5. Support multiple airports (comma-separated)
6. Color-coded flight category badge (VFR/MVFR/IFR/LIFR)

### API
- **Endpoint:** `https://aviationweather.gov/api/data/metar?ids=KMCI&format=json`
- **Method:** GET
- **Response:** JSON array of METAR objects

### Layers We Need

```
┌─────────────────────────────────────────────┐
│  View Layer                                 │
│  METARView.swift — SwiftUI UI              │
│  METARBuilder.swift — Assembly              │
│  METAR_ReportApp.swift — Entry point       │
├─────────────────────────────────────────────┤
│  ViewModel Layer                            │
│  METARViewModel.swift — State container    │
├─────────────────────────────────────────────┤
│  Interactor Layer                           │
│  METARInteractor.swift — Business logic    │
├─────────────────────────────────────────────┤
│  Networking Layer                           │
│  METARService.swift — API calls            │
├─────────────────────────────────────────────┤
│  Model Layer                                │
│  METARData.swift — DTOs + display models   │
├─────────────────────────────────────────────┤
│  Test Infrastructure                        │
│  MockMETARInteractor.swift                 │
│  MockMETARService.swift                    │
│  METARInteractorTests.swift                │
└─────────────────────────────────────────────┘
```

---

## 4. Build Order — File by File

The order matters. Each file depends only on files created before it, so you can build and verify incrementally. Here's the order we follow:

| Step | File | Why This Order? |
|---|---|---|
| 1 | `Models/METARData.swift` | Foundation. Everything else depends on knowing the data shape. |
| 2 | `Networking/METARService.swift` | Needs models to decode into. No other dependencies. |
| 3 | `ViewModel/METARViewModel.swift` | Needs display model from step 1. No logic, just state declarations. |
| 4 | `Interactor/METARInteractor.swift` | Needs service (step 2) and ViewModel (step 3). This is where all logic lives. |
| 5 | `Views/METARView.swift` | Needs ViewModel (step 3) and Interactor protocol (step 4). |
| 6 | `METARBuilder.swift` | Needs all concrete types to wire together. |
| 7 | `METAR_ReportApp.swift` | Needs the Builder (step 6). |
| 8 | `Mocks/Mock*.swift` | Needs the protocols from steps 2 and 4. |
| 9 | `METARInteractorTests.swift` | Needs mocks (step 8) and concrete Interactor (step 4). |

### Why Bottom-Up?

We build from the **bottom of the dependency tree upward**:

```
Models (no dependencies)
  ↑
Service (depends on Models)
  ↑
ViewModel (depends on Models)
  ↑
Interactor (depends on Service + ViewModel)
  ↑
View (depends on ViewModel + Interactor protocol)
  ↑
Builder (depends on everything)
  ↑
App (depends on Builder)
```

This means:
- **Every file compiles when you create it** (no forward references)
- **You can test each layer in isolation** before building the next
- **You discover API design issues early** (e.g., "this model needs a different field") before the UI depends on it

---

## 5. Step 1: Data Models (METARData.swift)

**Location:** `Models/METARData.swift`

### What We Create

Two distinct model types:

1. **`METARData`** — The API response DTO (Data Transfer Object)
2. **`METARDisplayModel`** — The UI-facing model with pre-formatted strings

### Why Two Models?

This is the most important architectural decision in the model layer.

```
API returns:                    View displays:
─────────────                   ──────────────
temp: 25.6        ──────→       temperature: "25.6°C / 78.1°F"
wdir: 210         ──────→       wind: "210° at 15 kts, gusting 23 kts"
wspd: 15
wgst: 23
visib: "10+"      ──────→       visibility: "10+ SM"
```

If we put formatting logic in the View's `body`, it runs on the main thread on **every re-render**. By pre-formatting in the Interactor (off the main thread), the View just renders strings.

### Key Design Decisions

- **`StringOrNumber` enum:** The API returns visibility as either a string (`"10+"`) or a number (`10`). Rather than letting `Decodable` crash on type mismatch, we handle the ambiguity in the model layer with a custom `Decodable` type.
- **All fields optional (except `icaoId`):** METAR reports can have missing data (e.g., no wind gust, no cloud layers). Making fields optional means the decoder never crashes on partial data.
- **`METARDisplayModel` conforms to `Equatable`:** Required for SwiftUI list diffing and for deduplicating property wrapper updates.
- **`METARDisplayModel` conforms to `Identifiable`:** Required for `ForEach` in SwiftUI. We use `icaoId` as the stable identity.

---

## 6. Step 2: Networking Layer (METARService.swift)

**Location:** `Networking/METARService.swift`

### What We Create

1. **`METARServiceProtocol`** — Abstract interface for fetching METAR data
2. **`METARService`** — Production implementation using `URLSession`
3. **`METARServiceError`** — Custom error enum with user-friendly messages

### Why a Protocol?

The Interactor depends on `METARServiceProtocol`, not `METARService`. This means:
- **Tests** inject `MockMETARService` with stubbed responses
- **Previews** can use a mock that returns instant data
- **The implementation can change** (different API, caching layer) without touching business logic

### Key Design Decisions

- **`URLSession` is injected via init:** Even the HTTP session is replaceable for tests.
- **`URLComponents` for URL building:** Safely handles encoding special characters in query parameters.
- **Custom error types:** `METARServiceError` provides meaningful messages for each failure mode (bad URL, HTTP error, invalid response) instead of exposing raw `URLError` to the user.
- **Returns `[METARData]`, not `Result`:** We use Swift's native `throws` instead of `Result` at the service layer. The Interactor wraps the call in `do/catch` for error handling.

---

## 7. Step 3: ViewModel (METARViewModel.swift)

**Location:** `ViewModel/METARViewModel.swift`

### What We Create

A `@MainActor`-isolated `ObservableObject` with `@Published` properties and setter methods.

### Key Design Decisions

- **`@MainActor` on the class:** Guarantees all state mutations happen on the main thread. SwiftUI observes `@Published` properties on the main thread — mutating from a background thread causes crashes.
- **Setter methods (not direct property access):** When the Interactor calls `viewModel.setIsLoading(true)`, the compiler verifies this is dispatched to `@MainActor`. Direct property assignment (`viewModel.isLoading = true`) from a non-isolated context bypasses this check.
- **No logic in setters:** A setter does one thing — assigns the value. Formatting, validation, and transformation happen in the Interactor.
- **No logic in init:** The initializer only sets default values. Data fetching and subscriptions belong in the Interactor's lifecycle methods.
- **`[METARDisplayModel]` array (not single optional):** Supports multiple airport results from comma-separated queries.

### The ViewModel Is Intentionally Boring

If your ViewModel has `if` statements, `switch` cases, `for` loops, or `try/catch` blocks, the logic should move to the Interactor. The ViewModel is a **state container**, not a **state machine**.

---

## 8. Step 4: Interactor Protocol & Implementation (METARInteractor.swift)

**Location:** `Interactor/METARInteractor.swift`

### What We Create

1. **`METARInteractable`** — Protocol defining the Interactor's public contract
2. **`METARInteractor`** — Implementation with all business logic

### This Is Where ALL the Logic Lives

The Interactor handles:
- **Input validation:** Is the airport code empty?
- **Input formatting:** Uppercase the airport code, trim whitespace
- **Network orchestration:** Call the service, handle the response
- **Data transformation:** Convert `METARData` (API) → `METARDisplayModel` (UI)
- **Error handling:** Catch network errors, set user-friendly messages
- **State management:** Set loading/error/success states on the ViewModel

### Key Design Decisions

- **Protocol-based:** The View is generic over `METARInteractable`, enabling mock injection for previews and tests.
- **Dependencies injected via init:** The Interactor receives `METARServiceProtocol` — it doesn't create its own service. This is Dependency Injection.
- **No logic in init:** Only assigns stored properties. Data fetching goes in explicit action methods.
- **Pure formatting functions:** Each formatter (`formatTemperature`, `formatWind`, etc.) is a small, pure function. Pure functions are trivially testable.
- **Clears input field after fetch:** Provides clear feedback that the request was submitted and disables the fetch button.

### The Formatting Pipeline

```
METARData (API response)
    │
    ├── icaoId: "KMCI"              → icaoId: "KMCI"
    ├── temp: 25.6                  → temperature: "25.6°C / 78.1°F"
    ├── wdir: 210, wspd: 15, wgst: 23 → wind: "210° at 15 kts, gusting 23 kts"
    ├── visib: .string("10+")       → visibility: "10+ SM"
    ├── altim: 1015                 → altimeter: "29.98 inHg (1015.0 hPa)"
    ├── fltCat: "VFR"              → flightCategory: "VFR"
    ├── cover: "CLR", clouds: []    → cloudCover: "Clear (CLR)"
    └── reportTime: "2026-04-..."   → observationTime: "Apr 21, 2026, 7:00 PM UTC"
                                         │
                                         ▼
                                  METARDisplayModel (UI-ready)
```

---

## 9. Step 5: View (METARView.swift)

**Location:** `Views/METARView.swift`

### What We Create

A generic SwiftUI struct that renders ViewModel state and delegates all actions to the Interactor.

### Key Design Decisions

- **Generic over `<Interactor: METARInteractable>`:** The View doesn't know whether it's using the real Interactor or a mock. This enables previews and tests.
- **`@StateObject` (not `@ObservedObject`):** The View owns the ViewModel and Interactor — they're created once and survive view re-evaluations.
- **Closure-based init for `@StateObject`:** SwiftUI evaluates `init` multiple times during rendering. `@StateObject` creates the object only on the first evaluation. Using `@autoclosure` prevents creating throwaway instances.
- **No formatting in `body`:** The View renders pre-formatted strings from `METARDisplayModel`. No `.formatted()`, no `String(format:)`, no date formatting in the view hierarchy.
- **Color mapping for flight categories:** VFR=green, MVFR=blue, IFR=red, LIFR=purple. This is purely presentational mapping (known enum → known color), which is acceptable in the View layer.
- **Extracted sub-views as computed properties:** `searchBar`, `loadingView`, `errorView`, `metarCard`, etc. Keeps `body` clean and each piece independently readable.

### What the View Does NOT Do

- ❌ Format data
- ❌ Validate input
- ❌ Make network calls
- ❌ Handle errors
- ❌ Transform models
- ❌ Contain business logic

### What the View DOES Do

- ✅ Read ViewModel state
- ✅ Render UI based on state
- ✅ Forward user actions to the Interactor
- ✅ Map known enums to colors/icons (presentational only)

---

## 10. Step 6: Builder (METARBuilder.swift)

**Location:** `METARBuilder.swift`

### What We Create

A static factory enum that wires all dependencies together.

### Key Design Decisions

- **`enum` not `class`:** Enums with no cases can't be instantiated. This makes the intent clear — it's a namespace for factory methods.
- **`@MainActor`:** Required because it creates SwiftUI views.
- **No logic:** No conditionals, no branching, no data transforms. Just wire and return.
- **Creates the service internally:** In a DI-managed app, the service would come from a Component. For this standalone app, we create it here.

### Why Not Just Create Everything in the App?

The Builder is the **composition root** — the single place where the dependency graph is assembled. This means:
- If you want to swap `METARService` for a caching wrapper, you change **one file**
- If you add a new dependency (e.g., analytics), you add it **here**, not in the View
- The `App` struct remains trivially simple

---

## 11. Step 7: App Entry Point (METAR_ReportApp.swift)

**Location:** `METAR_ReportApp.swift`

### What We Create

A minimal `@main` struct that calls the Builder.

### Key Design Decision

The App struct has **zero knowledge** of ViewModels, Interactors, or Services. It calls `METARBuilder.build()` and displays the result. If the entire architecture changes, this file doesn't.

---

## 12. Step 8: Mocks (MockMETARInteractor.swift, MockMETARService.swift)

**Location:** `Mocks/`

### What We Create

1. **`MockMETARInteractor`** — No-op Interactor for SwiftUI previews
2. **`MockMETARService`** — Configurable service for unit tests

### Key Design Decisions

- **`#if DEBUG` wrapping:** Mocks are stripped from release builds — zero impact on app size.
- **Call tracking:** Properties like `fetchMETARCallCount` let tests verify the right methods were called.
- **Stubbable results:** `MockMETARService.stubbedResult` lets tests configure success/failure responses.
- **Convention:** Named `Mock<Protocol>` not `<Protocol>Mock`.

---

## 13. Step 9: Unit Tests (METARInteractorTests.swift)

**Location:** `METAR ReportTests/METARInteractorTests.swift`

### What We Test

We test the **Interactor** because it owns all business logic. We do NOT test:
- The View (use previews and snapshot tests for that)
- The ViewModel (it has no logic — just setters)
- The Service (it's a thin URLSession wrapper; test it with integration tests)

### Test Categories

| Category | What We Verify |
|---|---|
| **Validation** | Empty input sets error, doesn't call service |
| **Success** | Valid response sets display models on ViewModel |
| **Multi-airport** | Comma-separated codes produce multiple display models |
| **No results** | Empty API response sets error message |
| **Network error** | Service failure sets user-friendly error |
| **Loading state** | isLoading is false after success AND failure |
| **Input formatting** | Lowercase input is uppercased before API call |
| **Formatting** | Temperature, wind, visibility are correctly formatted |

### Testing Pattern

```swift
// 1. Arrange — configure the mock
mockService.stubbedResult = .success([testData])

// 2. Act — call the Interactor
await sut.fetchMETAR(viewModel: viewModel)

// 3. Assert — check ViewModel state
XCTAssertEqual(viewModel.metarDisplays.count, 1)
```

---

## 14. Architecture Decisions Log

| # | Decision | Rationale | Alternatives Considered |
|---|---|---|---|
| 1 | MVVMI over plain MVVM | Separates business logic from state, enables off-main-thread execution | MVVM (ViewModel too bloated), TCA (overkill for this app) |
| 2 | Two model types (DTO + Display) | Decouples API shape from UI, all formatting in Interactor | Single model with computed properties (mixes concerns) |
| 3 | Protocol-based service | Enables mock injection for tests and previews | Concrete class (not testable without network) |
| 4 | Generic View over Interactor protocol | Swappable interactors for previews/tests | Concrete Interactor type (no preview mocks) |
| 5 | Builder as static enum | Clear factory pattern, can't be accidentally instantiated | Init-based (creates ambiguity about ownership) |
| 6 | `@StateObject` with `@autoclosure` | Prevents duplicate object creation during view re-evaluation | `@ObservedObject` (doesn't own the object) |
| 7 | `StringOrNumber` for visibility | Handles API inconsistency (string vs number) at the model layer | Force-cast (crashes), always-string (loses type info) |
| 8 | Setter methods on ViewModel | Compile-time `@MainActor` thread safety verification | Direct property access (no compiler checks) |
| 9 | Array of display models | Supports multi-airport queries with no architecture change | Single optional (requires architecture change later) |
| 10 | Clear input after fetch | Provides feedback, disables button, prepares for next search | Keep input (less clear that fetch happened) |

---

## 15. Lessons Learned — Swift 6 Compiler & ObservableObject

Even with **Swift Language Version set to 5.0**, Xcode's Swift 6 compiler toolchain enforces some concurrency rules. We encountered a specific issue:

### The Problem

```
error: type 'METARInteractor' does not conform to protocol 'ObservableObject'
```

`ObservableObject` requires a `nonisolated` `objectWillChange` publisher. When a class conforms to `ObservableObject` through a protocol constraint (like our `METARInteractable: ObservableObject`), the Swift 6 compiler can't auto-synthesize the publisher.

### The Fix

Explicitly declare the publisher with `import Combine`:

```swift
import Combine

final class METARInteractor: METARInteractable, ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    // ...
}
```

### Important Caveat

When you declare `objectWillChange` manually, `@Published` properties are **disconnected** from it. They no longer auto-fire notifications. This means:

- Properties using `@Published` (like `airportCode` for TextField binding) still work for SwiftUI bindings
- But other properties need manual `objectWillChange.send()` calls, OR
- Keep `@Published` on all properties and accept that the manual publisher is just satisfying the protocol

For the ViewModel (`@MainActor` class), `@Published` works correctly without a manual publisher because `@MainActor` isolation is compatible when the class directly conforms to `ObservableObject`.

---

## 16. Final Project Structure

```
METAR Report/
├── METAR_ReportApp.swift              # App entry point — calls Builder
├── METARBuilder.swift                 # Assembly layer — wires dependencies
│
├── Models/
│   └── METARData.swift                # API DTO + Display model + StringOrNumber
│
├── Networking/
│   └── METARService.swift             # Protocol + URLSession implementation
│
├── ViewModel/
│   └── METARViewModel.swift           # @MainActor state container with setters
│
├── Interactor/
│   └── METARInteractor.swift          # Protocol + implementation (ALL logic)
│
├── Views/
│   └── METARView.swift                # Generic SwiftUI view
│
├── Mocks/
│   ├── MockMETARInteractor.swift      # For previews & tests (#if DEBUG)
│   └── MockMETARService.swift         # For unit tests (#if DEBUG)
│
└── Tests/
    └── METARInteractorTests.swift     # Business logic tests
```

### File Count: 9 files (+ 1 test file)

Each file has a single responsibility. You can explain any file's purpose in one sentence:

| File | One-Sentence Purpose |
|---|---|
| `METARData` | Defines the API response shape and the UI display shape |
| `METARService` | Makes HTTP requests to the Aviation Weather API |
| `METARViewModel` | Holds the published state that the View renders |
| `METARInteractor` | Contains all business logic: validation, fetching, formatting, error handling |
| `METARView` | Renders ViewModel state and delegates actions to the Interactor |
| `METARBuilder` | Wires ViewModel, Interactor, and Service together |
| `METAR_ReportApp` | Calls the Builder and displays the root view |
| `MockMETARInteractor` | No-op Interactor for previews |
| `MockMETARService` | Configurable service stub for tests |
| `METARInteractorTests` | Verifies business logic with mock dependencies |

---

## 17. What's Next — Scaling the App

### Adding a New Feature (e.g., TAF Forecasts)

Follow the same pattern:
1. `TAFData.swift` — DTO + display model
2. `TAFService.swift` — Protocol + implementation
3. `TAFViewModel.swift` — State container
4. `TAFInteractor.swift` — Protocol + implementation
5. `TAFView.swift` — Generic view
6. `TAFBuilder.swift` — Assembly

### Extracting to SPM Packages

When the app grows to 3+ features, extract each into a local Swift Package per the feature-package-structure guide:

```
METARReport/
├── App/                          # Main app target
├── Features/
│   ├── METARFeature/            # SPM package
│   │   ├── Package.swift
│   │   ├── Sources/
│   │   └── Tests/
│   └── TAFFeature/              # SPM package
│       ├── Package.swift
│       ├── Sources/
│       └── Tests/
└── Foundation/
    └── Networking/               # Shared networking SPM package
```

### Adding the MVVMI Framework

To get the full benefits described in the MVVMI guide (automatic lifecycle management, Workers, modal safety), you would:

1. Add the `MVVMI` framework package
2. Have `METARInteractor` extend `TaskAwareInteractor<METARViewModel>`
3. Use `addTask` for lifecycle-bound async work
4. Use `.bind(observer:viewModel:)` in the View
5. Replace `@Published` with `@CustomPublished` for deduplication
6. Use `ViewModelWithModals` if the feature presents sheets

This removes all the Swift 6 `ObservableObject` workarounds since the framework handles them internally.
