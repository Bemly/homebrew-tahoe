class Asciidoc < Formula
  include Language::Python::Virtualenv

  desc "Formatter/translator for text files to numerous formats"
  homepage "https://asciidoc-py.github.io/"
  url "https://files.pythonhosted.org/packages/1d/e7/315a82f2d256e9270977aa3c15e8fe281fd7c40b8e2a0b97e0cb61ca8fa0/asciidoc-10.2.1.tar.gz"
  sha256 "d9f13c285981b3c7eb660d02ca0a2779981e88d48105de81bb40445e60dddb83"
  license "GPL-2.0-or-later"
  revision 1
  compatibility_version 1
  head "https://github.com/asciidoc-py/asciidoc-py.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "c7e7ce142c4c6384450748e8b25576ba31d9f30e1d6632df1bb503d11f873237"
    sha256 cellar: :any_skip_relocation, tahoe: "6aeceda6d61e396f62678771b702f3aa4c23df190bd0a563abf73ccf6983508e"
  end


  depends_on "docbook"
  depends_on "bemly/tahoe/python@3.15"
  depends_on "bemly/tahoe/source-highlight"
  depends_on arch: :x86_64
  depends_on macos: :tahoe


  uses_from_macos "libxml2"

  allow_network_access! :build

  def install
    virtualenv_install_with_resources
  end

  def caveats
    <<~EOS
      If you intend to process AsciiDoc files through an XML stage
      (such as a2x for manpage generation) you need to add something
      like:

        export XML_CATALOG_FILES=#{etc}/xml/catalog

      to your shell rc file so that xmllint can find AsciiDoc's
      catalog files.

      See `man 1 xmllint' for more.
    EOS
  end

  test do
    (testpath/"test.txt").write("== Hello World!")
    system bin/"asciidoc", "-b", "html5", "-o", testpath/"test.html", testpath/"test.txt"
    assert_match %r{<h2 id="_hello_world">Hello World!</h2>}, File.read(testpath/"test.html")
  end
end
