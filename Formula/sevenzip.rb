class Sevenzip < Formula
  desc "7-Zip is a file archiver with a high compression ratio"
  homepage "https://www.7-zip.org/"
  version "26.07"
  sha256 "83490a0d33191e104116c885673b9f1174e78884e70d981dbdc513e027dac359"
  license all_of: ["LGPL-2.1-or-later", "BSD-3-Clause"]

  url "https://github.com/ip7z/7zip/releases/download/#{version}/7z#{version.to_s.delete(".")}-mac-x64.tar.xz"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "e6fa6d805e9ce5badabd449e0e3ceca31dfd86b98a1a36e4f37a6ab8e468f6a3"
    sha256 cellar: :any_skip_relocation, tahoe: "8cd8c1b8c531d1a91fdee632b750b57a90df3c9f5c4090f748e166c898f17e3e"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  deny_network_access!

  def install
    bin.install "7zz"
    doc.install "readme.txt", "History.txt", "License.txt"
  end

  test do
    (testpath/"foo.txt").write("hello world!\n")
    system bin/"7zz", "a", "-t7z", "foo.7z", "foo.txt"
    system bin/"7zz", "x", "foo.7z", "-oout"
    assert_equal "hello world!\n", (testpath/"out/foo.txt").read
  end
end
