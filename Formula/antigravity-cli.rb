class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.23-4790387785728000/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.23"
  sha256 "c71caa59a73d76a3fe06062dfed8ed3772366f76716d70f3933aadc109a7650f"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "d8c0fddaaf3e60462fa1f501a964e7ea2a5b2100ab7875374ae8ba52938a3194"
    sha256 cellar: :any_skip_relocation, tahoe: "e44614f08587cd17c6cea9970baf36fa0255cf9a7444dd8edddcc5095e189c8d"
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
