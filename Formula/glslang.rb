class Glslang < Formula
  desc "OpenGL and OpenGL ES reference compiler for shading languages"
  homepage "https://github.com/KhronosGroup/glslang"
  # 版本号由 brew 从 URL 路径段 /download/16.7.0/ 与文件名扫描得出（16.7.0），
  # 不重复声明 version（否则 audit 判冗余）。
  url "https://github.com/KhronosGroup/glslang/releases/download/16.7.0/glslang-16.7.0-macos-universal-release.tar.gz"
  sha256 "acda3719606175cb4617ef6b510ddf5048d46b9106c7c4482c377b176cb43972"
  license all_of: ["BSD-3-Clause", "GPL-3.0-or-later", "MIT", "Apache-2.0"]

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "61e672922a952658bcc2c31f6a610a35cb4bf4530a823e47b30754c3038ba5b6"
    sha256 cellar: :any_skip_relocation, tahoe: "99357069d996eb84314142efe706efc80c0b30ecb3cdf1653226c51269bdbeb5"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  # 上游 release 的 macos-universal-release.tar.gz 是 universal（x86_64 + arm64）
  # 二进制，只依赖 libSystem/libc++，自带 SPIRV-Tools 静态库，零 brew 依赖。
  # 上游包未经 Developer ID 签名/公证（spctl 报 no usable signature），但 brew
  # 公式安装在下载阶段已清除 com.apple.quarantine（实测装完 xattr 为空），
  # Gatekeeper 不会拦截，无需也不应在公式内手动 xattr -d（0555 文件会 EACCES，
  # 见 AGENTS.md §11.1 / Formula/gh.rb）。
  # 包内为 bin/ include/ lib/ 三目录，直接整体装入 prefix，与 core 的源码构建
  # 布局（bin/glslangValidator + include/glslang + lib/*.a）一致。
  def install
    bin.install Dir["bin/*"]
    include.install Dir["include/*"]
    lib.install Dir["lib/*"]

    # 架构自检放在 install 尾部：必须是含 x86_64 slice 的二进制（纯 arm64 直接 odie）。
    # brew 6+ 已废弃命令式 post_install。
    validator = bin/"glslangValidator"
    file_out = Utils.safe_popen_read("/usr/bin/file", "-b", validator.to_s)
    unless file_out.include?("x86_64")
      odie <<~EOS
        架构校验失败：#{validator} 不含 x86_64 slice。
        file(1) 报告：#{file_out.strip}
      EOS
    end

    # 版本自检（sha256 已校验过压缩包，此处兜底确认公式版本号没写错）
    version_out = Utils.safe_popen_read(validator.to_s, "--version")
    unless version_out.include?(version.to_s)
      opoo "版本自检未通过：期望 #{version}，实际 #{version_out.lines.first.to_s.strip}"
    end

    ohai "glslang #{version} 安装完成（universal，含 x86_64 slice）"
  end

  def caveats
    <<~EOS
      glslang 已安装为 KhronosGroup 官方 macOS universal 预编译包（x86_64 + arm64），
      包含 glslang / glslangValidator 与静态库、头文件。

      与 homebrew/core 的 glslang 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/glslang，
      不能同时安装。从 core 版切换过来：
        brew uninstall glslang && brew install #{full_name}
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/glslangValidator --version")
    assert_match "x86_64", shell_output("/usr/bin/file -b #{bin}/glslangValidator")

    (testpath/"test.frag").write <<~GLSL
      #version 110
      void main() {
        gl_FragColor = vec4(1.0, 1.0, 1.0, 1.0);
      }
    GLSL
    system bin/"glslangValidator", "-i", testpath/"test.frag"
  end
end
