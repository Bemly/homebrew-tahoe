class Swig < Formula
  desc "Generate scripting interfaces to C/C++ code"
  homepage "https://www.swig.org/"
  url "https://files.pythonhosted.org/packages/py3/s/swig/swig-4.5.1-py3-none-macosx_10_9_universal2.whl"
  version "4.5.1"
  sha256 "ffdde0c2ca9e35792c4416abb087029d559399aa897d362c2bcb77e80c4efc16"
  license "GPL-3.0-or-later"

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    system "unzip", "-q", cached_download, "-d", buildpath/"wheel"
    binary = buildpath.glob("wheel/**/data/bin/swig").first
    share_source = buildpath.glob("wheel/**/data/share/swig").first
    odie "SWIG wheel layout not found" unless binary && share_source

    thinned = buildpath/"swig-x86_64"
    system "lipo", "-thin", "x86_64", binary, "-o", thinned
    system "codesign", "--force", "--sign", "-", thinned
    bin.install thinned => "swig"
    share.install share_source
    doc.install buildpath.glob("wheel/**/*.dist-info/licenses/*")
  end

  test do
    assert_match "SWIG Version #{version}", shell_output("#{bin}/swig -version")
    assert_path_exists share/"swig/#{version}/swig.swg"
    system bin/"swig", "-swiglib"
  end
end
