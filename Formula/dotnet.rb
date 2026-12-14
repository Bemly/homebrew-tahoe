class Dotnet < Formula
  desc ".NET SDK (official macOS x64 tarball, repackaged)"
  homepage "https://dotnet.microsoft.com/"
  url "https://builds.dotnet.microsoft.com/dotnet/Sdk/11.0.101/dotnet-sdk-11.0.101-osx-x64.tar.gz"
  version "11.0.101"
  sha256 "e46906134bc066ddc2a4633ef337e46a73d8c4254d6e48a7d04f564efe9ef8b9"
  license "MIT"

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "405685b9cfe1b29a3ca6b1d0a900d91836b40b92d159d56ffc61cbafc4c777e6"
    sha256 cellar: :any, tahoe: "d23885fa63a214826b9e11143dd5a7d5a023beb0b5b44411be0d4b80e1857a81"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    prefix.install Dir["*"]
    bin.write_exec_script prefix/"dotnet"
    chmod 0555, bin/"dotnet"
  end

  test do
    assert_match "11.0.100", shell_output("#{bin}/dotnet --version")
  end
end
