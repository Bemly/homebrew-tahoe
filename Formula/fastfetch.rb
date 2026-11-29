class Fastfetch < Formula
  desc "Neofetch-like system info tool (Intel x86_64 for macOS Tahoe)"
  homepage "https://github.com/fastfetch-cli/fastfetch"
  # 版本号由 brew 从 URL 扫描得出，不重复声明 version（否则 audit 判为冗余）
  url "https://github.com/fastfetch-cli/fastfetch/releases/download/2.72.0/fastfetch-macos-universal.tar.gz"
  sha256 "6da1b4fc3bc6276f962cd2d10ff237e1ddc2d356a5da8908db8208e330faa415"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7726487d9a78b099f404724b8dfa67f2a2888ce67bd97365d62092261d1a7403"
    sha256 cellar: :any_skip_relocation, tahoe: "636c4ddd92e99d904e1018108a8880b1970347ce566d63ccf74c9440fe36d8f1"
  end

  # 上游 2.70.0 起 macOS 只发布 universal 包（x86_64 + arm64 fat binary），
  # 安装前由 post_install 强制校验为 x86_64 原生，防止误装纯 arm64。

  # 本 tap 只收录 Intel(x86_64) + macOS 26(Tahoe) 及以上可用的二进制。
  # Homebrew 官方不为 Tahoe 构建 x86_64 bottle，这里直接引用上游官方发布包。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  # 上游 tar.gz 解压后是单一顶层目录 fastfetch-macos-universal/usr/...，
  # brew 会自动下降进入该目录，因此下面用 ** 通配、不硬编码顶层目录名。
  def install
    bin.install Dir["**/usr/bin/fastfetch"].fetch(0)
    # flashfetch 是 fastfetch 的 neofetch 风格别名二进制，一并安装（若存在）
    flash = Dir["**/usr/bin/flashfetch"].first
    bin.install flash if flash

    # presets：fastfetch 默认从可执行文件同级 ../share/fastfetch/presets 读取
    presets = Dir["**/usr/share/fastfetch/presets"].first
    (share/"fastfetch").install presets if presets

    man1.install Dir["**/usr/share/man/man1/*.1"]
    bc = Dir["**/usr/share/bash-completion/completions/fastfetch"].first
    bash_completion.install bc if bc
    zc = Dir["**/usr/share/zsh/site-functions/_fastfetch"].first
    zsh_completion.install zc if zc
    fc = Dir["**/usr/share/fish/vendor_completions.d/fastfetch.fish"].first
    fish_completion.install fc if fc
    license = Dir["**/usr/share/licenses/fastfetch/LICENSE"].first
    doc.install license if license

    # 安装后架构与版本自检（放在 install 尾部，brew 6+ 已废弃 def post_install）
    ff = bin/"fastfetch"

    # 必须是 Intel x86_64 原生二进制，防止误装 arm64 包
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", ff.to_s)
    unless file_out.include?("x86_64")
      odie <<~EOS
        架构校验失败：#{ff} 不是 x86_64 二进制。
        file(1) 报告：#{file_out.strip}
      EOS
    end

    # 版本自检（sha256 已校验过压缩包，此处兜底确认公式版本号没写错）
    version_out = Utils.safe_popen_read(ff.to_s, "--version")
    unless version_out.include?("fastfetch #{version}")
      opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}"
    end

    ohai "fastfetch #{version} 安装完成（x86_64 原生）"
  end

  def caveats
    <<~EOS
      fastfetch 已安装为 Intel(x86_64) 原生二进制，直接取自 GitHub 官方发布包。

      常用：
        fastfetch            # 默认输出
        fastfetch -c neofetch   # 用内置 neofetch 风格预设

      与 homebrew/core 的 fastfetch 同名，二者不能同时 link。切换来源：
        用本 tap：brew unlink fastfetch && brew link --overwrite #{full_name}
        用 core ：brew unlink #{full_name} && brew link fastfetch
    EOS
  end

  test do
    assert_match "fastfetch", shell_output("#{bin}/fastfetch --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/fastfetch")
  end
end
