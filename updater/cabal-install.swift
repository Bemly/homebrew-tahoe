// updater/cabal-install.swift —— 与 Formula/cabal-install.rb 一一同名的检查器入口
//
// cabal-install 走 github 流：releases/latest 跳转目标 tag 为
// cabal-install-v<ver>（如 cabal-install-v3.18.2.0），githubTagPrefix 设为
// "cabal-install-v" 剥离后即版本号 3.18.2.0。下载源是版本化直链
// releases/download/cabal-install-v<ver>/cabal-install-<ver>-x86_64-apple-darwin.tar.xz；
// 上游有 SHA256SUMS（含 "./cabal-install-<ver>-x86_64-apple-darwin.tar.xz" 条目），
// checksumsURL 指向它，核心按 asset 精确匹配取 sha（免下载实算）。
// 公式无显式 version 行——brew 从 URL 扫描能拿到 3.18.2.0（实测 Version.parse）。

import Foundation

@main
struct CabalInstallCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "cabal-install",
            asset: { version in "cabal-install-\(version)-x86_64-apple-darwin.tar.xz" },
            downloadURL: { version in
                "https://github.com/haskell/cabal/releases/download/cabal-install-v\(version)/cabal-install-\(version)-x86_64-apple-darwin.tar.xz"
            },
            checksumsURL: { version in
                "https://github.com/haskell/cabal/releases/download/cabal-install-v\(version)/SHA256SUMS"
            },
            githubRepo: "haskell/cabal",
            githubTagPrefix: "cabal-install-v"
        ))
    }
}
