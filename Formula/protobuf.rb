class Protobuf < Formula
  desc "Protocol buffers (Google's data interchange format)"
  homepage "https://protobuf.dev/"
  url "https://github.com/protocolbuffers/protobuf/releases/download/v37.0/protoc-37.0-osx-x86_64.zip"
  sha256 "2ae4e1a0ca71e5739b744671869cce9fde774191d49da2fe88a945c2f8429cea"
  license "BSD-3-Clause"
  compatibility_version 5

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "90c823b1238004d87cbf6603cb94232a6d665ba77709b584d50f458b2b5e701e"
    sha256 cellar: :any_skip_relocation, tahoe: "b9450723a80cd91947ce79b79739047f6e9cf878fc34b6e2d850c2b78bc0acc6"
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
