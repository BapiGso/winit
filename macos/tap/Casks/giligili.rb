cask "giligili" do
  arch arm: "arm64", intel: "x64"

  version "0.1.24"
  sha256 arm:   "d80ea6f305c71fefb401117009eab3c7cb700f9f55401b8d1f03db8d5737be6c",
         intel: "a2190d01788756b072be4d510b53bba279a1ab22d4a048812ecf4c447cdc77c2"

  url "https://github.com/mengdehong/GiliGili/releases/download/v#{version}/giligili-macos-#{arch}.dmg"
  name "GiliGili"
  desc "Third-party Bilibili desktop client"
  homepage "https://github.com/mengdehong/GiliGili"

  livecheck do
    url :url
    strategy :github_latest
  end

  app "GiliGili.app"
end
