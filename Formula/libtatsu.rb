class Libtatsu < Formula
  desc "Library handling the communication with Apple's Tatsu Signing Server (TSS)"
  homepage "https://libimobiledevice.org/"
  # 代编译模式：上游只发源码，CI 现编出瓶；生态扇入 1（仅 libimobiledevice），故自瓶。
  # 依赖本 tap 全名叶子（libplist）；curl 走 uses_from_macos（CI 用系统 curl，
  # 本机验证需先挪开 /usr/local/lib/libcurl.a——curl3 的静态库，无配套 .dylib，
  # -lcurl 被迫静态链接缺 ICU 符号，见 AGENTS.md §11.2）。
  # revision 行与 core 同步：上游发新版时若 core 掉 revision，此行手工删。
  url "https://github.com/libimobiledevice/libtatsu/releases/download/1.2.0/libtatsu-1.2.0.tar.bz2"
  sha256 "db7aa8129d942ab176391eb8e175f7bf514fedf738adf7a757e85025bbf28796"
  license "LGPL-2.1-or-later"
  head "https://github.com/libimobiledevice/libtatsu.git", branch: "master"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7d4c06a9ef003d4415301856c3b5dbdbed401cabfb8255fc5dd0cb570206d983"
    sha256 cellar: :any, tahoe: "8c0b417bf492d1178e7f1de54d738f48cc13a01f0d6462f5a2477495343b7f66"
  end

  # 本 tap 只收录 Intel(x86_64) + macOS 26(Tahoe) 及以上可用的二进制。
  depends_on "autoconf" => :build
  depends_on "bemly/tahoe/automake" => :build
  depends_on "libtool" => :build
  depends_on "bemly/tahoe/pkgconf" => :build
  depends_on arch: :x86_64
  depends_on "bemly/tahoe/libplist"
  depends_on macos: :tahoe

  uses_from_macos "curl"

  def install
    configure = build.head? ? "./autogen.sh" : "./configure"
    system configure, "--disable-silent-rules", *std_configure_args
    system "make", "install"
  end

  test do
    (testpath/"test.c").write <<~C
      #include "libtatsu/tss.h"

      int main(int argc, char* argv[]) {
        tss_set_debug_level(0);
        return 0;
      }
    C
    system ENV.cc, "test.c", "-L#{lib}", "-ltatsu", "-o", "test"
    system "./test"
  end
end
