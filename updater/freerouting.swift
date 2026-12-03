// updater/freerouting.swift —— 与 Casks/freerouting.rb 一一同名的检查器入口
//
// freerouting（GUI）走 github 流：版本判据同 CLI 版，releases/latest 跳转目标
// tag（v2.6.0），默认前缀 v 剥离后即版本号。下载源是版本化直链
// releases/download/v<ver>/freerouting-<ver>-macos-x64.dmg（89MB）；
// 上游 checksums 清单只覆盖 CLI 资产、不含 dmg → checksumsURL 省略，
// 核心回退下载实算（仅新版本时）。按本 tap 政策上传本仓 Release
//（tag freerouting-<ver>，资产名沿用上游 basename），cask url 指 Release。
// cask 无 bottle 机制，watcher 更新 cask 后不触发 bottle.yml。
// 与 Formula/freerouting-cli.rb 共用同一 release tag，但资产不同、互不干扰。

import Foundation

@main
struct FreeroutingCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "freerouting",
            formulaPath: "Casks",
            isCask: true,
            downloadURL: { version in
                "https://github.com/freerouting/freerouting/releases/download/v\(version)/freerouting-\(version)-macos-x64.dmg"
            },
            checksumsURL: nil,
            uploadRelease: true,
            githubRepo: "freerouting/freerouting"
        ))
    }
}
