// updater/freerouting-cli.swift —— 与 Formula/freerouting-cli.rb 一一同名的检查器入口
//
// freerouting-cli 走 github 流：版本判据是 freerouting/freerouting 的
// releases/latest 跳转目标 tag（v2.6.0），默认前缀 v 剥离后即版本号。
// 下载源是版本化直链 releases/download/v<ver>/freerouting-cli-<ver>-macos-x64.tar.gz；
// 上游有 freerouting-cli-<ver>-checksums.txt（含 macos-x64 条目），
// checksumsURL 指向它，核心按 asset 精确匹配取 sha（免下载实算）。
// 与 Casks/freerouting.rb 共用同一 release tag，但资产不同、互不干扰。
// 公式无显式 version 行——brew 从 URL 扫描能拿到 2.6.0（实测 Version.parse）。

import Foundation

@main
struct FreeroutingCliCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "freerouting-cli",
            asset: { version in "freerouting-cli-\(version)-macos-x64.tar.gz" },
            downloadURL: { version in
                "https://github.com/freerouting/freerouting/releases/download/v\(version)/freerouting-cli-\(version)-macos-x64.tar.gz"
            },
            checksumsURL: { version in
                "https://github.com/freerouting/freerouting/releases/download/v\(version)/freerouting-cli-\(version)-checksums.txt"
            },
            githubRepo: "freerouting/freerouting"
        ))
    }
}
