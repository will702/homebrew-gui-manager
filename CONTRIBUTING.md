# Contributing to Homebrew Manager

Thanks for helping improve a native Homebrew GUI for macOS.

## Development setup

1. macOS 14+, Xcode 16+
2. Homebrew installed (`brew --version`)
3. Clone and open the workspace:

```bash
git clone https://github.com/will702/homebrew-gui-manager.git
cd homebrew-gui-manager
open HomebrewManager.xcworkspace
```

## Where to change code

| Area | Path |
|------|------|
| UI screens | `HomebrewManagerPackage/Sources/HomebrewManagerFeature/Views/` |
| brew process layer | `.../Brew/` |
| Models | `.../Models/` |
| App entry / assets | `HomebrewManager/` |

## Pull requests

1. Fork and create a branch (`feature/…`, `fix/…`).
2. Keep PRs focused; match existing SwiftUI / brew-facade patterns.
3. Add or update tests under `HomebrewManagerPackage/Tests/` when changing JSON parsing or command parsing.
4. Ensure Debug build succeeds and relevant screens still work against live `brew`.
5. Update `README.md` / `llms.txt` if you add user-visible features.

## Issue reports

Include:

- macOS version, Apple Silicon vs Intel
- `brew --version` and brew prefix (`brew --prefix`)
- Steps to reproduce + console output from the app if relevant

## Code of conduct

Be respectful. Harassment and personal attacks are not welcome. Maintainers may close hostile or spam issues/PRs.

## License

By contributing, you agree your contributions are licensed under the MIT License (see [LICENSE](LICENSE)).
