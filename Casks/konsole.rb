cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5536"
    sha256 "ad0722e8bcef4c4eb5cb72b154ac3627657796f16eae28b4905304bd5d2f8d9a"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5536/konsole-master-5536-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5536"
    sha256 "a81fb635133bffa3610b639bc7819471b0b2bf399d932aa461beb41684b679b9"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5536/konsole-master-5536-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
