class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.21-6662629461196800/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.21"
  sha256 "ca6cfe6b56f4a151da33772b29df55b17c634df5a417463f78aaac9c29bf2be1"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "43f3e3c2a9c1cbd299c99aaef9d68f1ed7caf500cc7aa2cd9e8aecabd000639a"
    sha256 cellar: :any_skip_relocation, tahoe: "8d7128f6b9f5290e19127f2458e2f8c3d17f1e68f24fa5ddfb2c83ea1d9e4ee6"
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
