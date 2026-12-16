class Libjlinkarm < Formula
  desc "SEGGER J-Link ARM SDK library"
  homepage "https://www.segger.com/products/debug-probes/j-link/"
  url "https://www.segger.com/downloads/jlink/JLink_MacOSX.pkg",
      using: :post,
      data: { accept_license_agreement: "accepted", submit: "Download software" }
  version "10.14"
  sha256 "a7b07c37a8fe13148b55e64f38854e2640e8c51cd02e11b77399781743c41850"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "125d5ce9bd9270ca2ebd3e800cfd28788e5d4850759bdd812f940b63f8a0a437"
    sha256 cellar: :any, tahoe: "59cb691bb2f8e3bd26185eb0466f0fa8a921a65ea2909b0e2f0baa586e7e8b8a"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    system "pkgutil", "--expand-full", cached_download, buildpath/"pkg"
    root = Dir[buildpath/"pkg/**/libjlinkarm.*.dylib"].map { |p| File.dirname(p) }.first
    odie "libjlinkarm dylib not found" unless root

    lib.install Dir[File.join(root, "libjlinkarm*.dylib")]
    dylib = lib/"libjlinkarm.#{version}.0.dylib"
    chmod 0755, dylib
    MachO::Tools.change_dylib_id(dylib, "@rpath/#{dylib.basename}")
    system "codesign", "--force", "--sign", "-", dylib
    doc.install Dir[buildpath/"pkg/**/License.rtf"]
  end

  def caveats
    <<~EOS
      libjlinkarm 是 SEGGER 专有软件，仅限与正版 SEGGER 或授权 OEM 产品一起使用。
      安装公式即表示你接受 SEGGER 的下载条款；watcher 会自动检查并下载新版官方包。
    EOS
  end

  test do
    assert_predicate lib/"libjlinkarm.dylib", :symlink?
    assert_match "x86_64", shell_output("lipo -info #{lib}/libjlinkarm.#{version}.0.dylib")
    assert_match "libjlinkarm.#{version}.0.dylib",
                 shell_output("otool -D #{lib}/libjlinkarm.#{version}.0.dylib")
  end
end
