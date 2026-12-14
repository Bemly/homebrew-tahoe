cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5547"
    sha256 "54c2d52973ebc8e8b17b6636525bbe122e3650b86585f4ffcf2b949a1a3f62f6"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5547/konsole-master-5547-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5547"
    sha256 "031fadb1c76cc116b0e68f14e4d5f7b8fbf6b9aff8d7649dc0eb213bd231dbf3"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5547/konsole-master-5547-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
