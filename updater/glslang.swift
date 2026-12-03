// updater/glslang.swift —— 与 Formula/glslang.rb 一一同名的检查器入口
//
// glslang 走 github 流：版本判据是 KhronosGroup/glslang 的 releases/latest
// 跳转目标 tag（不跟随、不耗 API 限额），tag 无 v 前缀（如 16.7.0），
// githubTagPrefix 置 ""。下载源是版本化直链
// releases/download/<ver>/glslang-<ver>-macos-universal-release.tar.gz；
// 上游无 checksums 清单 → checksumsURL 省略，核心回退下载实算（~13MB，仅新版本时）。
// 改写：url 里版本出现两次（tag 目录 + 文件名），版本子串替换一次全换；
// 公式无显式 version 行——brew 从 URL 扫描能拿到 16.7.0（实测 Version.parse）。
//
// 运行：xcrun swiftc -O updater/UpdaterCore.swift updater/glslang.swift -o /tmp/check-glslang && /tmp/check-glslang
// （须在仓库根目录执行；新增软件照抄本文件改配置即可，见 AGENTS.md §9）
// 注意：Swift 要求实参顺序与 CheckConfig.init 的形参声明一致。

import Foundation

@main
struct GlslangCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "glslang",
            downloadURL: { version in
                "https://github.com/KhronosGroup/glslang/releases/download/\(version)/glslang-\(version)-macos-universal-release.tar.gz"
            },
            githubRepo: "KhronosGroup/glslang",
            githubTagPrefix: ""
        ))
    }
}
