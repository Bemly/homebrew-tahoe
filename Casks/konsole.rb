cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5561"
    sha256 "8816509ba8b4def2bbf8c3624eea85b75b4f5542c00e1240d5e42feffc82e09e"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5561/konsole-master-5561-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5561"
    sha256 "810237c9553081ddf97d6fb6c0f46ab876dc4d3214a5ee4e55198910a321a8b9"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5561/konsole-master-5561-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
