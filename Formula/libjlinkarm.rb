class Libjlinkarm < Formula
  desc "SEGGER J-Link ARM SDK library"
  homepage "https://www.segger.com/products/debug-probes/j-link/"
  url "https://www.segger.com/downloads/jlink/JLink_MacOSX.pkg",
      using: :post,
      data: { accept_license_agreement: "accepted", submit: "Download software" }
  version "10.10"
  sha256 "9108f365a98194b3dd105ff1ad02bc5425603f3737009624bb0aa07e8ffca576"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "b3a3f68ff8e137e6fd6b26fc2d81123b5ad25558d852bd36112f6e654723441c"
    sha256 cellar: :any, tahoe: "0a52b63c7c6666a522d7e8c50ef1c97a668c09517afec6e90da24f50ebe99016"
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
