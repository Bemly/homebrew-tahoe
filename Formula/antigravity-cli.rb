class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-5702762789470208/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.2"
  sha256 "a721cb3281d1e503a5e176f2ad6747f163e4a9c89b2293fcc5b2105f1967c2e3"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "a8cd3566fe6b86953e19a11f7417b3f4477780054b74a9b6805f42d8d6fa12cd"
    sha256 cellar: :any_skip_relocation, tahoe: "da092c9e8b36f748dd8d1dfee8fbdfed6e1cb5624f6d3ca70cace6cfd0b0a12f"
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
