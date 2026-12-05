class Z3 < Formula
  desc "High-performance theorem prover"
  homepage "https://github.com/Z3Prover/z3"
  # 文件名里的 osx-13.3 会让 brew 扫成 "13.3"，必须显式声明真实版本
  url "https://github.com/Z3Prover/z3/releases/download/z3-5.5.0/z3-5.5.0-x64-osx-13.3.zip"
  version "5.5.0"
  sha256 "20039fc7c6d9298da5deca1bee8d2f38a5ab820080fbaa9b3df02875f2c286f1"
  license "MIT"
  compatibility_version 5

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "bf863f6600b19a01eb9eddd27c3263b6eb1c64e41cae9b47acbd1f8bd8567c80"
    sha256 cellar: :any, tahoe: "dcd2f3f7da0575123b0e5693a7eabdf79055b7f4c8aba52a3bb0a0c5ff80761f"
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
