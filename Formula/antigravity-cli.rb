class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.0-6289397793030144/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.0"
  sha256 "48ec5889ee33eddf43da9c7cd74b60765a68c367d1c38f9219b3111ba5177915"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "22c9434cd975f85e56cc820091fcea129df80e7b91aad484648f8d4ff3c00aab"
    sha256 cellar: :any_skip_relocation, tahoe: "873ce5e31873376757da87e3561c06022e0f4d213334783f80058d37c5c94a4d"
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
