class Fzf < Formula
  desc "Command-line fuzzy finder"
  homepage "https://github.com/junegunn/fzf"
  url "https://github.com/junegunn/fzf/releases/download/v0.77.0/fzf-0.77.0-darwin_amd64.tar.gz"
  sha256 "92b032c369b1170cb11bb6794b22587c5b5f9526b199d61c03f64738cf393a46"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "87ea7f93b488943e740beaf7de4160cc64b2b4d9607e5553965629996c231599"
    sha256 cellar: :any_skip_relocation, tahoe: "37455a70ba12afa91d64a07c3086327beffc9d9770a500cfa0bd147b5c327e6f"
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
