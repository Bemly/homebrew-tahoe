cask "freerouting" do
  version "2.6.0"
  sha256 "a280fc8625c5057ee40bc7018c69f8b549de3d0b1b64bf22c545567f9e9a11f5"

  # 镜像到本仓 Release（tag freerouting-2.6.0，资产名沿用上游 basename）：
  # 本 tap 政策是所有 cask 都镜像最新版；上游 dmg 带 GPL 许可协议文本，
  # 但直链稳定、sha 固定，不影响 brew cask 安装（brew 用 curl 下载，不弹许可）。
  # 版本更新由 updater/freerouting.swift 跟 GitHub releases/latest 的 tag，
  # 有更新时下载、上传 Release、改写本文件。
  url "https://github.com/Bemly/homebrew-tahoe/releases/download/freerouting-2.6.0/freerouting-2.6.0-macos-x64.dmg"
  name "Freerouting"
  desc "PCB autorouter with graphical user interface"
  homepage "https://github.com/freerouting/freerouting"

  # Intel-only：包内 freerouting.app 为 thin x86_64（ad hoc 签名，未公证）。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  app "freerouting.app"

  # 上游 app 为 ad hoc 签名（spctl rejected），brew 解包会打上 quarantine，
  # 首次启动会被 Gatekeeper 拦；安装后清掉隔离属性（cask 场景必须处理，
  # 与 formula 不同——formula 在下载阶段已清，见 AGENTS.md §11.1）。
  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-d", "-r", "-s", "com.apple.quarantine", "{{appdir}}/freerouting.app"],
        writable_paths: ["{{appdir}}/freerouting.app"],
        must_succeed:   false
  end

  uninstall quit: "app.freerouting"

  caveats <<~EOS
    Freerouting 图形界面已安装（Intel x86_64，自带 Java 运行时，无需另外装 openjdk）。
    上游 app 为 ad hoc 签名，安装时已自动清除隔离属性；若仍被拦截，可手动：
      xattr -d -r -s com.apple.quarantine /Applications/freerouting.app

    命令行版：`brew install bemly/tahoe/freerouting-cli`。
  EOS
end
