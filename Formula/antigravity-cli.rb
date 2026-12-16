class AntigravityCli < Formula
  desc "Google Antigravity command-line agent (official Intel macOS binary)"
  homepage "https://antigravity.google/cli"
  url "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.32-6473668667244544/darwin-x64/cli_mac_x64.tar.gz"
  version "1.5.32"
  sha256 "788ffe1d0044d2b927a3764d51abbc60d2a03cb45882489d4f149dfd473db992"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "5ca50c80c18eab03ffcdac20200d664fcdae3603016eb49caff29d4282da8535"
    sha256 cellar: :any_skip_relocation, tahoe: "1e0da6b59cceb4a5059656bd8baed3f935ec0dcbb30b9edd125827210f5a19e5"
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
