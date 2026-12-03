// updater/shellcheck.swift —— 与 Formula/shellcheck.rb 一一同名的检查器入口
//
// shellcheck 走 github 流：releases/latest 跳转目标 tag 带 v 前缀（v0.12.0），
// 默认 githubTagPrefix "v" 剥离后即版本号。下载源是版本化直链
// releases/download/v<ver>/shellcheck-v<ver>-darwin.x86_64.tar.xz（文件名含版本）；
// 上游无 checksums 清单 → checksumsURL 省略，核心回退下载实算（~1.2MB，仅新版本时）。
// 公式无显式 version 行——brew 从 URL 扫描能拿到 0.12.0（实测 Version.parse）。

import Foundation

@main
struct ShellcheckCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "shellcheck",
            downloadURL: { version in
                "https://github.com/koalaman/shellcheck/releases/download/v\(version)/shellcheck-v\(version)-darwin.x86_64.tar.xz"
            },
            githubRepo: "koalaman/shellcheck"
        ))
    }
}
