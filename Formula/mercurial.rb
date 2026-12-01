class Mercurial < Formula
  desc "Scalable distributed version control system"
  homepage "https://mercurial-scm.org/"
  url "https://www.mercurial-scm.org/release/mercurial-7.2.5.tar.gz"
  mirror "https://files.pythonhosted.org/packages/source/m/mercurial/mercurial-7.2.5.tar.gz"
  sha256 "717da551ddd9feb301454cd9a24623122c15d5d1929a55b71afd8ae0c0b9e239"
  license "GPL-2.0-or-later"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "568863cd4c0cf58c6911e17d7498c6ffdf9d824cd4947fec148230acb25aacf3"
    sha256 tahoe: "3bf333b584edca5d886d7571ac84b36f3f583a9727da87582c975237fa1014e0"
  end

  depends_on arch: :x86_64
  depends_on "bemly/tahoe/python@3.11"
  depends_on macos: :tahoe

  allow_network_access! :build

  def install
    python = formula_opt_bin("bemly/tahoe/python@3.11")/"python3.11"
    system python, "-m", "pip", "install", *std_pip_args(build_isolation: true), "."

    system "make", "-C", "contrib/chg", "install", "PREFIX=#{prefix}", "HGPATH=#{bin}/hg", "HG=#{bin}/hg"

    (buildpath/"hgrc").write <<~INI
      [pager]
      pager = less -FRX
    INI

    (etc/"mercurial").install "hgrc"

    man1.install "doc/hg.1"
    man5.install "doc/hgignore.5", "doc/hgrc.5"

    bash_completion.install share/"bash-completion/completions/hg"
  end

  test do
    touch "foobar"
    system bin/"hg", "init"
    system bin/"hg", "add", "foobar"
    system bin/"hg", "--config", "ui.username=brew", "commit", "-m", "initial commit"
    assert_equal "foobar\n", shell_output("#{bin}/hg locate")
    assert_match "initial commit", shell_output("#{bin}/chg log")
  end
end
