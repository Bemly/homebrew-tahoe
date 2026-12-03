class FreeroutingCli < Formula
  desc "Freerouting PCB autorouter (command-line interface)"
  homepage "https://github.com/freerouting/freerouting"
  # 版本号由 brew 从 URL 路径段 /download/v2.6.0/ 与文件名扫描得出（2.6.0），
  # 不重复声明 version（否则 audit 判冗余）。
  url "https://github.com/freerouting/freerouting/releases/download/v2.6.0/freerouting-cli-2.6.0-macos-x64.tar.gz"
  sha256 "f10fc56f6a3683a1de179707713e6604da7422ab0b9d16ba53b10a4d7c763ee5"
  license "GPL-3.0-or-later"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "08c57079aa658206d37ed943dd697ff5a22f234a53766b399d6b4562f4f766b8"
    sha256 cellar: :any_skip_relocation, tahoe: "0d5a2090b15d1f2c5361edd4431bfd60152de874c06108a57b655fd11e51da6d"
  end

  # 上游 CLI 是 thin x86_64 裸二进制，自带 Java 运行时（约 50MB），
  # 只依赖系统库，零 brew 依赖（无需 ghc/openjdk）。GitHub 同名 GUI 桌面版
  # 走 Casks/freerouting.rb；core 未收录 freerouting。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "freerouting-cli"

    exe = bin/"freerouting-cli"
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", exe.to_s)
    odie "架构校验失败：#{exe} 不是 x86_64 二进制（#{file_out.strip}）" unless file_out.include?("x86_64")

    # 上游 CLI 无 --version（会报 unknown argument 但仍打印版本），用 --help 首行做兜底。
    version_out = Utils.safe_popen_read(exe.to_s, "--help")
    opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}" unless version_out.include?(version.to_s)

    ohai "freerouting-cli #{version} 安装完成（Intel x86_64 原生，自带运行时）"
  end

  def caveats
    <<~EOS
      freerouting-cli 已安装为上游官方 Intel x86_64 预编译包，自带 Java 运行时，
      不需要另外安装 openjdk。用法：
        freerouting-cli -de MyBoard.dsn -do MyBoard.ses

      图形界面版请装：`brew install --cask bemly/tahoe/freerouting`。
      两者独立，不冲突。
    EOS
  end

  test do
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/freerouting-cli")
    assert_match version.to_s, shell_output("#{bin}/freerouting-cli --help 2>&1")
  end
end
