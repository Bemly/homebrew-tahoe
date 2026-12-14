class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.30-6546581994995712/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.30"
  sha256 "3551bf334a3f408a5bf1a208b63968e2fa5e61843d4e55d3e8180c19cc02dcb5"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "db63458ecc8d8cf49068e24e115d6587c2f72e171435f3e40dd129490ef0561e"
    sha256 cellar: :any_skip_relocation, tahoe: "1242fb8c8fbe180e8c4b4c67d4da4090519e1846f301398f01a6d8ccac7026c7"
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
