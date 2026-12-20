class Starship < Formula
  desc "Cross-shell prompt for astronauts"
  homepage "https://starship.rs/"
  url "https://github.com/starship/starship/releases/download/v1.28.1/starship-x86_64-apple-darwin.tar.gz"
  sha256 "d889ede64e6adfc030c3c096ba876f36ac2f9ccbf65e77a97541720ebb300f7e"
  license "ISC"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "0df2b40d61c29542cb94e51a707c33edfeedb326e5e00180c0c50c6f4a85c759"
    sha256 cellar: :any_skip_relocation, tahoe: "d42b9ddf950e7703924d7a7606dd14ee83530c1f037491440f13d2b5bc8ac40b"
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
