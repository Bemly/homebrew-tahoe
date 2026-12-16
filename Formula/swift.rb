class Swift < Formula
  desc "Open-source Swift toolchain (official macOS package, repackaged)"
  homepage "https://swift.org/"
  url "https://download.swift.org/swift-6.4.4-release/xcode/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE-osx.pkg"
  sha256 "8ecb914aee986ea04776d845a1c9409293ff125e212945763bb6890756c005e1"
  license "Apache-2.0"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "fc0988340d441bd37a3cc85d4dbe563028da2187388cf362df4de2915d7467b6"
    sha256 cellar: :any, tahoe: "b74320de800765762adfc3d4b3995432ef1836f0cc5282235e0b068fbe46d886"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    pkg = Dir["*.pkg"].fetch(0)
    stage = buildpath/"swift-stage"
    system "pkgutil", "--expand-full", pkg, stage
    payload = Dir[stage/"*-osx-package.pkg/Payload"].fetch(0)
    toolchain = libexec/"toolchain"
    toolchain.install Dir[File.join(payload, "usr", "*")]
    # 工具链 bin 里有 clang/lldb 等，link 到 prefix/bin 会撞其它公式；
    # 只暴露 swift/swiftc，走 exec 脚本保证 @rpath 按真实路径解析。
    %w[swift swiftc].each { |name| bin.write_exec_script toolchain/"bin"/name }
  end

  test do
    assert_match "6.4.2", shell_output("#{bin}/swift --version 2>&1")
  end
end
