class Zoxide < Formula
  desc "Smarter cd command that learns your most-used directories"
  homepage "https://github.com/ajeetdsouza/zoxide"
  # 官方 v0.11.0 的 macOS Intel 预编译包；版本号可从 URL 路径段
  # /download/v0.11.0/ 与文件名扫出，不重复写 version 行（audit 判冗余）。
  url "https://github.com/ajeetdsouza/zoxide/releases/download/v0.11.0/zoxide-0.11.0-x86_64-apple-darwin.tar.gz"
  sha256 "e14c3f17aa93ff5b4478c96ed46fe364b3723a342c8cb2d9255c94b02f75ed76"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "d5b5c336d309783551bc33e672fdcf915fb1637cb96f43e068fc4ca70d283ebe"
    sha256 cellar: :any_skip_relocation, tahoe: "ad3d49e62f9d43513e1a47367a5970aa9c79d51e2ec91195a0bd77a073b0db07"
  end

  # 上游包是 thin x86_64 Mach-O，otool 只引用 libSystem/libiconv，零 brew 依赖；
  # core 有同名公式（0.10.0），二者共用 Cellar 不能并存。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "zoxide"
    man1.install Dir["man/man1/*.1"]
    bash_completion.install "completions/zoxide.bash" => "zoxide"
    zsh_completion.install "completions/_zoxide"
    fish_completion.install "completions/zoxide.fish"

    arch = Utils.safe_popen_read("/usr/bin/file", "-b", bin/"zoxide")
    odie "架构校验失败：#{arch.strip}" unless arch.include?("x86_64")
    ver = Utils.safe_popen_read(bin/"zoxide", "--version")[/\d+\.\d+\.\d+/]
    odie "版本自检失败：#{ver.inspect}" if ver.blank?
    ohai "zoxide #{ver}（#{arch.strip}）"
  end

  def caveats
    <<~EOS
      zoxide 已安装为官方 Intel x86_64 预编译包，附带 man 页与 bash/zsh/fish 补全。
      启用 shell 集成（按需写入 shell 配置）：
        zsh:  eval "$(zoxide init zsh)"
        bash: eval "$(zoxide init bash)"
        fish: zoxide init fish | source

      与 homebrew/core 的 zoxide 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/zoxide，
      不能同时安装。从 core 版切换过来：
        brew uninstall zoxide && brew install #{full_name}
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/zoxide --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/zoxide")
    assert_path_exists man1/"zoxide.1"
  end
end
