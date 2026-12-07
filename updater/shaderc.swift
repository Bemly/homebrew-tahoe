// updater/shaderc.swift —— 与 Formula/shaderc.rb 一一同名的检查器入口
//
// brew 流：google/shaderc 没有 GitHub Releases（releases/latest 为 404），
// 上游只有未版本化的 rolling 构建产物，不能走 github 流；版本判据取自
// formulae.brew.sh 的 shaderc（v2026.5 → 2026.5）。公式 URL 是
// archive/refs/tags/v<ver>.tar.gz，核心按同名公式改写版本与 sha。

import Foundation

@main
struct ShadercCheck {
    static func main() {
        runCheck(CheckConfig(formula: "shaderc", brewName: "shaderc"))
    }
}
