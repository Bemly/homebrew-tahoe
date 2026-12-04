// updater/asciidoc.swift —— 与 Formula/asciidoc.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `asciidoc`。

import Foundation

@main
struct AsciidocCheck {
    static func main() {
        runCheck(CheckConfig(formula: "asciidoc", brewName: "asciidoc"))
    }
}
