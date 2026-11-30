cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5516"
    sha256 "a26b138d4e1631a4af00a7a62d7922d88ba880a2b4292a9f22a59e6e74c48fc6"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5516/konsole-master-5516-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5516"
    sha256 "4b02b7dcde9fe3bf9355745ab7721a9d7d06b26dc3b9d089141e64328f09b415"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5516/konsole-master-5516-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
