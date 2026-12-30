class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.6-5246849309868032/darwin-x64/cli_mac_x64.tar.gz"
  version "1.6.6"
  sha256 "8e247dba19afeb5a7e2939e4ea731f95647787f956a3c4a35ffe104e2ae0bbbe"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7830fa9adae6365253bfb4e7993d5cc14cbb5f1b399b48283fa42d4da751e7b2"
    sha256 cellar: :any_skip_relocation, tahoe: "4cc2ddb74506c16380705537ad9a5f1477a0cedd2f109ba6ec4d54259b2d38d6"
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
