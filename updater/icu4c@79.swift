// updater/icu4c@79.swift —— 与 Formula/icu4c@79.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `icu4c@79`。

import Foundation

@main
struct Icu4cAT79Check {
    static func main() {
        runCheck(CheckConfig(formula: "icu4c@79", brewName: "icu4c@79"))
    }
}
