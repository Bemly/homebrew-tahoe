class Confuse < Formula
  desc "Configuration file parser library written in C"
  homepage "https://www.nongnu.org/confuse/manual/"
  url "https://github.com/libconfuse/libconfuse/releases/download/v3.4/confuse-3.4.tar.xz"
  sha256 "36bfa3928f9c323914c7c8317e8722cb22f41db69d7c9d4c24b4689fa955445d"
  license "ISC"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "631d4b52b1830e192bc10aa57c731f8839774dd43a3277def48f31d79985c55e"
    sha256 tahoe: "beb70a0a5cc7749d56ab853af0e26e4c7509b2cc85550876743083daf92f6102"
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
