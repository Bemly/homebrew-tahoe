// updater/boost.swift —— 与 Formula/boost.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `boost`。

import Foundation

@main
struct BoostCheck {
    static func main() {
        runCheck(CheckConfig(formula: "boost", brewName: "boost"))
    }
}
