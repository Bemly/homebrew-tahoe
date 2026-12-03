// updater/activatemac.swift —— 与 Casks/activatemac.rb 一一同名的检查器入口
//
// ActivateMac 走 github 流：版本判据是 Lakr233/ActivateMac 的
// releases/latest 跳转目标 tag（不跟随、不耗 API 限额）；
// tag 无 v 前缀（如 1.2.1），githubTagPrefix 置 ""。
// 下载源是版本化直链 releases/download/<ver>/Activate.app.zip（文件名无版本）；
// 上游无 checksums 清单 → checksumsURL 省略，核心回退下载实算（~1.3MB，
// 仅新版本时）。按本 tap 政策上传本仓 Release（tag activatemac-<ver>，
// 资产名 Activate-<ver>.zip），cask url 指 Release。
// cask 无 bottle 机制，watcher 更新 cask 后不触发 bottle.yml。
//
// 注意：改写时 url 行版本子串替换需同时覆盖 tag 段与资产名段，故资产名
// 有意带版本（Activate-1.2.1.zip），使版本子串替换一次全换。

import Foundation

@main
struct ActivateMacCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "activatemac",
            formulaPath: "Casks",
            isCask: true,
            downloadURL: { version in
                "https://github.com/Lakr233/ActivateMac/releases/download/\(version)/Activate.app.zip"
            },
            checksumsURL: nil,
            uploadRelease: true,
            githubRepo: "Lakr233/ActivateMac",
            githubTagPrefix: ""
        ))
    }
}
