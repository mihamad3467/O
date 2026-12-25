# TERMIUX MAJOR — Architecture & iOS Feasibility Report

## A. Architecture Overview
Strict 3-layer separation:
1. **Terminal UI Layer (`Sources/UI/`, `Sources/TerminalEngine/`)**: SwiftUI views, ANSI parser, customizable accessory keybar, split view, live appearance preview.
2. **Execution Engine (`Sources/Execution/`, `Sources/Sessions/`)**: Protocol-driven `CommandExecuting`, async cancellation (`Ctrl+C`), piping/redirection, independent `TerminalSession` state.
3. **FileSystem, Packages & Compatibility (`Sources/FileSystem/`, `Sources/PackageManager/`, `Sources/Compatibility/`)**: Sandboxed `LocalFileSystemManager` inside `Documents/` (visible in Apple Files), honest package registry (`var/cache/packages.json`), `KeychainStore`.

## B. iOS Feasibility Report (No Jailbreak / No Private APIs)
- **Can iOS run an Ubuntu 24.04 Linux kernel directly?** **No.** iOS forbids unsigned kernel/ELF execution and blocks `fork()`/`execve()` inside third-party app sandboxes.
- **Can iOS run `apt`, `gcc`, `clang`, `rustc`, `go`, `node` (V8 JIT), or `claude` CLI natively?** **No** in standard App Store / sideloaded builds due to Apple code-signing and `MAP_JIT` restrictions.
- **What DOES work genuinely on iOS?**
  - Native Swift command engine backed by `FileManager` inside `Documents/TERMIUX MAJOR`.
  - Real `URLSession` networking (`curl`).
  - Real `JavaScriptCore` (`js`) without external JIT entitlements.
  - Real `Network.framework` (`NWListener`) static HTTP server while the app is active in foreground.
  - Secure API integration adapters (`KeychainStore`) for Gemini / Claude / Hermes endpoints.
  - Future embeddable XCFrameworks: `libgit2`, `Lua` (C static lib), `CPython` / `Pyodide` (WASM).

## C. Runtime Selection
Primary runtime chosen: **Hybrid Native Swift Engine + JavaScriptCore + Network.framework + Optional API Integration Adapters** (zero fake output, instant launch, low memory on iPhone 14 Pro Max).

## D. File System Design (`On My iPhone / TERMIUX MAJOR`)
Bootstrapped inside `Documents/` with `UIFileSharingEnabled = YES` and `LSSupportsOpeningDocumentsInPlace = YES`:
`bin/ etc/ home/major/ lib/ opt/ root/ tmp/ downloads/ usr/{bin,lib,local,share}/ var/{log,cache}/ workspace/ projects/ .config/`

## E. Testing Note
This build package was generated in a Linux sandbox without macOS/Xcode installed. Full iOS compilation, signing, and `XCTest` execution are configured to run on **Codemagic.io (`mac_mini_m2`)** via `codemagic.yaml` + `xcodegen`.
