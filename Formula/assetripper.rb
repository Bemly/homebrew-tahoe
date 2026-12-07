class Assetripper < Formula
  desc "Unity asset extractor and decompiler"
  homepage "https://assetripper.com"
  # 官方 2.0.0 Release 的 macOS Intel 预编译包：AssetRipper_mac_x64.tar.xz。
  # 版本号可从 URL 路径段 /download/2.0.0/ 扫出，不重复写 version 行（audit 判冗余）。
  url "https://github.com/AssetRipper/AssetRipper/releases/download/2.0.0/AssetRipper_mac_x64.tar.xz"
  sha256 "1b3836f135d16845cb57595fadff5739cbb86d28caaf621005b4301dba9b5a56"
  license "GPL-3.0"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "ace81600615b264caed0abd8d29fd8978c470a3ff855a77ff7e925540b81a8c5"
    sha256 cellar: :any, tahoe: "57b5631b2d70fe8e7d62f3d46ee27791681f949b99c511475b25f3ff53f20996"
  end

  # 上游包是 thin x86_64 Mach-O，otool 只引用系统库 / Swift 运行时，
  # 零 brew 运行时依赖；core 与 homebrew-cask 均无同名包。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    # 扁平三文件包：单文件可执行程序、同目录 capstone dylib、编译时间记录。
    # 程序按同目录定位 dylib，必须整体进 libexec，只向 bin 暴露包装脚本。
    libexec.install %w[AssetRipper.GUI.Free libcapstone.dylib compile_time.txt]
    (bin/"assetripper").write_env_script libexec/"AssetRipper.GUI.Free",
                                         DYLD_FALLBACK_LIBRARY_PATH: libexec
    # write_env_script 只写 0644 脚本，执行位由 install 之后的 Cleaner 补，
    # 但 install 尾部就要跑版本自检，因此显式 chmod（见 AGENTS.md §11.1）。
    chmod 0555, bin/"assetripper"

    arch = Utils.safe_popen_read("/usr/bin/file", "-b", (libexec/"AssetRipper.GUI.Free").to_s)
    odie "架构校验失败：#{arch.strip}" unless arch.include?("x86_64")
    ver = Utils.safe_popen_read((bin/"assetripper").to_s, "--version")[/\d+\.\d+\.\d+/]
    odie "版本自检失败：#{ver.inspect}" if ver.blank?
    ohai "AssetRipper #{ver}（#{arch.strip}）"
  end

  def caveats
    <<~EOS
      AssetRipper 是本地 Web GUI：执行 `assetripper` 会启动本地服务并尝试打开浏览器；
      无图形环境可加 `--headless`，完整参数见 `assetripper --help`。
      官方 Intel 单文件程序依赖同目录的 libcapstone.dylib，请勿拆散 libexec 内容。
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/assetripper --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{libexec}/AssetRipper.GUI.Free")
    assert_path_exists libexec/"libcapstone.dylib"
  end
end
