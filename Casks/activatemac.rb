cask "activatemac" do
  version "1.2.1"
  sha256 "1c57323f561beb9c7d1273e254cde47e3f945bd2ff47b3a56181f1973160fd44"

  # 镜像到本仓 Release（tag activatemac-<ver>，资产名含版本）：
  # 本 tap 政策是所有 cask 都镜像最新版；url 用 #{version} 插值，
  # 否则 audit 会因"URL 无版本"要求 sha256 :no_check。
  # 版本更新由 updater/activatemac.swift 跟 GitHub release tag，
  # 有更新时下载、上传 Release、改写本文件。
  url "https://github.com/Bemly/homebrew-tahoe/releases/download/activatemac-#{version}/Activate-#{version}.zip"
  name "ActivateMac"
  desc "Windows-style 'Activate Windows' watermark for macOS"
  homepage "https://github.com/Lakr233/ActivateMac"

  # Universal app（x86_64 + arm64 双切片，实测），单包覆盖双架构。
  # 上游已 Developer ID 签名并公证（spctl accepted），无需清 quarantine。
  depends_on macos: :tahoe

  app "Activate.app"

  uninstall quit: "wiki.qaq.Activate"
end
