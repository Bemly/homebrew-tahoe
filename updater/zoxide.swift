// updater/zoxide.swift —— 与 Formula/zoxide.rb 一一同名的检查器入口
//
// github 流：版本判据是 ajeetdsouza/zoxide 的 releases/latest 跳转目标 tag
// （v0.11.0），默认前缀 v 剥离后即版本号。下载源是版本化直链
// releases/download/v<ver>/zoxide-<ver>-x86_64-apple-darwin.tar.gz。
// 上游无 checksums 清单 → checksumsURL 省略，核心下载发布包本地实算 sha。

import Foundation

@main
struct ZoxideCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "zoxide",
            downloadURL: {
                "https://github.com/ajeetdsouza/zoxide/releases/download/v\($0)/zoxide-\($0)-x86_64-apple-darwin.tar.gz"
            },
            githubRepo: "ajeetdsouza/zoxide"))
    }
}
