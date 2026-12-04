// updater/little-cms2.swift —— 与 Formula/little-cms2.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `little-cms2`。

import Foundation

@main
struct LittleCms2Check {
    static func main() {
        runCheck(CheckConfig(formula: "little-cms2", brewName: "little-cms2"))
    }
}
