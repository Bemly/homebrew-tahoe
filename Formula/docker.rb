class Docker < Formula
  desc "Pack, ship and run any application as a lightweight container"
  homepage "https://www.docker.com/"
  url "https://download.docker.com/mac/static/stable/x86_64/docker-29.10.2.tgz"
  sha256 "9c6e016313cca6e838e902a8506e3da2aed0ebcbe0f1d40ca483e65e5523a14d"
  license "Apache-2.0"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "e90a050835be8a1ba936ed588d75ba3b4a6b2662b7da15193e65be535435e4d5"
    sha256 cellar: :any_skip_relocation, tahoe: "7179ee808e4ef973c6185e9e976c5127498373911a54ccf982c1ae820ca810ac"
  end

  depends_on arch: :x86_64
  depends_on macos: :tahoe

  def install
    bin.install "docker"
    generate_completions_from_executable(bin/"docker", "completion")
  end

  test do
    assert_match "Docker version #{version}", shell_output("#{bin}/docker --version")
  end
end
