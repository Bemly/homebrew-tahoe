class Pandoc < Formula
  desc "Swiss-army knife of markup format conversion"
  homepage "https://pandoc.org/"
  # 版本号由 brew 从 URL 路径段与文件名扫描得出（3.14），不重复声明 version。
  url "https://github.com/jgm/pandoc/releases/download/3.14/pandoc-3.14-x86_64-macOS.zip"
  sha256 "891708579061e7b1c1a6ce0df30ebb3cb2b6d0ca045ed3c8554ab830c1e0c270"
  license "GPL-2.0-or-later"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "bb7b92fa86b7ac1a9bdec3ace831114174948509d58fa63653ac7620e74b7932"
    sha256 cellar: :any_skip_relocation, tahoe: "2efc684a7b738ce4474a04e8806f9c69391639467e37b14a3cfef08de0fcbf0a"
  end

  # 上游 zip 是 thin x86_64 原生二进制（+ Lua 脚本 stub 与 man 页），只依赖系统库，
  # 零 brew 依赖。core 的 pandoc 构建依赖 ghc/cabal-install，Intel Tahoe 无瓶会
  # 源码编译；这里直接取官方 Intel 预编译包。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    # brew 解压后自动下降进入唯一顶层目录 pandoc-3.14-x86_64/，用 ** 兼容两种情形。
    bin.install Dir["**/bin/pandoc"].fetch(0)
    man1.install Dir["**/share/man/man1/*.1"]

    # pandoc-lua / pandoc-server 上游是 6 字节 stub（仅换行），不安装。
    exe = bin/"pandoc"
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", exe.to_s)
    odie "架构校验失败：#{exe} 不是 x86_64 二进制（#{file_out.strip}）" unless file_out.include?("x86_64")

    version_out = Utils.safe_popen_read(exe.to_s, "--version")
    opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}" unless version_out.include?(version.to_s)

    ohai "pandoc #{version} 安装完成（Intel x86_64 原生）"
  end

  def caveats
    <<~EOS
      pandoc 已安装为上游官方 Intel x86_64 预编译二进制，零 brew 依赖。

      与 homebrew/core 的 pandoc 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/pandoc，
      不能同时安装。从 core 版切换过来：
        brew uninstall pandoc && brew install #{full_name}
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/pandoc --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/pandoc")
    assert_equal "<p>Hello</p>\n", shell_output("echo Hello | #{bin}/pandoc -f markdown -t html")
  end
end
