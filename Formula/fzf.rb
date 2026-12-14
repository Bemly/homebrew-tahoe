class Fzf < Formula
  desc "Command-line fuzzy finder"
  homepage "https://github.com/junegunn/fzf"
  url "https://github.com/junegunn/fzf/releases/download/v0.76.0/fzf-0.76.0-darwin_amd64.tar.gz"
  sha256 "bd9bda839b8c317845f3e1175cf061ec5c2ddf20a29211b3785a866538814bba"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "30cea9006f4e8727ab54965044ac61aa246a4bb12ad46d7e1ce72becd8af79ca"
    sha256 cellar: :any_skip_relocation, tahoe: "ad3942f31d2a1219bcacf00f7a8c1fd6ae84a5f948c2a8d268b29b22d0f874f1"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "fzf"
  end

  test do
    assert_match "0.75.0", shell_output("#{bin}/fzf --version")
  end
end
