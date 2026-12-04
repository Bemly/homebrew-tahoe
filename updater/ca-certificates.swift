// updater/ca-certificates.swift —— 与 Formula/ca-certificates.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `ca-certificates`。

import Foundation

@main
struct CaCertificatesCheck {
    static func main() {
        runCheck(CheckConfig(formula: "ca-certificates", brewName: "ca-certificates"))
    }
}
