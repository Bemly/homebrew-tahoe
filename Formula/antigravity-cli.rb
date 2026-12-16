class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.31-6688508300099584/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.31"
  sha256 "a94d2c4f0c5938c9ff7dc729ff0dc19cb6fb29af49c0534f5c99f340a75f69b6"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "01d6fcd838f564d11598ee15b2c07439fff4156795b0bf57589e755aac90f49e"
    sha256 cellar: :any_skip_relocation, tahoe: "1aa50d994084cfc4bae6dc12071966a4186829fbabfcd6bab5a79e37184a9f93"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "antigravity" => "agy"
    chmod 0555, bin/"agy"
  end

  test do
    assert_match "1.5.13", shell_output("#{bin}/agy --version")
  end
end
