class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.3-6436761342181376/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.3"
  sha256 "15081ec762ded9a3557a212fe5940aed6ebe2324d3f1b3a8c4a1adcb5de00f64"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "5cb725f50f2f685540bd3ae7218954910677a7c6597a95c27d85b62bd5226efa"
    sha256 cellar: :any_skip_relocation, tahoe: "3bb2ec047cc5499277b1eaa0ff9ad6b5f00d9226a646a9a6044c2b9ee0426438"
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
