cask "homebrew-manager" do
  version "1.0.0"
  sha256 "112fdf30f96a0ced390bbd9d83b29981f1844d11ee53b2770de0b8fb62b1cb77"

  url "https://github.com/will702/homebrew-gui-manager/releases/download/v#{version}/HomebrewManager-#{version}.dmg"
  name "Homebrew Manager"
  desc "Native macOS GUI for Homebrew package maintenance"
  homepage "https://github.com/will702/homebrew-gui-manager"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"

  app "Homebrew Manager.app"

  zap trash: [
    "~/Library/Preferences/com.willson.HomebrewManager.plist",
  ]

  caveats <<~EOS
    Homebrew Manager is not notarized. On first launch you may need to:
      Right-click the app → Open

    Or install with:
      brew install --cask --no-quarantine homebrew-manager
  EOS
end
