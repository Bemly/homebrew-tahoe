cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5524"
    sha256 "5f7adfa47d9010b3bdf68e804448c943b17fd2c450daaedffc29e1d16ccc56b9"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5524/konsole-master-5524-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5524"
    sha256 "43847e1e4801bff7e70a957f4d9d612d21fce7492f2dd7bb2d312bc29d55f1a6"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5524/konsole-master-5524-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
