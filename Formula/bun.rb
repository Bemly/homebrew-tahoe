class Bun < Formula
  desc "Incredibly fast JavaScript runtime, bundler, test runner, and package manager"
  homepage "https://bun.com/"
  url "https://github.com/oven-sh/bun/releases/download/bun-v1.5.0/bun-darwin-x64.zip"
  version "1.5.0"
  sha256 "02fc11bf84ae4fc0ff8b63e744f4e25599a277109e144f65b0e2f491bc9e29d5"
  license "MIT"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "bbee15855996bf1886bbf99865fc5ca472e8bd381b9902a08e9352bba1e9ef71"
    sha256 cellar: :any_skip_relocation, tahoe: "efd4a7970da09d2e70b2d002c72f877ce8fb918ec90ccf6b10a6ee9f30941aac"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "bun"
    bin.install_symlink "bun" => "bunx"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/bun --version")
  end
end
