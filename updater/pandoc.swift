// updater/pandoc.swift —— 与 Formula/pandoc.rb 一一同名的检查器入口
//
// pandoc 走 github 流：releases/latest 跳转目标 tag 无 v 前缀（如 3.14），
// githubTagPrefix 置 ""。下载源是版本化直链
// releases/download/<ver>/pandoc-<ver>-x86_64-macOS.zip（文件名含版本）；
// 上游无 checksums 清单 → checksumsURL 省略，核心回退下载实算（~26MB，仅新版本时）。
// 公式无显式 version 行——brew 从 URL 扫描能拿到 3.14（实测 Version.parse）。

import Foundation

@main
struct PandocCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "pandoc",
            downloadURL: { version in
                "https://github.com/jgm/pandoc/releases/download/\(version)/pandoc-\(version)-x86_64-macOS.zip"
            },
            githubRepo: "jgm/pandoc",
            githubTagPrefix: ""
        ))
    }
}
