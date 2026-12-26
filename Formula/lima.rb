class Lima < Formula
  desc "Linux virtual machines"
  homepage "https://lima-vm.io/"
  url "https://github.com/lima-vm/lima/releases/download/v2.3.2/lima-2.3.2-Darwin-x86_64.tar.gz"
  sha256 "ee8fdd7001c04ae27056b212cef451a5453fa9533858a2d74773dc8a179f9f6f"
  license "Apache-2.0"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "453f40ab600f304cb0813e50175986dd2fc5ed4ce3cd297d521befc9af244396"
    sha256 cellar: :any_skip_relocation, tahoe: "ee5cb53121d0730da5aca835ff1ded05434ae6b30c04674df0ba144787fcb4cb"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install Dir["bin/*"]
    libexec.install Dir["libexec/*"]
    share.install Dir["share/*"]
    generate_completions_from_executable(bin/"limactl", "completion")
  end

  test do
    assert_match "limactl version #{version}", shell_output("#{bin}/limactl --version")
  end
end
