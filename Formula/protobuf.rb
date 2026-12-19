class Protobuf < Formula
  desc "Protocol buffers (Google's data interchange format)"
  homepage "https://protobuf.dev/"
  url "https://github.com/protocolbuffers/protobuf/releases/download/v37.1/protoc-37.1-osx-x86_64.zip"
  sha256 "47eb86a5ea0eed207916b81534774ab046036a66c2678cc3c2310c41cda9c2ed"
  license "BSD-3-Clause"
  compatibility_version 5

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "ef13331cecb3cac4d37d2bf91564bae5b717e4f21cbe8d2ca14274f9d138f550"
    sha256 cellar: :any_skip_relocation, tahoe: "76f5ab059f1b122bc0eb872070bfa53088fba3854a54b878cd5be18272022ef0"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "bin/protoc"
    include.install Dir["include/*"]
  end

  test do
    assert_match "libprotoc 36.2", shell_output("#{bin}/protoc --version")
  end
end
