class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.4-4620199824064512/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.4"
  sha256 "9429e0cc40d6c7cca1318101afb1896cfd5ac841b27ae7100b5293fa034ef5d7"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "79e5bb85e827684f571316bfe2380a85150a0c5cc9d0c3bdc2ddee7e43e5d10b"
    sha256 cellar: :any_skip_relocation, tahoe: "4a843ae0dfdb19abb6974bf02c2bd0e0143913e849005ece696f4b9fd9b12086"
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
