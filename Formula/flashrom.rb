class Flashrom < Formula
  desc "Identify, read, write, verify, and erase flash chips"
  homepage "https://flashrom.org/"
  url "https://download.flashrom.org/releases/flashrom-v1.8.0.tar.xz"
  sha256 "654c9c61745c250cd3b5ccd0e56fc43ee76980f92a5e078420420639d66975a2"
  license "GPL-2.0-or-later"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "7605be8539cacca44a8dd61db9227ed4c9042dc7e322338e572c2c286788c31d"
    sha256 cellar: :any, tahoe: "c1170a8ad1c25ac9d895c57f62ae8e0719fa22dcacc38be96395c44dcc8d144c"
  end

  depends_on arch: :x86_64
  depends_on "bemly/tahoe/libftdi"
  depends_on "bemly/tahoe/libjaylink"
  depends_on "bemly/tahoe/libusb"
  depends_on "bemly/tahoe/meson" => :build
  depends_on "bemly/tahoe/ninja" => :build
  depends_on "bemly/tahoe/openssl@4"
  depends_on "bemly/tahoe/pkgconf" => :build
  depends_on macos: :tahoe

  resource "DirectHW" do
    url "https://github.com/PureDarwin/DirectHW/archive/refs/tags/DirectHW-1.tar.gz"
    sha256 "14cc45a1a2c1a543717b1de0892c196534137db177413b9b85bedbe15cbe4563"
  end

  def install
    ENV["CONFIG_RAYER_SPI"] = "no"
    ENV["CONFIG_ENABLE_LIBPCI_PROGRAMMERS"] = "no"

    (buildpath/"DirectHW").install resource("DirectHW")
    ENV.append "CFLAGS", "-I#{buildpath}"

    system "meson", "setup", "build", *std_meson_args
    system "meson", "compile", "-C", "build", "--verbose"
    system "meson", "install", "-C", "build"
  end

  test do
    system sbin/"flashrom", "--version"
    output = shell_output("#{sbin}/flashrom --erase --programmer dummy 2>&1", 1)
    assert_match "No EEPROM/flash device found", output
  end
end
