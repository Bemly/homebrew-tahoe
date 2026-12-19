class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.1-5833254750781440/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.1"
  sha256 "09c458affd73bce52fb1336bd94795401dfafa2c8dbadb176ce48df89072b5a2"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7907ef5afafb98158f235fa4969ffdc75b1c7c9e4b679e7d9a4ba37c6ff9c09f"
    sha256 cellar: :any_skip_relocation, tahoe: "8d52aa5668a7846ecea0190eada8600537401f36f5ee2ada027ae737c1e10211"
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
