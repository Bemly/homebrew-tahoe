// updater/aida67.swift —— 与 Casks/aida67.rb 一一同名的检查器入口
//
// AIDA67 不在 homebrew/core，走 UpdaterCore 的 github 流：版本判据是
// releases/latest 的跳转目标 tag（HEAD 取 Location，不消耗 GitHub API 限额）。
// 上游 tag 无 "v" 前缀（0.1.0），须显式把 githubTagPrefix 置 nil。
//
// 上游 release 只有 AIDA67.zip 一个 universal 资产、无 checksums 文件 →
// 有更新时回退下载 zip 本地实算（约 8MB，仅检测到新版本时发生），并按本 tap
// 政策上传本仓 Release（tag aida67-<ver>，资产名沿用上游 AIDA67.zip），
// cask url 指本仓 Release（brewui 同机制）。cask 无 bottle 机制，watcher
// 更新 cask 后不触发 bottle.yml。
//
// 注意：Swift 要求实参顺序与 CheckConfig.init 的形参声明一致。

import Foundation

@main
struct Aida67Check {
    static func main() {
        runCheck(CheckConfig(
            formula: "aida67",
            formulaPath: "Casks",
            isCask: true,
            downloadURL: { version in
                "https://github.com/JOHN-decm/AIDA67/releases/download/\(version)/AIDA67.zip"
            },
            checksumsURL: nil,
            uploadRelease: true,
            githubRepo: "JOHN-decm/AIDA67",
            githubTagPrefix: nil
        ))
    }
}
