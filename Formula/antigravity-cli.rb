class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.26-5842117080252416/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.26"
  sha256 "c2477381a984705059c66f60e5b89699a2519633242053d4e8f7431add9280c2"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "2c5e3e4311937af584ae7b3a708ff5c00f670ed7fcd20edc3604348c6979a74f"
    sha256 cellar: :any_skip_relocation, tahoe: "a1c65c3eaac0a12bd96d38fd36018b238e594b7dd4ade7b399eba9cc520f9393"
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
