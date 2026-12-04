// updater/libtiff.swift —— 与 Formula/libtiff.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `libtiff`。

import Foundation

@main
struct LibtiffCheck {
    static func main() {
        runCheck(CheckConfig(formula: "libtiff", brewName: "libtiff"))
    }
}
