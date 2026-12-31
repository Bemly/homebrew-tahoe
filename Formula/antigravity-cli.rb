class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.7-6098544143237120/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.7"
  sha256 "b3849ce9db530a0191da8c5ff6c4a4c58e2a31bb1fe3631dba3af107ac4c8dd5"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "191bec95de28f5c35ee9c3c4d8fabc10ee6032abc86537bae4a4d80e4e4e873b"
    sha256 cellar: :any_skip_relocation, tahoe: "d3beeaa766c046276801b63aef76f6277003eca25bb0d1cd1accf4d1dbf3cb7d"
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
