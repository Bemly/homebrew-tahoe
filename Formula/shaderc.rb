class Shaderc < Formula
  desc "Collection of tools, libraries, and tests for Vulkan shader compilation"
  homepage "https://github.com/google/shaderc"
  license "Apache-2.0"
  compatibility_version 1

  # 上游 google/shaderc 没有 GitHub Releases，只有 storage.googleapis.com 上
  # 未版本化的 rolling 构建产物（官方自述 "not QA / unsupported"），不能做
  # sha pin 直引；故按源码包收录，在 macos-26-intel 一次性代编译出瓶（见
  # AGENTS.md §11.11）。版本、三个 third_party pin 与 homebrew/core v2026.5 一致。
  stable do
    url "https://github.com/google/shaderc/archive/refs/tags/v2026.5.tar.gz"
    sha256 "3fc77a44b18ab866009575675fb0cfd0c2953677d78d78e99b787f898c8b0d4b"

    resource "glslang" do
      # https://github.com/google/shaderc/blob/DEPS
      url "https://github.com/KhronosGroup/glslang.git",
          revision: "d1af4663be4afac702c852479b233a93272165b9"

      livecheck do
        url "https://raw.githubusercontent.com/google/shaderc/refs/tags/v#{LATEST_VERSION}/DEPS"
        regex(/["']glslang_revision["']:\s*["'](\h+)["']/i)
      end
    end

    resource "spirv-headers" do
      # https://github.com/google/shaderc/blob/DEPS
      url "https://github.com/KhronosGroup/SPIRV-Headers.git",
          revision: "fb1379425b16e58dcbdda7be0f8604a7f5cdce78"

      livecheck do
        url "https://raw.githubusercontent.com/google/shaderc/refs/tags/v#{LATEST_VERSION}/DEPS"
        regex(/["']spirv_headers_revision["']:\s*["'](\h+)["']/i)
      end
    end

    resource "spirv-tools" do
      # https://github.com/google/shaderc/blob/DEPS
      url "https://github.com/KhronosGroup/SPIRV-Tools.git",
          revision: "bae21b0eccf2959ae63addd37723403a30eb1070"

      livecheck do
        url "https://raw.githubusercontent.com/google/shaderc/refs/tags/v#{LATEST_VERSION}/DEPS"
        regex(/["']spirv_tools_revision["']:\s*["'](\h+)["']/i)
      end
    end
  end

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "dade55031ff4d4e466165b448b1b30b21ef23407ed5f557ae5b90cd2ce1c9c42"
    sha256 cellar: :any, tahoe: "24e20a9c24d44efff7bc91f71bc392d8137f16951595fc687baeb6e2b97acea2"
  end

  head do
    url "https://github.com/google/shaderc.git", branch: "main"

    resource "glslang" do
      url "https://github.com/KhronosGroup/glslang.git", branch: "main"
    end

    resource "spirv-tools" do
      url "https://github.com/KhronosGroup/SPIRV-Tools.git", branch: "main"
    end

    resource "spirv-headers" do
      url "https://github.com/KhronosGroup/SPIRV-Headers.git", branch: "main"
    end
  end

  depends_on "bemly/tahoe/cmake" => :build
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  uses_from_macos "python" => :build

  def install
    # 构建依赖写本仓全名；显式 prepend PATH 避免被 core 的 cmake shim 截获。
    ENV.prepend_path "PATH", Formula["bemly/tahoe/cmake"].opt_bin
    # 一次构建要同时展开 glslang + SPIRV-Tools + SPIRV-Headers 三个 DEPS，
    # hosted macos-26-intel runner 在默认满核并行下曾失联（见 AGENTS.md §11.12）；
    # 降到 2 路并行压低峰值内存。只影响构建过程，不改变瓶内产物语义。
    ENV["CMAKE_BUILD_PARALLEL_LEVEL"] = "2"

    resources.each do |res|
      res.stage(buildpath/"third_party"/res.name)
    end

    # 避免安装与其他公式冲突的第三方包。
    inreplace "third_party/CMakeLists.txt", "${SHADERC_SKIP_INSTALL}", "ON"
    # 修正 "target SPIRV-Tools-opt that is not in any export set"
    # 上游问题：https://github.com/google/shaderc/issues/1413
    inreplace "third_party/CMakeLists.txt",
              "set(GLSLANG_ENABLE_INSTALL $<NOT:${SKIP_GLSLANG_INSTALL}>)", ""

    system "cmake", "-S", ".", "-B", "build",
                    "-DSHADERC_SKIP_TESTS=ON",
                    "-DSKIP_GLSLANG_INSTALL=ON",
                    "-DSKIP_SPIRV_TOOLS_INSTALL=ON",
                    "-DSKIP_GOOGLETEST_INSTALL=ON",
                    *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"

    arch = Utils.safe_popen_read("/usr/bin/file", "-b", bin/"glslc")
    odie "架构校验失败：#{arch.strip}" unless arch.include?("x86_64")
    # glslc --version 首行是 "shaderc v2026.5-rc1 ..."，后续行还有
    # spirv-tools / glslang 的版本；不能对整个输出跑通用三段数字正则，
    # 否则会误匹配到 glslang 的 11.1.0 而假绿。只校验首行含公式版本。
    first_line = Utils.safe_popen_read(bin/"glslc", "--version").lines.first.to_s.strip
    odie "版本自检失败：期望 #{version}，实际 #{first_line}" unless first_line.include?(version.to_s)
    ohai "shaderc #{version}（#{arch.strip}）"
  end

  def caveats
    <<~EOS
      shaderc 在 macos-26-intel 上代编译出瓶，用户端直接装瓶、不本地编译。
      提供 glslc 命令与 libshaderc 库/头文件；上游只发布未版本化的 rolling
      构建产物，故按源码公式跟踪 v<版本> tag。

      与 homebrew/core 的 shaderc 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/shaderc，
      不能同时安装。从 core 版切换过来：
        brew uninstall shaderc && brew install #{full_name}
    EOS
  end

  test do
    (testpath/"test.c").write <<~C
      #include <shaderc/shaderc.h>
      int main() {
        int version;
        shaderc_profile profile;
        if (!shaderc_parse_version_profile("450core", &version, &profile))
          return 1;
        return (profile == shaderc_profile_core) ? 0 : 1;
      }
    C
    system ENV.cc, "-o", "test", "test.c", "-I#{include}",
                   "-L#{lib}", "-lshaderc_shared"
    system "./test"
    assert_match version.to_s, shell_output("#{bin}/glslc --version")
  end
end
