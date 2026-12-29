class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.5-6320729260687360/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.5"
  sha256 "012984681c8126407a1ee3aa1499b25fbe18e564aa7aa8e750544e932e588a45"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "898880483c95c701e5c128bc5a59450e4b389494d8cc3e7f4a09b8d077b9bfa2"
    sha256 cellar: :any_skip_relocation, tahoe: "6cfdddc3731147238bc11f664d52c69946b2b851d5d82d40c50bdbd0b6ec8f74"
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
