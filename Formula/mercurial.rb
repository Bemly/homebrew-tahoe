class Mercurial < Formula
  desc "Scalable distributed version control system"
  homepage "https://mercurial-scm.org/"
  url "https://www.mercurial-scm.org/release/mercurial-7.2.6.tar.gz"
  mirror "https://files.pythonhosted.org/packages/source/m/mercurial/mercurial-7.2.6.tar.gz"
  sha256 "925cae0dda1a97406ef999e53c92a1d18ef375add42e2d35415bf48115a31799"
  license "GPL-2.0-or-later"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "41d0ec47477aca0416f98f27869f7766c53eb0b521a07e059235bc9afc50efa2"
    sha256 tahoe: "cd7f7df817de889a9474eef11218778c937a9fdc9ed9c16769616d554d2ee005"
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
