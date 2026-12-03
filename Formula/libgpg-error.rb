class LibgpgError < Formula
  desc "Common error values for all GnuPG components"
  homepage "https://www.gnupg.org/related_software/libgpg-error/"
  url "https://gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-1.62.tar.bz2"
  sha256 "d83366a8b18ed79fcd8225bf5711bf7091edde40728b6a490b8ad0a7c012efd7"
  license "LGPL-2.1-or-later"
  compatibility_version 1

  livecheck do
    url "https://gnupg.org/ftp/gcrypt/libgpg-error/"
    regex(/href=.*?libgpg-error[._-]v?(\d+(?:\.\d+)+)\.t/i)
  end

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "3fc393b19eb32a18bc563daa5922df295c8b89f016aed0be7f35167146be172b"
    sha256 tahoe: "d187cd794a53e48921ac4546e991e2c0070c709121aac5fa9d697ee0eb47fc60"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  on_macos do
    depends_on "bemly/tahoe/gettext"
  end

  deny_network_access!

  def install
    # NOTE: gpg-error-config is deprecated upstream, so we should remove this at some point.
    # https://dev.gnupg.org/T5683
    system "./configure", *std_configure_args,
                          "--disable-silent-rules",
                          "--enable-install-gpg-error-config",
                          "--enable-static"
    system "make", "install"

    # avoid triggering mandatory rebuilds of software that hard-codes this path
    inreplace [bin/"gpg-error-config", lib/"pkgconfig/gpg-error.pc"], prefix, opt_prefix
  end

  test do
    system bin/"gpgrt-config", "--libs"
  end
end
