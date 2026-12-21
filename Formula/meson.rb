class Meson < Formula
  desc "Fast and user friendly build system"
  homepage "https://mesonbuild.com/"
  url "https://github.com/mesonbuild/meson/releases/download/1.13.0/meson-1.13.0.tar.gz"
  sha256 "9c689a80a73bd51d98868f463f3554a64e4def838a609c2bfd223f048b0c2d02"
  license "Apache-2.0"
  compatibility_version 1
  head "https://github.com/mesonbuild/meson.git", branch: "master"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "23923cf00f6a9f859a56a9175cb0761a9049503e5c73fb56c4ab65adb2c0a573"
    sha256 cellar: :any_skip_relocation, tahoe: "532fd0b0f2a53525c842c87bf292433a3918eea07a98bc38ffff4ca154e0d214"
  end

  # 本 tap 只收录 Intel(x86_64) + macOS 26(Tahoe) 及以上可用的构建。
  depends_on arch: :x86_64
  depends_on "bemly/tahoe/ninja"
  depends_on "bemly/tahoe/python@3.15"
  depends_on macos: :tahoe

  def install
    python = formula_opt_bin("bemly/tahoe/python@3.15")/"python3.15"
    system python, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."

    bash_completion.install "data/shell-completions/bash/meson"
    zsh_completion.install "data/shell-completions/zsh/_meson"
    vim_plugin_dir = buildpath/"data/syntax-highlighting/vim"
    (share/"vim/vimfiles").install %w[ftdetect ftplugin indent syntax].map { |dir| vim_plugin_dir/dir }

    # Make the bottles uniform. This also ensures meson checks `HOMEBREW_PREFIX`
    # for fulfilling dependencies rather than just `/usr/local`.
    mesonbuild = prefix/Language::Python.site_packages(python)/"mesonbuild"
    usr_local_files = %w[
      compilers/mixins/apple.py
      coredata.py
      dependencies/boost.py
      dependencies/cuda.py
      dependencies/misc.py
      dependencies/qt.py
      mdevenv.py
      options.py
      scripts/python_info.py
      utils/universal.py
    ].map { |f| mesonbuild/f }
    usr_local_files << (bash_completion/"meson")

    # Passing `build.stable?` ensures a failed `inreplace` won't fail HEAD installs.
    inreplace usr_local_files, "/usr/local", HOMEBREW_PREFIX, audit_result: build.stable?

    opt_homebrew_files = %w[
      dependencies/boost.py
      dependencies/misc.py
      compilers/mixins/apple.py
    ].map { |f| mesonbuild/f }
    inreplace opt_homebrew_files, "/opt/homebrew", HOMEBREW_PREFIX, audit_result: build.stable?

    # Ensure meson uses our `var` directory.
    inreplace mesonbuild/"options.py", "'/var/local", "'#{var}", audit_result: build.stable?
  end

  def caveats
    <<~EOS
      meson 来自 bemly/tahoe，依赖本 tap 的 python@3.15（Intel x86_64 瓶）。

      与 homebrew/core 的 meson 同名，二者不能同时安装。切换前先卸 core 版：
        brew uninstall meson
        brew uninstall --ignore-dependencies python@3.15
        brew install bemly/tahoe/meson
    EOS
  end

  test do
    (testpath/"helloworld.c").write <<~C
      #include <stdio.h>
      int main(void) {
        puts("hi");
        return 0;
      }
    C
    (testpath/"meson.build").write <<~MESON
      project('hello', 'c')
      executable('hello', 'helloworld.c')
    MESON

    system bin/"meson", "setup", "build"
    assert_path_exists testpath/"build/build.ninja"

    system bin/"meson", "compile", "-C", "build", "--verbose"
    assert_equal "hi", shell_output("build/hello").chomp
  end
end
