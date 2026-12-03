class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.22-5241614164164608/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.22"
  sha256 "f370a68c102cc68f315c460b7e88770323e252787f20719c783d8ee954bc07de"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "c70488954b65a44e8ac94bfbe9d8966f89cdaf1c0f186e5579d14168f1496faa"
    sha256 cellar: :any_skip_relocation, tahoe: "03de1521a76aeb0c8c1c612c2b219d288976cca3676daf282e7702170b53ab10"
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
