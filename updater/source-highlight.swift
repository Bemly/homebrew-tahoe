// updater/source-highlight.swift —— 与 Formula/source-highlight.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `source-highlight`。

import Foundation

@main
struct SourceHighlightCheck {
    static func main() {
        runCheck(CheckConfig(formula: "source-highlight", brewName: "source-highlight"))
    }
}
