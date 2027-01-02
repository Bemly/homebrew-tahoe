class Starship < Formula
  desc "Cross-shell prompt for astronauts"
  homepage "https://starship.rs/"
  url "https://github.com/starship/starship/releases/download/v1.28.2/starship-x86_64-apple-darwin.tar.gz"
  sha256 "00723cdcff66d3c1ac6328848b7a1b56c2a6efbfc4adae9878a1425c9dac6709"
  license "ISC"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "24f7f5856ed41d3268017a0b5d63679a159cb1974db0cacd85a51c7a73ceed89"
    sha256 cellar: :any_skip_relocation, tahoe: "ee70f7f85873f22a5ed136f0d2e8210fc61af049923ddbf45d32720c7a4d2050"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "starship"
    generate_completions_from_executable(bin/"starship", "completions")
  end

  test do
    ENV["STARSHIP_CONFIG"] = ""
    assert_equal "❯ ", shell_output("#{bin}/starship module character")
  end
end
