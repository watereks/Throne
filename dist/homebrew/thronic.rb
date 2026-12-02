cask "thronic" do
  arch arm: "arm64", intel: "amd64"

  version "@VERSION@"
  sha256 arm:   "@SHA256_ARM64@",
         intel: "@SHA256_AMD64@"

  url "https://github.com/throneproj/Throne/releases/download/#{version}/Thronic-#{version}-macos-#{arch}.zip"
  name "Thronic"
  desc "Cross-platform GUI proxy utility powered by sing-box"
  homepage "https://github.com/throneproj/Throne"

  # The app needs macOS 14.4 (Qt 6.12); Homebrew has no minor-version floor, and LSMinimumSystemVersion refuses 14.0-14.3.
  depends_on macos: :sonoma

  app "Thronic/Thronic.app"

  # Releases are ad-hoc signed, not notarized, so Gatekeeper refuses a quarantined first launch.
  postflight_steps do
    run "/usr/bin/xattr",
        args:         ["-dr", "com.apple.quarantine", "{{appdir}}/Thronic.app"],
        print_stderr: false
  end

  zap trash: "~/Library/Preferences/Thronic"

  caveats <<~EOS
    Thronic is not notarized by Apple. This cask removes the quarantine attribute
    from #{appdir}/Thronic.app so that it opens without a Gatekeeper prompt.

    Tun mode asks for your password to make ThronicCore setuid root. Each upgrade
    replaces the app, so Thronic asks again after it.
  EOS
end
