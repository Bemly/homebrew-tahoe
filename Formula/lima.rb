class Lima < Formula
  desc "Linux virtual machines"
  homepage "https://lima-vm.io/"
  url "https://github.com/lima-vm/lima/releases/download/v2.3.1/lima-2.3.1-Darwin-x86_64.tar.gz"
  sha256 "56a2c9f6a78267d333ebd48da3e254898dc5dce81eb16757e8908404de909baf"
  license "Apache-2.0"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "f9f261860fb97a06dd2d1991bd857cf0edbd05a6b836060d9fad9b985bc5f18d"
    sha256 cellar: :any_skip_relocation, tahoe: "26b6e2823eeeb7ef28c663181ae24c4d7f5944076a453b317df409814be4c6be"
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
