# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

LLM Calculator is a SwiftUI multiplatform app (iOS 26.1, macOS 26.1, visionOS 26.1) with no external dependencies. Build via Xcode or:

```bash
xcodebuild -project "SelfHostLLM Calculator.xcodeproj" -scheme "SelfHostLLM Calculator" -destination 'platform=iOS Simulator,name=iPhone 16e' build
```

Note: The Xcode project and folder are still named "SelfHostLLM Calculator" for bundle ID / install continuity. The user-facing display name is "LLM Calculator".

No test targets exist yet. No linter or formatter is configured.

## Architecture

**Single-screen app.** `ContentView` gates on onboarding (single welcome screen), then shows `DashboardView` directly (no tab bar).

**Data flow:** `HFAPIClient.fetchTopGGUF()` → `ModelRepository` (top popular + downloaded) → `DashboardViewModel` (@Observable) → `DashboardView`.

**Key patterns:**
- `@Observable` for ViewModels (`DashboardViewModel`)
- Swift `actor` for thread-safe services (`HFAPIClient`, `HFSearchCache`, `GGUFHeaderReader`)
- `@MainActor` singletons for shared state (`ModelRepository`, `DownloadManager`, `HardwareDetector`)
- Offline-first: cached `[HFModel]` JSON in Documents → background remote refresh. Stale cache served when network fails.

**Core computation:** `CalculatorEngine` is a pure struct — `modelMemoryGB = GGUF file size` (no formula). KV-cache is exact if GGUF header metadata is available (downloaded models), or estimated as ~15-25% of file size for browsed models. Compatibility: green (<80% memory), orange (80-100%), red (>100%), gray (size unknown).

**Device detection:** `HardwareDetector` uses OS-reported values only — device name from `Host.current().localizedName` (macOS) or `UIDevice.current.model` (iOS), RAM from `ProcessInfo.physicalMemory`, category from OS/UIKit idiom. No chip identification, no lookup tables, no device catalog. The device card shows "DeviceName (RAMGB)" + "X GB Unified Memory".

**Model selection:** Tapping a repo row → `HFModelDetailView` sheet (device-aware, shows best file + all files collapsible + context window picker + "View on Hugging Face" link).

Context window defaults to 8K in the list; adjustable per model in the detail sheet.

## Project Structure

- `Core/Models/` — Data types: `AIModel` (GGUF-file-backed), `AppleDevice`, `Quantization`, `HFModel`, `DownloadedModel`, `GGUFQuantizationMapper`
- `Core/Services/` — Business logic: `CalculatorEngine`, `ModelRepository`, `GGUFHeaderReader`, `DownloadManager`, `HardwareDetector`
- `Data/Remote/` — `HFAPIClient` (actor), network layer
- `Data/Local/` — `HFSearchCache` (actor)
- `Features/Dashboard/` — `DashboardView`, `DashboardViewModel` (unified single screen)
- `Features/HFBrowser/` — `HFModelDetailView` (detail sheet), `DownloadsView`, `DownloadProgressView`
- `Features/Onboarding/` — single-screen welcome onboarding
- `Design/Theme/` — `AppTheme.swift` (spacing, typography, colors, shadows, modifiers)
- `Design/Components/` — Reusable views: `GlassCard`, `CompatibilityBadge`, `MemoryGaugeView`, `HelpTooltip`

Note: `DownloadsView` and `DownloadProgressView` are not currently connected to the UI but remain compiled. `DownloadManager` is still used by `ModelRepository` for downloaded model merging.

## File Sync

The Xcode project uses `PBXFileSystemSynchronizedRootGroup` — new Swift files added under `SelfHostLLM Calculator/` are automatically included in the build. No manual pbxproj edits needed.

## Design System

The app uses a lightweight card-based design (not glassmorphism). Key principles:
- **Cards:** Solid `Color(.secondarySystemGroupedBackground)` fill + single subtle shadow. No blur/materials on content cards.
- **Buttons:** `TactileButtonStyle` — solid accent fill + `scaleEffect(0.97)` press feedback.
- **Shadows:** One shadow max per element. Presets: `subtle` (radius 2), `medium` (radius 4), `deep` (radius 8).
- **Animations:** Only on state changes. No 30fps loops, no infinite animations. Two spring presets: `quick` (0.35s) and `standard` (0.50s).
- **Gradients:** Accent/brand emphasis only (`.gradientText()`), 1-2 per screen max.
- **Status colors:** Mint (fits), orange (tight), red (won't fit), gray (size unknown) — solid fills, not glowing.

The `.deepGlass()` modifier name is kept for backward compat but applies the lightweight card style.

## Tone & Copy

Target audience: people who already know and use local AI. They don't need convincing.
- No pitch language ("the future of AI", "we believe", "take control")
- No references to specific chip names (M-series, A-series) since chip detection was removed
- No "self-hosting" language
- Tone: confident, knowledgeable, minimal — like a well-made Apple utility

## HF Integration & Data Flow

- **Top popular:** `HFAPIClient.fetchTopGGUF(limit: 20)` fetches top downloads on launch; published via `ModelRepository.topPopularRepos`.
- **Background refresh:** `ModelRepository.backgroundRefresh()` fetches top-20, saves to cache, and publishes to `topPopularRepos`.
- **File sizes:** `HFAPIClient.fetchDetail(repoId:)` calls both `/api/models/{repoId}` and `/api/models/{repoId}/tree/main`; merges `lfs.size` from tree into siblings. Called lazily on detail sheet open.
- **Hugging Face API:** `GET /api/models?library=gguf&sort=downloads&full=true` (top popular), `?search={q}&...` (search), `GET /api/models/{repoId}` + `/tree/main` (detail with sizes).
- **GGUF quant mapping:** `GGUFQuantizationMapper` extracts quant label from filename and maps to `Quantization` enum bucket.
- **Downloads:** go to `~/Documents/SelfHostLLM/Models/{safeRepoId}/{filename}`. After download, `GGUFHeaderReader` reads the binary header for exact architecture metadata.
- **Downloaded models:** auto-register in `downloaded_models.json`, merge into `ModelRepository` with GGUF-header-backed `AIModel` instances.
- **Search results:** cached 24h in `~/Documents/SelfHostLLM/SearchCache/` with SHA-256 filename keys.
- **Cache:** merged repo list saved to `~/Documents/SelfHostLLM/hf_repos_cache.json`. Served on cold launch for instant offline display.
- **Empty state:** no network + no cache → empty repo list, search bar still functional.

## macOS

- App sandbox is enabled with `com.apple.security.network.client` entitlement for outbound HTTP.
- Window default size: 1100x700. Content constrained to maxWidth 760.
- Settings window contains General + About tabs.
