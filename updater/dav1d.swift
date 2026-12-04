// updater/dav1d.swift —— 与 Formula/dav1d.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `dav1d`。

import Foundation

@main
struct Dav1dCheck {
    static func main() {
        runCheck(CheckConfig(formula: "dav1d", brewName: "dav1d"))
    }
}
