cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5552"
    sha256 "d1638522989b869b4974f438a1de93e4dcda30e7a0aca8fd87e27346d307a079"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5552/konsole-master-5552-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5552"
    sha256 "a18c0964db940a3d423ec4ef1726132dd98120db439bf3b2b23765d267533b64"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5552/konsole-master-5552-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
