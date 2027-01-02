class Confuse < Formula
  desc "Configuration file parser library written in C"
  homepage "https://www.nongnu.org/confuse/manual/"
  url "https://github.com/libconfuse/libconfuse/releases/download/v3.5/confuse-3.5.tar.xz"
  sha256 "ff77758ff92298295b4db155d495d832735f53ac7bd2aecb7f0765829a579cce"
  license "ISC"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "d9910db6cf6ab2fc4c92024755aed106c3685d059ad641bf5ea0d146d768a68d"
    sha256 tahoe: "43269ed32ea2e88e27819c8e3f691bf88ac2a13fccfb3cac6429a41138df4d86"
  end

  depends_on arch: :x86_64
  depends_on "bemly/tahoe/pkgconf" => :build
  depends_on macos: :tahoe

  deny_network_access!

  def install
    system "./configure", *std_configure_args
    system "make", "check"
    system "make", "install"
  end

  test do
    (testpath/"test.c").write <<~CSRC
      #include <confuse.h>
      #include <stdio.h>

      int main(void)
      {
        cfg_opt_t opts[] = {
          CFG_STR("hello", NULL, CFGF_NONE),
          CFG_END(),
        };
        cfg_t *cfg = cfg_init(opts, CFGF_NONE);
        if (cfg_parse_buf(cfg, "hello=world") != CFG_SUCCESS) return 1;
        puts(cfg_getstr(cfg, "hello"));
        cfg_free(cfg);
        return 0;
      }
    CSRC
    system ENV.cc, "test.c", "-I#{include}", "-L#{lib}", "-lconfuse", "-o", "test"
    assert_equal "world\n", shell_output("./test")
  end
end
