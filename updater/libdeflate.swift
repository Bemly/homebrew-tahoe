// updater/libdeflate.swift —— 与 Formula/libdeflate.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `libdeflate`。

import Foundation

@main
struct LibdeflateCheck {
    static func main() {
        runCheck(CheckConfig(formula: "libdeflate", brewName: "libdeflate"))
    }
}
