class Gnutls < Formula
  desc "GNU Transport Layer Security (TLS) Library"
  homepage "https://gnutls.org/"
  url "https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-3.8.14.tar.xz"
  mirror "https://www.mirrorservice.org/sites/ftp.gnupg.org/gcrypt/gnutls/v3.8/gnutls-3.8.14.tar.xz"
  sha256 "7e2d258071f5db9620aa7ff34259331d004f7beafa3eb18560cfaf60acfbf02a"
  license all_of: ["LGPL-2.1-or-later", "GPL-3.0-only"]
  compatibility_version 2

  livecheck do
    url "https://www.gnutls.org/download.html"
    regex(/href=.*?gnutls[._-]v?(\d+(?:\.\d+)+)\.t/i)
    strategy :page_match do |page, regex|
      # Find the higher version from the directory listing page URLs
      highest_version = page.scan(%r{href=.*?/gnutls/v?(\d+(?:\.\d+)+)/?["' >]}i)
                            .map { |match| match[0] }
                            .max_by { |v| Version.new(v) }
      next unless highest_version

      # Fetch the related directory listing page
      files_page = Homebrew::Livecheck::Strategy.page_content(
        "https://www.gnupg.org/ftp/gcrypt/gnutls/v#{highest_version}",
      )
      next if (files_page_content = files_page[:content]).blank?

      files_page_content.scan(regex).map { |match| match[0] }
    end
  end

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "8afe1da91b3dfd9f75e910f85403c51b70a4f3ae1b08abe37073a36932de7a82"
    sha256 tahoe: "9c81698cbe4d6d7d12295ea89a87de18b4650d85171eac461bd1af0ade0ff0d1"
  end

  depends_on "bemly/tahoe/pkgconf" => :build
  depends_on "texinfo" => :build
  depends_on arch: :x86_64
  depends_on "bemly/tahoe/gmp"
  depends_on "bemly/tahoe/libidn2"
  depends_on "bemly/tahoe/libtasn1"
  depends_on "bemly/tahoe/libunistring"
  depends_on "bemly/tahoe/nettle"
  depends_on "bemly/tahoe/p11-kit"
  depends_on "bemly/tahoe/ca-certificates" => :no_linkage
  depends_on macos: :tahoe

  # The download page links to the directory listing pages for the "Next" and
  # "Current stable" versions. We use the "Next" version in the formula, so we
  # match versions from the tarball links on that directory listing page.

  on_macos do
    depends_on "bemly/tahoe/gettext"
  end

  # Test performs a TLS handshake with expired.badssl.com
  allow_network_access! :test

  def install
    ENV["PKG_CONFIG"] = formula_opt_bin("bemly/tahoe/pkgconf")/"pkgconf"
    ENV.prepend_path "PKG_CONFIG_PATH", formula_opt_lib("bemly/tahoe/nettle")/"pkgconfig"

    # DANE support is disabled so GnuTLS does not have an indirect dependency on OpenSSL.
    # If the feature is wanted, then can consider shipping as split `gnutls-dane` formula.
    args = %W[
      --disable-libdane
      --disable-silent-rules
      --disable-static
      --sysconfdir=#{etc}
      --with-default-trust-store-file=#{pkgetc}/cert.pem
      --disable-heartbeat-support
      --with-p11-kit
    ]

    system "./configure", *args, *std_configure_args
    system "make", "install"

    inreplace lib/"pkgconfig/gnutls.pc", prefix, opt_prefix

    # certtool shadows the macOS certtool utility
    mv bin/"certtool", bin/"gnutls-certtool"
    mv man1/"certtool.1", man1/"gnutls-certtool.1"
  end

  post_install_steps do
    symlink "{{etc}}/ca-certificates/cert.pem", "{{pkgetc}}/cert.pem", overwrite: true
  end

  def caveats
    "Guile bindings are now in the `guile-gnutls` formula."
  end

  test do
    system bin/"gnutls-cli", "--version"
    assert_match "expired certificate", shell_output("#{bin}/gnutls-cli expired.badssl.com", 1)
  end
end
