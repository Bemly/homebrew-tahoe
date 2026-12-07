class Starship < Formula
  desc "Cross-shell prompt for astronauts"
  homepage "https://starship.rs/"
  url "https://github.com/starship/starship/releases/download/v1.28.0/starship-x86_64-apple-darwin.tar.gz"
  sha256 "bd4eca9c15938f848002e8c87b33d5a6eb15d4126e20049482bbd1186623a55c"
  license "ISC"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "d812c5ded39cf570b8444a44182ddb7e12b093ba825c0c6c79aba813bdccbf6a"
    sha256 cellar: :any_skip_relocation, tahoe: "53454f74c3e6774173ef7486e8128595ac7d07096acd24f4797feeee10f26bf5"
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
