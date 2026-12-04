// updater/python-setuptools.swift —— 与 Formula/python-setuptools.rb 一一同名的检查器入口
//
// brew JSON 全量流：版本 / 上游直链 / sha256 直接取 formulae.brew.sh 的 core `python-setuptools`。

import Foundation

@main
struct PythonSetuptoolsCheck {
    static func main() {
        runCheck(CheckConfig(formula: "python-setuptools", brewName: "python-setuptools"))
    }
}
