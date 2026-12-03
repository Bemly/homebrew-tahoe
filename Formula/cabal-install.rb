class CabalInstall < Formula
  desc "Command-line interface for Cabal and Hackage"
  homepage "https://www.haskell.org/cabal/"
  # 版本号由 brew 从 URL 路径段与文件名扫描得出（3.18.2.0），不重复声明 version。
  url "https://github.com/haskell/cabal/releases/download/cabal-install-v3.18.2.0/cabal-install-3.18.2.0-x86_64-apple-darwin.tar.xz"
  sha256 "23ae56d6b4c98e6564e875d6a1a5b683a54c7102d602d6d43284b3958cbe4878"
  license "BSD-3-Clause"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "0fd13f4ddf10efe4d750c1df30bb43cb827fde628a98fbcb58d6980435fd3b5c"
    sha256 cellar: :any_skip_relocation, tahoe: "50919aa9e17fdcd9827645085885fea54674c7743094a01ec8769cfe159050b3"
  end

  # 上游 xz 包是 thin x86_64 裸二进制（cabal + plan.json），只依赖系统库，
  # 零 brew 依赖——不需要 ghc。core 的 cabal-install 构建依赖 ghc，Intel Tahoe 无瓶
  # 会源码编译（连带 ghc 编译数小时）；这里直接取官方 Intel 预编译包。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "cabal"

    exe = bin/"cabal"
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", exe.to_s)
    odie "架构校验失败：#{exe} 不是 x86_64 二进制（#{file_out.strip}）" unless file_out.include?("x86_64")

    version_out = Utils.safe_popen_read(exe.to_s, "--version")
    opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}" unless version_out.include?(version.to_s)

    ohai "cabal-install #{version} 安装完成（Intel x86_64 原生）"
  end

  def caveats
    <<~EOS
      cabal-install 已安装为上游官方 Intel x86_64 预编译二进制，零 brew 依赖（不含 ghc）。
      首次 `cabal update` 会下载 Hackage 索引；实际编译 Haskell 包仍需另行安装 ghc。

      与 homebrew/core 的 cabal-install 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/cabal-install，
      不能同时安装。从 core 版切换过来：
        brew uninstall cabal-install && brew install #{full_name}
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/cabal --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/cabal")
  end
end
