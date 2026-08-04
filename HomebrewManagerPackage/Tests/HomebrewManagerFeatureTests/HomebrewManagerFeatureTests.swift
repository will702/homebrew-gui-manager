import Foundation
import Testing
@testable import HomebrewManagerFeature

@Test func decodeInstalledFormulaeJSON() throws {
    let json = """
    {
      "formulae": [
        {
          "name": "git",
          "full_name": "git",
          "tap": "homebrew/core",
          "desc": "Distributed revision control system",
          "homepage": "https://git-scm.com",
          "versions": { "stable": "2.55.0", "head": "HEAD", "bottle": true },
          "dependencies": ["pcre2"],
          "build_dependencies": ["pkgconf"],
          "caveats": "Some caveats",
          "installed": [
            {
              "version": "2.55.0",
              "used_options": [],
              "built_as_bottle": true,
              "poured_from_bottle": true,
              "time": 123,
              "installed_on_request": true
            }
          ],
          "linked_keg": "2.55.0",
          "pinned": false,
          "outdated": false,
          "deprecated": false,
          "disabled": false
        }
      ],
      "casks": [
        {
          "token": "basictex",
          "full_token": "basictex",
          "tap": "homebrew/cask",
          "name": ["BasicTeX"],
          "desc": "Compact TeX",
          "homepage": "https://example.com",
          "version": "2026.0301",
          "installed": "2026.0301",
          "pinned": false,
          "outdated": false,
          "caveats": null,
          "deprecated": false,
          "disabled": false
        }
      ]
    }
    """.data(using: .utf8)!

    let decoded = try JSONDecoder().decode(BrewInfoResponse.self, from: json)
    #expect(decoded.formulae.count == 1)
    #expect(decoded.casks.count == 1)
    #expect(decoded.formulae[0].name == "git")
    #expect(decoded.formulae[0].installedVersion == "2.55.0")

    let packages = decoded.formulae.map(InstalledPackage.init(formula:))
        + decoded.casks.map(InstalledPackage.init(cask:))
    #expect(packages.count == 2)
    #expect(packages[0].kind == .formula)
    #expect(packages[1].kind == .cask)
    #expect(packages[1].name == "basictex")
}

@Test func decodeOutdatedJSON() throws {
    let json = """
    {
      "formulae": [
        {
          "name": "ffmpeg",
          "installed_versions": ["8.1.1"],
          "current_version": "8.1.2_1",
          "pinned": false,
          "pinned_version": null
        }
      ],
      "casks": [
        {
          "name": "visual-studio-code",
          "installed_versions": ["1.0.0"],
          "current_version": "1.1.0",
          "pinned": false,
          "pinned_version": null
        }
      ]
    }
    """.data(using: .utf8)!

    let decoded = try JSONDecoder().decode(BrewOutdatedResponse.self, from: json)
    let items = decoded.formulae.map(OutdatedPackage.init(formula:))
        + decoded.casks.map(OutdatedPackage.init(cask:))
    #expect(items.count == 2)
    #expect(items[0].currentVersion == "8.1.2_1")
    #expect(items[1].kind == .cask)
}

@Test func parseServicesList() {
    let output = """
    Name              Status User File
    nginx             started willson ~/Library/LaunchAgents/homebrew.mxcl.nginx.plist
    postgresql@16     none
    redis             stopped
    """
    let services = ManagedService.parseList(output)
    #expect(services.count == 3)
    #expect(services[0].name == "nginx")
    #expect(services[0].isRunning)
    #expect(services[1].status == "none")
    #expect(!services[1].isRunning)
}

@Test func parseDependencyTree() {
    let output = """
    ffmpeg
    ├── lame
    ├── libvpx
    └── x264
        └── gettext
    """
    let roots = DependencyNode.parseTree(output)
    #expect(roots.count == 1)
    #expect(roots[0].name == "ffmpeg")
    #expect(roots[0].children.count == 3)
    #expect(roots[0].children[2].name == "x264")
    #expect(roots[0].children[2].children.count == 1)
    #expect(roots[0].children[2].children[0].name == "gettext")
}

@Test func brewPathResolverFindsCandidates() {
    // At least one of the default paths or PATH may exist on developer machines;
    // the resolver itself should not crash and should return nil for nonsense paths.
    let missing = BrewPathResolver.resolve(customPath: "/this/path/does/not/exist/brew")
    #expect(missing == nil)
}
