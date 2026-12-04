class Z3 < Formula
  desc "High-performance theorem prover"
  homepage "https://github.com/Z3Prover/z3"
  # 文件名里的 osx-13.3 会让 brew 扫成 "13.3"，必须显式声明真实版本
  url "https://github.com/Z3Prover/z3/releases/download/z3-5.4.2/z3-5.4.2-x64-osx-13.3.zip"
  version "5.4.2"
  sha256 "0fe76a756f5ed63d2d92a326d3fa97f77db203285ff37722ba14ff9b8fafb3e8"
  license "MIT"
  compatibility_version 5

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "9f0c85fcb0bd87a45e26aa8b6830c5f39558c2183ebc5e6e2599b35f41fd08b8"
    sha256 cellar: :any, tahoe: "cf597a45d960ad46944eedbb26cba698c6f02fa4df811e5bdc0928c34126aac5"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "bin/z3"
    lib.install Dir["bin/libz3*"]
    include.install Dir["include/*"]
  end

  test do
    assert_match "Z3 version 5.3.3", shell_output("#{bin}/z3 -version")
  end
end
