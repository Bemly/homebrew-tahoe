// updater/jpeg-xl.swift —— 与 Formula/jpeg-xl.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `jpeg-xl`。

import Foundation

@main
struct JpegXlCheck {
    static func main() {
        runCheck(CheckConfig(formula: "jpeg-xl", brewName: "jpeg-xl"))
    }
}
