class Libftdi < Formula
  desc "Library to talk to FTDI chips"
  homepage "https://www.intra2net.com/en/developer/libftdi"
  url "https://www.intra2net.com/en/developer/libftdi/download/libftdi1-1.5.tar.bz2"
  sha256 "7c7091e9c86196148bd41177b4590dccb1510bfe6cea5bf7407ff194482eb049"
  license "LGPL-2.1-only"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "79ffae97a0694df19452a6c60ddce98f5eeefa706356f66442f12da77f4ff1cf"
    sha256 cellar: :any, tahoe: "5e56fe933aa05ed7d54da9dcf905316c73225339d0b95db7d1cffd25da9b1f8f"
  end

  depends_on arch: :x86_64
  depends_on "bemly/tahoe/boost@1.85" => :no_linkage
  depends_on "bemly/tahoe/cmake" => :build
  depends_on "bemly/tahoe/confuse"
  depends_on "bemly/tahoe/libusb"
  depends_on "bemly/tahoe/pkgconf" => :build
  depends_on "bemly/tahoe/swig" => :build
  depends_on macos: :tahoe

  patch do
    file "Patches/libftdi/1.5.patch"
  end

  def install
    examples_rpath = rpath(source: pkgshare/"examples/bin")
    system "cmake", "-S", ".", "-B", "build",
                    "-DCMAKE_BUILD_WITH_INSTALL_RPATH=ON",
                    "-DCMAKE_CXX_STANDARD=11",
                    "-DCMAKE_INSTALL_RPATH=#{rpath};#{examples_rpath}",
                    "-DFTDIPP=ON",
                    "-DPYTHON_BINDINGS=OFF",
                    *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"

    pkgshare.install "examples"
    (pkgshare/"examples/bin").install buildpath.glob("build/examples/*").select { |f| f.file? && f.executable? }
  end

  test do
    system pkgshare/"examples/bin/find_all"
  end
end
