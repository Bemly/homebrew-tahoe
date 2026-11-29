class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.20-6722198040346624/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.20"
  sha256 "57f24d7068cf49f023759a3f930cd9aabc40e973b754d300d2a7191bbec1e13a"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "5ed5eea0744e5b2245bfcb3216cd11d5fe63a634c4f76048fa280a0046f15e35"
    sha256 cellar: :any_skip_relocation, tahoe: "9701f5d2bf0416b9001c8938c840aa28662c1777d974d6679b088639d8b51f6b"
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
