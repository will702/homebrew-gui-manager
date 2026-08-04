# Agent guidelines — Homebrew Manager

## Goals

Help maintain a **native macOS SwiftUI** GUI that shells out to the official Homebrew CLI. Prefer clarity, safety confirmations, and performance (avoid dumping huge JSON into the UI).

## Do

- Edit feature code under `HomebrewManagerPackage/Sources/HomebrewManagerFeature/`
- Keep `BrewService` as the single brew facade; use `CommandRunner` for process I/O
- Use quiet mode for bulk/read commands; stream only user-facing mutate ops
- Require confirmation sheets for uninstall / cleanup / autoremove / untap / services stop
- Keep App Sandbox **disabled** in entitlements (brew needs it)
- Run `xcodebuild` / package script after substantive changes
- Update README / llms.txt when features or layout change materially

## Don't

- Don't parse `/opt/homebrew/Cellar` as the primary data source
- Don't auto-install Homebrew
- Don't enable App Sandbox without an XPC helper design
- Don't commit `dist/`, `.derivedData/`, or secrets
- Don't add Mac App Store claims while sandbox is off

## Style

- SwiftUI + Observation (`@Observable`); macOS 14+ APIs
- Native HIG: NavigationSplitView, Table, system materials — not web-dashboard chrome
- Concise user-facing copy; show exact brew commands before destructive runs

## Verify

```bash
xcodebuild -workspace HomebrewManager.xcworkspace -scheme HomebrewManager -destination 'platform=macOS' build
xcodebuild -workspace HomebrewManager.xcworkspace -scheme HomebrewManager -destination 'platform=macOS' test
```
