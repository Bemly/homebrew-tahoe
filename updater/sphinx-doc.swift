// updater/sphinx-doc.swift —— 与 Formula/sphinx-doc.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `sphinx-doc`。

import Foundation

@main
struct SphinxDocCheck {
    static func main() {
        runCheck(CheckConfig(formula: "sphinx-doc", brewName: "sphinx-doc"))
    }
}
