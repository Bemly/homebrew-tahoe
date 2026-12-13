// updater/maven.swift —— 与 Formula/maven.rb 一一同名的检查器入口
//
// brew 流：core 有同名 maven，版本判据取 formulae.brew.sh 的 stable 版本。
// 本仓公式 url 是 archive.apache.org 的官方归档直链（版本子串出现两次），
// 核心替换版本后下载发布包本地实算 sha256。

import Foundation

@main
struct MavenCheck {
    static func main() {
        runCheck(CheckConfig(formula: "maven", brewName: "maven"))
    }
}
