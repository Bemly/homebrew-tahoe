class Xz < Formula
  desc "General-purpose data compression with high compression ratio"
  homepage "https://tukaani.org/xz/"
  url "https://github.com/tukaani-project/xz/releases/download/v5.8.5/xz-5.8.5.tar.gz"
  mirror "https://downloads.sourceforge.net/project/lzmautils/xz-5.8.5.tar.gz"
  mirror "http://downloads.sourceforge.net/project/lzmautils/xz-5.8.5.tar.gz"
  sha256 "7393bd41ebac79c9817547f27b599a55db5574978f5902453f5a9e6665fec789"
  license all_of: [
    "0BSD",
    "GPL-2.0-or-later",
  ]
  version_scheme 1

  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "9f4922646ab75ba920feb13b117cdb440641df2d16ab2be68b6f0ec1791410b3"
    sha256 cellar: :any, tahoe: "b015d281c492fd105c97d653aba0e57bf1c3ee7897f6fb3d1cd44585f6a9d7c7"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  deny_network_access!

  def install
    system "./configure", "--disable-silent-rules", "--disable-nls", *std_configure_args
    system "make", "check"
    system "make", "install"
  end

  test do
    path = testpath/"data.txt"
    original_contents = "." * 1000
    path.write original_contents

    # compress: data.txt -> data.txt.xz
    system bin/"xz", path
    refute_path_exists path

    # decompress: data.txt.xz -> data.txt
    system bin/"xz", "-d", "#{path}.xz"
    assert_equal original_contents, path.read
  end
end
