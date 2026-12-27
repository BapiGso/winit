cask "masir" do
  arch arm: "arm64", intel: "amd64"

  version "0.1.14"
  sha256 arm:   "f822972e813f5e9ec57c30e8595ec948d32340cc1d56aaadb192b0eea874e79b",
         intel: "e73e7656d6f310f35919ff5ea74c2960b199bf8a980f7a33579bd859438bc255"

  url "https://github.com/Gozargah/Masir/releases/download/v#{version}/masir-desktop-darwin-#{version}-#{arch}.dmg"
  name "Masir"
  desc "Desktop and CLI client for xray-core"
  homepage "https://github.com/Gozargah/Masir"

  livecheck do
    url :url
    strategy :github_latest
  end

  app "Masir.app"
  binary "#{appdir}/Masir.app/Contents/Resources/bin/masir"
end
