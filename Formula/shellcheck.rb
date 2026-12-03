class Shellcheck < Formula
  desc "Static analysis and lint tool, for (ba)sh scripts"
  homepage "https://www.shellcheck.net/"
  # 版本号由 brew 从 URL 路径段 /download/v0.12.0/ 与文件名扫描得出（0.12.0），
  # 不重复声明 version（否则 audit 判冗余）。
  url "https://github.com/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.x86_64.tar.xz"
  sha256 "31b90f7479ff233e612e5a30b8120bd16194bc7453e9dfdbec40328ad791850a"
  license "GPL-3.0-or-later"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7f4bf5eb98da44c4a7675a56db99d3d7ba82194d0bce9282e4c9d88d695cdc58"
    sha256 cellar: :any_skip_relocation, tahoe: "2799355760fec7d8d9be46f78858ffc320d07086ff8521d3b9db77207881dd47"
  end

  # 上游 xz 包是 thin x86_64 裸二进制（只依赖系统库，零 brew 依赖），
  # 顶层单目录 shellcheck-v<ver>/ 内含二进制 + LICENSE + README + man 页。
  # core 的 shellcheck 构建依赖 ghc/cabal-install/pandoc，Intel Tahoe 无瓶会源码编译；
  # 这里直接取上游官方 Intel 预编译包，切断整条 Haskell 工具链。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install Dir["**/shellcheck"].fetch(0)
    man1.install Dir["**/shellcheck.1"]
    doc.install Dir["**/LICENSE.txt"], Dir["**/README.txt"]

    exe = bin/"shellcheck"
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", exe.to_s)
    odie "架构校验失败：#{exe} 不是 x86_64 二进制（#{file_out.strip}）" unless file_out.include?("x86_64")

    version_out = Utils.safe_popen_read(exe.to_s, "--version")
    opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.grep(/^version:/).first.to_s.strip}" unless version_out.include?(version.to_s)

    ohai "shellcheck #{version} 安装完成（Intel x86_64 原生）"
  end

  def caveats
    <<~EOS
      shellcheck 已安装为上游官方 Intel x86_64 预编译二进制，零 brew 依赖。

      与 homebrew/core 的 shellcheck 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/shellcheck，
      不能同时安装。从 core 版切换过来：
        brew uninstall shellcheck && brew install #{full_name}
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/shellcheck --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/shellcheck")
    (testpath/"test.sh").write <<~SH
      #!/bin/sh
      echo "hello"
    SH
    assert_empty shell_output("#{bin}/shellcheck #{testpath}/test.sh")
  end
end
