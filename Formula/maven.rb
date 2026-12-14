class Maven < Formula
  desc "Java-based project management"
  homepage "https://maven.apache.org/"
  # Apache 官方归档直链；与 core 的 closer.lua 动态镜像指向同一文件，sha256 一致。
  # 固定直链避免动态镜像节点限速，也便于检查器按版本子串改写（brew 流）。
  url "https://archive.apache.org/dist/maven/maven-3/3.10.3/binaries/apache-maven-3.10.3-bin.tar.gz"
  sha256 "b1700e1b386c37af31b844749c33b478b7074646af6bd7f399eede47538176a1"
  license "Apache-2.0"
  compatibility_version 1

  bottle do
    root_url "https://ghcr.io/v2/bemly/tahoe"
    manifest_sha256 "87aa9144f9cb0b61aa585f677ad7f354e20f5b1788896f4e7164b5608088e8ce"
    sha256 cellar: :any_skip_relocation, tahoe: "e214a80045448f791c6cd0da9bc56104a8c1ddc7c501f74ae76e4bbf0ee17bde"
  end

  # core 的 openjdk（27）在 macOS 上已声明 arm64-only，core maven 依赖裸名
  # openjdk 会在 Intel Mac 上直接判架构失败；本仓同名接管 openjdk 26（x86_64），
  # 依赖必须写全名（见 AGENTS.md §6.3 / §11.13）。
  depends_on "bemly/tahoe/openjdk"
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  conflicts_with "mvnvm", because: "both install `mvn` executables"

  allow_network_access! :test

  def install
    # Windows 批处理文件与 core 保持一致地剔除。
    rm(Dir["bin/*.cmd"])
    chmod 0644, "conf/settings.xml"

    libexec.install Dir["*"]

    # 与 core 相同：让 mavenrc 走本 prefix，保证瓶可重定位。
    inreplace libexec/"bin/mvn", "/usr/local/etc/mavenrc", "#{HOMEBREW_PREFIX}/etc/mavenrc"

    Pathname.glob("#{libexec}/bin/*") do |f|
      next if f.directory?
      next if f.basename.to_s == "m2.conf"

      # JAVA_HOME 指向本仓 openjdk；保留用户已设置的 JAVA_HOME 优先。
      (bin/f.basename).write_env_script f,
                                        JAVA_HOME: "${JAVA_HOME:-#{Formula["bemly/tahoe/openjdk"].opt_prefix}}"
    end

    ver = Utils.safe_popen_read(bin/"mvn", "--version")[/\d+\.\d+\.\d+/]
    odie "版本自检失败：#{ver.inspect}" if ver.blank?
    ohai "maven #{ver}（JAVA_HOME=#{Formula["bemly/tahoe/openjdk"].opt_prefix}）"
  end

  def caveats
    <<~EOS
      maven 已安装为本仓 x86_64 版，依赖 bemly/tahoe/openjdk（core 的 openjdk
      在 macOS 上已 arm64-only，无法在 Intel 上满足 core maven 的依赖）。

      与 homebrew/core 的 maven 同名，二者共用 #{HOMEBREW_PREFIX}/Cellar/maven，
      不能同时安装。从 core 版切换过来：
        brew uninstall maven && brew install #{full_name}
    EOS
  end

  test do
    (testpath/"pom.xml").write <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <project xmlns="https://maven.apache.org/POM/4.0.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
        xsi:schemaLocation="https://maven.apache.org/POM/4.0.0 http://maven.apache.org/maven-v4_0_0.xsd">
        <modelVersion>4.0.0</modelVersion>
        <groupId>org.homebrew</groupId>
        <artifactId>maven-test</artifactId>
        <version>1.0.0-SNAPSHOT</version>
        <properties>
          <maven.compiler.source>1.8</maven.compiler.source>
          <maven.compiler.target>1.8</maven.compiler.target>
          <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
        </properties>
      </project>
    XML

    (testpath/"src/main/java/org/homebrew/MavenTest.java").write <<~JAVA
      package org.homebrew;
      public class MavenTest {
        public static void main(String[] args) {
          System.out.println("Testing Maven with Homebrew!");
        }
      }
    JAVA

    system bin/"mvn", "compile", "-Duser.home=#{testpath}"
    assert_path_exists testpath/"target/classes/org/homebrew/MavenTest.class"
    assert_match version.to_s, shell_output("#{bin}/mvn --version")
  end
end
