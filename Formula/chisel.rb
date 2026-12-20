class Chisel < Formula
  desc "Fast TCP/UDP tunnel over HTTP(S), Intel x86_64 build for macOS Tahoe"
  homepage "https://github.com/jpillora/chisel"
  # 上游官方 darwin_amd64 裸二进制（gzip 单文件，gunzip -N 还原为 chisel）。
  # 版本号由 brew 从 URL 扫描得出，不重复声明 version（否则 audit 判为冗余）。
  url "https://github.com/jpillora/chisel/releases/download/v1.13.1/chisel_1.13.1_darwin_amd64.gz"
  sha256 "88f5bc1907629a2e001596ded6885802bda1904fbfdd6ab84503f9c702219c6e"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "5a396a17f81e443fd56856eaecb8ce9eb3e2032653385a062e5abacfae210367"
    sha256 cellar: :any_skip_relocation, tahoe: "1e137d45cd6fa5635e97ccce1ad84737d786296dd833f7da926abb3fd66ddf53"
  end

  # bottle do 块不要手填：由 bottle.yml 制瓶后自动写回（见 AGENTS.md §4 / §8）。

  # 本 tap 只收录 Intel(x86_64) + macOS 26(Tahoe) 及以上可用的二进制。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    # gzip 内是单文件、无顶层目录；gunzip -N 按头里的原名还原为 chisel。
    # 通配兜底，防止上游改名导致 fetch 后文件名与预期不符。
    bin.install Dir["chisel*"].fetch(0) => "chisel"
    chisel = bin/"chisel"
    # gunzip 不还原执行位（解出 0644），而 bin.install 按源文件 exec 位决定
    # 0555/0444——不 chmod 就装出个不可执行文件（frida-server/yt-dlp 同例）。
    chmod 0555, chisel

    # 1) 必须是 Intel x86_64 原生二进制，防止误装 arm64 包。
    #    校验放在 install 里：brew 6 已把 post_install 废弃为声明式的
    #    post_install_steps（跑不了 file(1) + odie 这类断言，见
    #    FormulaAudit/InstallSteps），老 DSL 会触发 odeprecated。
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", chisel.to_s)
    unless file_out.include?("x86_64")
      odie <<~EOS
        架构校验失败：#{chisel} 不是 x86_64 二进制。
        file(1) 报告：#{file_out.strip}
      EOS
    end

    # 2) 版本自检（sha256 已校验过压缩包，此处兜底确认公式版本号没写错）
    version_out = Utils.safe_popen_read(chisel.to_s, "--version")
    unless version_out.include?(version.to_s)
      opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}"
    end

    ohai "chisel #{version} 安装完成（x86_64 原生）"
  end

  def caveats
    <<~EOS
      chisel 是单二进制（client / server 同体），直接取自 jpillora/chisel 官方发布包。

      注意：homebrew/core 另有一个同名但完全无关的 chisel（Facebook 的 LLDB
      命令集），两者共用 #{HOMEBREW_PREFIX}/Cellar/chisel，不能同时安装。
      如已装过 core 版，请先卸载：
        brew uninstall chisel

      典型用法（服务端与客户端是同一个二进制）：
        chisel server --reverse --port 8080
        chisel client http://<server>:8080 R:8080:localhost:80

      SOCKS5 代理模式：
        chisel server --socks5 --port 8080
        chisel client http://<server>:8080 socks
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/chisel --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/chisel")
  end
end
