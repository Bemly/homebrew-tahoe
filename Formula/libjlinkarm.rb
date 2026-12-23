class Libjlinkarm < Formula
  desc "SEGGER J-Link ARM SDK library"
  homepage "https://www.segger.com/products/debug-probes/j-link/"
  url "https://www.segger.com/downloads/jlink/JLink_MacOSX.pkg",
      using: :post,
      data: { accept_license_agreement: "accepted", submit: "Download software" }
  version "10.16"
  sha256 "ff57299f75a8cfccd9d5dc578ea109ce51111d41f62f87b0ceca49dc4b638461"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "3814804e0a2d9917af8f7d23c86b0064ad5bf78e3f65495dc0c13d1bcd219bd9"
    sha256 cellar: :any, tahoe: "bb0d461e3d985759898cf44e21c7e55c53c917e27a821363c24105f2ed4bb3a3"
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
