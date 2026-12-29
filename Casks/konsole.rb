cask "konsole" do
  # KDE CI 的两个架构独立出包，版本号可能不同；各自维护 version/sha/url。
  # 每个架构镜像到本仓 Release（tag konsole-<该架构版本>），旧快照按架构清理。
  on_arm do
    version "5570"
    sha256 "22cf6a580237b7ff7d8c46164387f70fea6ca35397ca8ac3b2c00860cd15f28c"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5570/konsole-master-5570-macos-clang-arm64.dmg"
  end

  on_intel do
    version "5570"
    sha256 "5fd22713e491f53c5a82ec948691b5245fbfb5bc0d677565c400538deac9e401"
    url "https://github.com/Bemly/homebrew-tahoe/releases/download/konsole-5570/konsole-master-5570-macos-clang-x86_64.dmg"
  end

  name "Konsole"
  desc "KDE terminal emulator"
  homepage "https://konsole.kde.org/"

  # 本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  depends_on macos: :tahoe

  app "konsole.app"

  uninstall quit: "org.kde.konsole"
end
