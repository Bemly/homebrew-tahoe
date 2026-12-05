class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.25-4542227695927296/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.25"
  sha256 "bd2b65c41a0d5790f162de3b47b5769612d2919a264ef0115aa7eada95fe4782"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "87067f04da3c2047946ffff3f82ec6728db08235e0eb59a9054438fc8ea2a709"
    sha256 cellar: :any_skip_relocation, tahoe: "047c1702b6067872df13cf920bc4b853051249970e3487e54c333fdea8f7b969"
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
