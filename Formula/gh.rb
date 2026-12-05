class Gh < Formula
  desc "GitHub CLI (Intel x86_64 build for macOS Tahoe)"
  homepage "https://cli.github.com/"
  # 版本号由 brew 从 URL 扫描得出，不重复声明 version（否则 audit 判为冗余）
  url "https://github.com/cli/cli/releases/download/v2.106.1/gh_2.106.1_macOS_amd64.zip"
  sha256 "58e9120d5a62718d5e9f467478e58177fe27a5764c421181742bcd10d961a5ba"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "4397843605f100fa05304b11cb961159fdf79c2ea36812e8c37ca4a437a5edb3"
    sha256 cellar: :any_skip_relocation, tahoe: "8912132df7d0505db713fc704ec6564968655574f94cd9fdc35577643c7a8c89"
  end

  # 本 tap 只收录 Intel(x86_64) + macOS 26(Tahoe) 及以上可用的二进制。
  # Homebrew 官方不为 Tahoe 构建 x86_64 bottle，所以这里直接引用上游官方发布包。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  # 与 homebrew/core 的 gh 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/gh，
  # 不能同时 link。安装后如需切换见 caveats。

  def install
    # 实测：brew 解压 zip 后会自动下降进入其中唯一的顶层目录，
    # 因此 install 的 CWD 已经是 gh_<version>_macOS_amd64/。
    # 这里用 ** 通配，无论 brew 是否下降都能命中，避免硬编码目录名。
    bin.install Dir["**/bin/gh"].fetch(0)
    man1.install Dir["**/share/man/man1/*.1"]

    license = Dir["**/LICENSE"].first
    doc.install license if license

    # 安装后架构与版本自检（放在 install 尾部，brew 6+ 已废弃 def post_install）
    gh = bin/"gh"

    # 1) 必须是 Intel x86_64 原生二进制，防止误装 arm64 包
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", gh.to_s)
    unless file_out.include?("x86_64")
      odie <<~EOS
        架构校验失败：#{gh} 不是 x86_64 二进制。
        file(1) 报告：#{file_out.strip}
      EOS
    end

    # 2) 隔离属性无需处理：brew 在下载阶段已清掉 com.apple.quarantine
    #    （实测装完 xattr -l 为空；且文件是 0555，手动 xattr -d 反而会 EACCES）

    # 3) 版本自检（sha256 已校验过压缩包，此处兜底确认公式版本号没写错）
    version_out = Utils.safe_popen_read(gh.to_s, "--version")
    unless version_out.include?("gh version #{version}")
      opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}"
    end

    ohai "gh #{version} 安装完成（x86_64 原生）"
  end

  def caveats
    <<~EOS
      gh 已安装为 Intel(x86_64) 原生二进制，直接取自 GitHub 官方发布包。

      启用命令补全：
        bash     echo 'eval "$(#{opt_bin}/gh completion -s bash)"' >> ~/.bash_profile
        zsh      echo 'eval "$(#{opt_bin}/gh completion -s zsh)"' >> ~/.zshrc
        fish     #{opt_bin}/gh completion -s fish > ~/.config/fish/completions/gh.fish

      首次使用请先登录：
        gh auth login

      与 homebrew/core 的 gh 同名，二者不能同时 link。切换来源：
        用本 tap：brew unlink gh && brew link --overwrite #{full_name}
        用 core ：brew unlink #{full_name} && brew link gh
    EOS
  end

  test do
    assert_match "gh version #{version}", shell_output("#{bin}/gh --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/gh")
  end
end
