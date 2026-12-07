// updater/assetripper.swift —— 与 Formula/assetripper.rb 一一同名的检查器入口
//
// github 流：版本判据是 AssetRipper/AssetRipper 的 releases/latest 跳转目标 tag，
// 上游 tag 是裸版本号（2.0.0），所以 githubTagPrefix 置空字符串。
// 资产名固定为 AssetRipper_mac_x64.tar.xz；上游无 checksums.txt，
// 核心下载发布包本地实算 sha256（与官方 Release 的 digest 一致）。

import Foundation

@main
struct AssetripperCheck {
    static func main() {
        runCheck(CheckConfig(
            formula: "assetripper",
            downloadURL: { "https://github.com/AssetRipper/AssetRipper/releases/download/\($0)/AssetRipper_mac_x64.tar.xz" },
            githubRepo: "AssetRipper/AssetRipper",
            githubTagPrefix: ""))
    }
}
