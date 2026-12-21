# AGENTS.md

> 本文件是 `bemly/tahoe` 仓库的开发约定与运行手册。改动本仓库前先读完本文档。
>
> **提交与推送（硬性约定）**：每次改动完成（代码 / 公式 / cask / 文档）后，
> 一律立即 `git add` + `commit` + `git push origin main`，无需用户再次确认。

## 1. 项目定位

`bemly/tahoe` 是一个 Homebrew 第三方 tap，专为 **Intel（x86_64）Mac 上的 macOS 26（Tahoe）** 提供可直接安装的软件。

Homebrew 官方从 macOS 26 起不再构建 `x86_64_tahoe` bottle（core 中为 0）。本 tap 优先取上游官方 **macOS amd64 预构建包**打包分发到 GHCR（`ghcr.io/v2/bemly/tahoe`）；无预编译的源码软件及无 Intel 瓶的依赖层，统一在 CI（`macos-26-intel`）一次性代编译成瓶，用户端始终装瓶、不在本地编译。

**预编译优先（硬性约束）**：新增或升级软件必须先核查官方或可信上游是否有 macOS x86_64 预编译产物；已有预编译直引公式不得为图省事、跟随 core 或缺少调研而随意改回源码 / 第三方再包装。确需切换分发方式时，必须在 `AGENTS.md` 或提交说明中记录上游证据、切换原因和兼容性验证结果。

### 收录范围（硬性约束）

只收录**同时满足**以下两点的软件：

1. 提供 **x86_64（amd64）macOS** 预编译产物，或可在 `macos-26-intel` 一次性代编译出瓶；
2. 能在 **macOS 26（Tahoe）** 上正常安装运行。

不收录：仅 arm64 的软件、必须在用户本地编译的软件、只支持 Linux 或 macOS 25 及以下的软件。

**例外约定**：

- **arm64-only 自有软件（`afm`）**：`Casks/afm.rb` 使用 `depends_on arch: :arm64`（Intel 直接拒绝安装），`macos: :tahoe` 门槛不变；仅对自有软件开口，不收外部 arm64-only 包。
- **分发修改版专有二进制（`antigravity`）**：在官方 darwin-x64 dmg 上静态改写 `app.asar`（中文汉化 + 补充词典 + 页内 Gemini 娘挂件 + 禁用自更新）后 ad-hoc 重签并重打 dmg 发布。约束：构建必须由 `Widgets/antigravity-niang/build.sh` 一条命令复现、版本动态取自官方下载页、官方输入按「版本-构建号」在 `official-sha256.txt` pin SHA-256 并核对 GCS size/generation、每步设硬质量门、`RELEASE-NOTES.template` 如实披露上游许可状态。

## 2. 命名约定

| 项 | 值 | 说明 |
| --- | --- | --- |
| tap 名 | `bemly/tahoe` | 用户使用时的名字，**不得改写** |
| 仓库名 | `bemly/homebrew-tahoe` | GitHub 仓库名必须带 `homebrew-` 前缀，`brew tap bemly/tahoe` 才能简写解析 |
| 公式 / Cask 目录 | `Formula/` / `Casks/` | 标准 Homebrew 布局 |
| 依赖引用全名 | `bemly/tahoe/<name>` | 指向本 tap 的依赖必须写全名（裸名永远解析到 core） |
| 依赖改名 | 默认同名接管 | 本仓运行时依赖统一使用 core 原名并写全名；`keg_only` 按 core 语义保留。跨 tap 同名包不能共存，切换时必须卸载 Core 版（见 6.3） |

## 3. 目录结构

```
homebrew-tahoe/
├── AGENTS.md                          # 本文件：开发约定与索引
├── README.md / README.zh.md           # 面向用户的使用说明（英文 / 中文）
├── Formula/                           # 191 个公式（71 个预编译 + 120 个源码）
├── Casks/                             # 29 个 cask（桌面 app / 输入法）
├── Patches/                           # glib / libssh2 / libtool / python 补丁
├── Widgets/antigravity-niang/         # antigravity 补丁成品构建（挂件源码 + asar 工具 + build.sh）
├── Widgets/toshllm/                  # ToshLLM 源码构建、引擎 pin 校验、dmg 上传与 sidecar
├── audit_exceptions/                  # 装后 audit 豁免（mismatched_binary_allowlist.json）
├── updater/
│   ├── UpdaterCore.swift              # 检查器共享核心（版本来源 / 比对 / 改写 / 输出协议）
│   └── <name>.swift                   # 208 个检查器入口，与 Formula|Casks 一一同名
└── .github/workflows/
    ├── watch-updates.yml              # 每日自动 + 手动触发的批量版本 watcher（ubuntu-latest + Swift）
    ├── bottle.yml                     # 手动触发的制瓶 + 推 GHCR（macos-26-intel）
    ├── patched.yml                    # 手动触发的补丁成品构建 + cask lint（macos-26-intel）
    └── sysroots.yml                   # 手动触发的交叉编译 sysroot 构建（发 Release）
```

## 4. 公式与 Cask 编写规范

标准公式骨架：

```ruby
class Xxx < Formula
  desc     "..."                       # 一句话，≤80 字符
  homepage "..."
  # 不要写与 URL 扫描结果相同的 version 行（audit 判冗余）；仅 URL 扫错或扫不出时显式声明
  url      "https://.../xxx_X.Y.Z_macOS_amd64.zip"
  sha256   "..."
  license  "..."                       # 闭源软件省略 license 行

  depends_on arch: :x86_64             # 强制 Intel
  depends_on macos: :tahoe             # 强制 macOS 26+

  def install; end                     # 安装，结尾做架构与版本自检
  def caveats; end                     # 可选：使用提示
  test do ... end                      # brew test 用例
end
```

要点：

- **`depends_on arch: :x86_64` + `depends_on macos: :tahoe` 是公式硬门槛**（`opencode` / `ripgrep` 为双架构例外，保留 `macos: :tahoe`）。
- **勿写 `def pre_install` 与 `def post_install`**：Homebrew `Formula` 并无 `pre_install` 生命周期钩子（写了也不会被调用），且 Homebrew 6+ 已废弃命令式 `post_install`（style 拒绝）。二进制架构与版本校验一律放在 `def install` 尾部，或用声明式 `post_install_steps`（全仓所有公式已迁移清零）。
- **`bottle do` 块不要手填**：由 `bottle.yml` 制瓶后自动写回，标签为纯系统名 `tahoe`。
- **桌面 app / 输入法走 `Casks/`**：cask 无 bottle 机制，全部将安装包镜像到本仓 GitHub Release（`uploadRelease: true`）。全仓 cask 统一使用声明式 `preflight_steps` / `postflight_steps`（禁止命令式 `preflight do` / `postflight do`）。

## 5. Workflow 约定

**`watch-updates.yml` 是唯一允许 `schedule` 的 workflow**：每天 UTC 04:00（北京时间 12:00）自动运行一次，同时保留 `workflow_dispatch` 手动入口；其余 workflow 只允许 `workflow_dispatch` 手动触发。所有 workflow 严禁 `push` / `pull_request` 自动触发。

| 约定 | 实现 |
| --- | --- |
| 检查与制瓶分离 | 版本检查用 `ubuntu-latest`（Swift 检查器用 `swiftc -O` 编译运行，禁用解释器模式）；制瓶必须跑在 `macos-26-intel` 才产出 `x86_64_tahoe` 标签 |
| 一次 runner 出多瓶 | `watch-updates.yml` 仅扫全仓，仅触发**一次** `bottle.yml`（逗号列表传入公式，绝不逐个触发、绝不传 cask 名）；公式候选补丁上传为 Actions artifact，`bottle.yml` 用 `watcher_run_id` 下载并应用到 `main` 工作区，**每包推瓶成功后立即单独提交该包的新版本+瓶块到 `main`**，不创建分支；单包失败只跳过该包（子 shell 隔离 + 汇总 `failed` 列表后步骤才红），后续公式继续制瓶；遇到依赖外部补丁构建的成品 cask（`antigravity`）且上下游都已就绪时自动触发一次 `patched.yml` |
| 递归依赖门控 | `bottle.yml` 在 `brew readall` 后用 `brew deps --declared` 递归检查依赖：目标本体与本批待构建公式展开**构建+运行时**闭包，已有瓶的依赖只展开运行时闭包（不再误查 Core 瓶的构建依赖，也不受本机旧安装回执污染）；本仓依赖必须已有 `tahoe` 瓶（同批由拓扑排序出瓶者豁免），core 依赖经 formulae.brew.sh API 查无 `tahoe`/`x86_64_tahoe`/`all` 瓶即阻断；`std_cmake_args` 隐式裸 cmake 由 workflow 预装本仓 cmake 满足（`allow_unbottled_core: true` 仅作临时放行开关） |
| 重型任务走 CI | `patched.yml` 在 `macos-26-intel` 执行 `antigravity` 补丁构建与 `toshllm` 源码构建，上传 Release、写回 sidecar sha 并跑 `brew style`/`audit --strict`；开发机只跑轻量验证，避免卡死 |
| 交叉 sysroot 构建 | `sysroots.yml` 在 `macos-26` / `ubuntu-22.04` 构建 `openssl-macos-arm64` 与 `linux-sysroot-x64/a64` 并发布到 GitHub Release（目标端头库不进 `Formula/` 或 GHCR），默认 `openssl_version` 与 `openssl@4` 对齐 |
| 控制 GitHub 负载 | `fetch-depth: 1`；brew 流走 `formulae.brew.sh`、github 流走 `HEAD releases/latest` 跳转（不耗 API 限额）；优先读 `checksums.txt`；配 `concurrency` 防并发互踩 |

## 6. 当前收录

> **191 个公式（71 个预编译直引 + 120 个源码包）**，`updater/` 共 208 个检查器（另有 `UpdaterCore.swift`）。

### 6.1 预编译直引（上游 macOS Intel 包）

| 软件 | 版本 | 来源 | 备注 |
| --- | --- | --- | --- |
| `aarch64-unknown-linux-gnu` | 15.2.0 | messense 交叉工具链 GitHub Releases | 只收 Intel host 段；交叉到 aarch64 Linux；github 流 + `.sha256` sidecar；运行时依赖走本源 `guile`/`python@3.14`/`xz`/`zstd` |
| `antigravity-cli` | 1.5.14 | Google GCS `antigravity-public` 的 `cli_mac_x64.tar.gz`（按构建号分目录） | 扁平裸二进制装成 `agy`；customRelease 跟官方 auto-updater manifest（只给 sha512，核心回退下载实算）；core 无同名公式 |
| `assetripper` | 2.0.0 | GitHub `AssetRipper_mac_x64.tar.xz`（官方 Intel 预编译） | thin x86_64 单文件本地 Web GUI + 同目录 capstone dylib；零 brew 依赖；`--version` 自检；github 流 tag 裸版本号；core / cask 无同名 |
| `boost@1.85` | 1.85.0 | MarkusJx/prebuilt-boost GitHub `boost-<ver>-macos-13-clang-static+shared-x86.tar.gz` | 第三方预编译 static+shared；dylib 补 `@rpath` + ad-hoc 重签；与 core 同名；freeling 依赖 |
| `bun` | 1.4.5 | GitHub `bun-darwin-x64.zip` | 单二进制 + `bunx` 软链；显式 version 行；github 流（tag `bun-v`）+ `SHASUMS256.txt`；与 core 同名 |
| `cabal-install` | 3.18.2.0 | GitHub `cabal-install-<ver>-x86_64-apple-darwin.tar.xz` | 官方 Intel 裸二进制（零 brew 依赖、不含 ghc）；github 流 tag `cabal-install-v` + `SHA256SUMS`；与 core 同名 |
| `pandoc` | 3.14 | GitHub `pandoc-<ver>-x86_64-macOS.zip` | 官方 Intel 预编译（含 man 页）；github 流 tag 无 v；与 core 同名 |
| `shellcheck` | 0.12.0 | GitHub `shellcheck-v<ver>-darwin.x86_64.tar.xz` | 官方 Intel 裸二进制 + man 页；github 流 tag 带 v；与 core 同名 |
| `caddy` | 2.11.9 | 官方 `caddy_<ver>_mac_amd64.tar.gz` | 扁平包；H2/H3 基线；brew 模板流 |
| `chisel` | 1.12.0 | GitHub `chisel_<ver>_darwin_amd64.gz` | gzip 裸二进制；github 流；与 core 同名异物 |
| `cmake` | 4.5.1 | Kitware GitHub `cmake-<ver>-macos-universal.tar.gz` | universal；core 无 Intel 瓶；brew 模板流 |
| `cmd` | 1.45.0 | npm `command-code` tarball | 纯 JS 装进 libexec；依赖本 tap node；不检查更新 |
| `deepseek-harness` | 0.2.2-rc.5 | npm `@deepseek-ai/dsh` tarball | 纯 JS；`dsh web`；依赖本 tap node；跟 npm latest |
| `docker` | 29.10.0 | Docker 官方 `mac/static/stable/x86_64/docker-<ver>.tgz` | Docker 静态 CLI + 自动生成补全；brew 模板流；与 core 同名 |
| `docker-buildx` | 0.39.1 | GitHub 裸二进制 `buildx-v<ver>.darwin-amd64` | brew 模板流 |
| `docker-compose` | 5.8.0 | GitHub 裸二进制 `docker-compose-darwin-x86_64` | 文件名无版本；brew 模板流 |
| `dotnet` | 11.0.100 | 官方 builds.dotnet.microsoft.com `dotnet-sdk-<ver>-osx-x64.tar.gz` | .NET SDK；整包进 prefix + `write_exec_script`；显式 version 行；customRelease 跟 release-metadata API；与 core 同名 |
| `exiftool` | 13.55 | SourceForge `Image-ExifTool-<ver>.tar.gz` | 纯 Perl 直装；与 core 同名同物 |
| `fastfetch` | 2.71.0 | GitHub `fastfetch-macos-amd64.tar.gz` | release tag 无 `v`；brew 模板流 |
| `freerouting-cli` | 2.6.0 | GitHub `freerouting-cli-<ver>-macos-x64.tar.gz` | 官方 Intel 裸二进制（自带 Java 运行时、零 brew 依赖）；github 流 tag 带 v + checksums；与 GUI cask 共用 tag |
| `ffmpeg` | 9.0.2 | evermeet 静态 `ffmpeg-<ver>.zip` | 单二进制；版本跟 core ffmpeg |
| `ffplay` | 9.0.2 | evermeet 静态 `ffplay-<ver>.zip` | 同上；core 无同名公式 |
| `ffprobe` | 9.0.2 | evermeet 静态 `ffprobe-<ver>.zip` | 同上；core 无同名公式 |
| `ffserver` | 3.4.2 | evermeet 静态 `ffserver-3.4.2.zip` | 上游 4.0 已移除；不检查更新 |
| `fish` | 4.9.3 | 官方 `fish-<ver>.app.zip` 内 unix 树 | universal Intel 切片；只装 `base/` |
| `frida-server` | 17.27.5 | GitHub `frida-server-<ver>-macos-x86_64.xz` | 裸二进制；github 流；需 sudo |
| `fzf` | 0.75.0 | GitHub `fzf-<ver>-darwin_amd64.tar.gz` | 单二进制；github 流 |
| `gh` | 2.105.0 | GitHub `gh_<ver>_macOS_amd64.zip` | brew 模板流；sha 走 checksums.txt |
| `git-lfs` | 3.8.1 | GitHub `git-lfs-darwin-amd64-v<ver>.zip` | 全套 man；brew 模板流 |
| `glslang` | 16.7.0 | GitHub `glslang-<ver>-macos-universal-release.tar.gz` | 官方 universal 预编译（bin + include + 静态库）；零 brew 依赖；github 流；与 core 同名 |
| `go` | 1.27.4 | 官方 `go<ver>.darwin-amd64.tar.gz` | 完整工具链；零依赖；显式 version 行 |
| `h2spec` | 2.6.0 | GitHub `h2spec_darwin_amd64.tar.gz` | 单二进制；brew 模板流 |
| `hyperfine` | 2.0.0 | GitHub `hyperfine-v<ver>-x86_64-apple-darwin.tar.gz` | 带 man/补全；brew 模板流 |
| `iperf3` | 3.22.1 | userdocs `iperf3-amd64-osx-15` | 静态零依赖；customRelease 取最大世代 |
| `jadx` | 1.5.7 | GitHub `jadx-<ver>.zip` | 官方预编译（`jadx` + `jadx-gui`）；依赖本 tap `openjdk`；github 流；与 core 同名 |
| `jpeg-turbo` | 3.2.1 | 官方 macOS universal2 DMG | 解 pkg、thin x86_64、改 dylib/rpath；qemu 依赖 |
| `lima` | 2.3.0 | GitHub `lima-<ver>-Darwin-x86_64.tar.gz` | 官方预编译全套 bin/libexec/share；github 流 + `SHA256SUMS`；与 core 同名 |
| `llvm` | 19.1.7 | GitHub `LLVM-19.1.7-macOS-X64.tar.xz` | pinned（20+ 仅 ARM64）；keg-only；`LIBCLANG_PATH` |
| `llvm-mingw` | 20261117 | mstorsjo/llvm-mingw 预编译 | Intel host 交叉到 Windows；github 流 |
| `libjlinkarm` | 9.98 | SEGGER 官方 `JLink_MacOSX.pkg`（Intel） | POST 接受下载条款；验签/公证；只装 `libjlinkarm` dylib 并改 `@rpath`；专有许可；customRelease 自动升级 |
| `mufetch` | 0.1.1 | GitHub `mufetch_darwin_x86_64.tar.gz` | tar 无顶层目录；sha 走 checksums.txt |
| `nasm` | 3.02 | 官方 `nasm-<ver>-macosx.zip` | universal 预编译 thin x86_64；SVT-AV1 构建依赖；customRelease；与 core 同名 |
| `ninja` | 1.13.2 | GitHub `ninja-mac.zip` | universal；core 有瓶仍镜像 |
| `nzbget` | 26.3 | nzbgetcom GitHub `nzbget-<ver>-bin-macos-x64.zip` | 官方 Intel 预编译；CLI + WebUI；运行时依赖本仓 `sevenzip`；与 core 同名 |
| `node` | 26.13.1 | 官方 `node-v<ver>-darwin-x64.tar.gz` | 显式 version 行；brew 模板流 |
| `node@20` | 20.20.2 | 官方 `node-v20.x-darwin-x64.tar.gz` | 显式 version 行；与 core 同名 |
| `node@22` | 22.23.5 | 官方 `node-v22.x-darwin-x64.tar.gz` | 显式 version 行 |
| `node@24` | 24.22.3 | 官方 `node-v24.x-darwin-x64.tar.gz` | 显式 version 行 |
| `opencode` | 1.19.6 | anomalyco raw 公式（双架构） | Intel 走瓶、ARM 直链；依赖 `ripgrep` |
| `openjdk` | 26.0.2.1_macos | jdk.java.net GA `macos-x64_bin.tar.gz` | keg-only；customRelease；与 core 同名 |
| `openjdk@17` | 17.0.21 | Adoptium Temurin x64 tar.gz | customRelease API；keg-only |
| `openjdk@21` | 21.0.13 | Adoptium Temurin x64 tar.gz | customRelease API；keg-only |
| `openjdk@26` | 26.0.2.1_macos | jdk.java.net GA（锁 26 线） | 与 `openjdk` 同源同物 |
| `postgresql@13` | 13.23 | EDB `postgresql-<ver>-1-osx-binaries.zip` | 只装 bin/include/lib/share（跳过 pgAdmin 等 app）；`keg_only`（自带 openssl/icu 会撞 core）；与 core 同名 |
| `protobuf` | 36.2 | 官方 `protoc-<ver>-osx-x86_64.zip` | 预编译；与 core 同名 |
| `ripgrep` | 16.0.0 | 官方 macOS 双架构预编译 | `rg` + man/补全；零构建依赖；opencode 依赖 |
| `rustup` | 1.29.4 | static.rust-lang.org 裸二进制 | cargo/rustc 垫片；跟 release-stable.toml |
| `scrcpy` | 5.0.1 | GitHub `scrcpy-macos-x86_64-v<ver>.tar.gz` | 静态；整包进 libexec |
| `sevenzip` | 26.06 | ip7z GitHub `7z2606-mac-x64.tar.xz` | 官方 Intel 预编译；由 `binwalk`、`nzbget`、`jpeg-turbo` 闭环引用；与 core 同名 |
| `sst` | 4.17.2 | anomalyco raw（Intel 段） | `sst version` 取版本 |
| `starship` | 1.27.0 | GitHub `starship-x86_64-apple-darwin.tar.gz` | 单二进制 + 生成补全；github 流；与 core 同名 |
| `swig` | 4.5.1 | PyPI `swig-4.5.1-py3-none-macosx_10_9_universal2.whl` | 第三方 universal2 wheel，thin x86_64 后 ad-hoc 重签；customRelease 跟 PyPI JSON；libftdi 构建依赖 |
| `swift` | 6.4.2 | swift.org 官方 `swift-<ver>-RELEASE-osx.pkg` | 重打包只暴露 `swift`/`swiftc`；customRelease |
| `torpedo` | 0.0.13 | anomalyco raw（Intel 段） | 无版本命令，不做版本自检 |
| `x86_64-unknown-linux-gnu` | 15.2.0 | messense 预编译（Intel host） | 203MB；`.sha256` sidecar；运行时依赖走本源 `guile`/`python@3.14`/`xz`/`zstd` |
| `xcodegen` | 2.48.0 | GitHub `xcodegen.zip` | 官方 universal 预编译（二进制 + `SettingPresets`）；github 流；与 core 同名 |
| `xcodes` | 2.2.1 | GitHub `xcodes.zip` | 官方 universal 预编译（Developer ID 签名 + 公证）；github 流 tag 无 v；与 core 同名（core 无 Intel 瓶、会源码编译） |
| `yt-dlp` | 2026.10.26 | GitHub `yt-dlp_macos` 单二进制 | universal；零依赖；brew 模板流 |
| `z3` | 5.3.3 | 官方 `z3-<ver>-x64-osx-13.3.zip` | 预编译；显式 version（URL 会扫成 13.3） |
| `zig` | 0.17.1 | 官方 `zig-x86_64-macos-<ver>.tar.xz` | 预编译；与 core 同名 |
| `zoxide` | 0.11.0 | GitHub `zoxide-<ver>-x86_64-apple-darwin.tar.gz` | 官方 Intel 预编译，thin x86_64 + man 页与三 shell 补全；零 brew 依赖；github 流；与 core 同名 |

### 6.2 源码 / 代编译（core 拷入或上游源码）

| 软件 | 版本 | 来源 | 备注 |
| --- | --- | --- | --- |
| `abseil` | 20260817.0 | core 拷入（源码） | 本仓 CMake；不构建 test helpers，移除 googletest 依赖；与 core 同名 |
| `asciidoc` | 10.2.1 | core 同名接管（源码） | AsciiDoc 文本处理器；依赖本仓 `python@3.15`/`source-highlight`；jpeg-xl man 页构建 |
| `ca-certificates` | 2026-12-03 | core 同名接管（源码） | Mozilla CA 根证书；零依赖；certifi 依赖 |
| `certifi` | 2026.11.20 | core 同名接管（源码） | Python CA bundle；依赖本仓 `ca-certificates`/`python-setuptools`/`python@3.15`；sphinx-doc 依赖 |
| `python-setuptools` | 84.2.1 | core 同名接管（源码） | Python 包管理工具；依赖本仓 `python@3.15`；certifi 构建依赖 |
| `aom` | 3.15.3 | core 同名接管（源码） | AV1 编解码库；cmake；依赖本仓 `cmake`/`pkgconf`/`libvmaf`/`nasm`；libavif 依赖 |
| `boost` | 1.92.0 | core 同名接管（源码） | C++ 库；依赖本仓 `icu4c@79`/`xz`/`zstd`；source-highlight 依赖 |
| `dav1d` | 1.5.5 | core 同名接管（源码） | AV1 解码器；meson/ninja；依赖本仓 `nasm`；libavif 依赖 |
| `giflib` | 6.1.3 | core 同名接管（源码） | GIF 库；webp/little-cms2/jpeg-xl 依赖 |
| `highway` | 1.4.0 | core 同名接管（源码） | SIMD 库；本仓 cmake；jpeg-xl 依赖 |
| `icu4c@79` | 79.1 | core 同名接管（源码） | `keg_only :shadowed_by_macos`；boost 依赖 |
| `imath` | 3.2.3 | core 同名接管（源码） | Imath 数学库；cmake；openexr/jpeg-xl 依赖 |
| `jpeg-xl` | 0.13.0 | core 同名接管（源码） | JPEG XL 编解码，提供 `cjxl`/`djxl`；cmake；依赖本仓 `giflib`/`highway`/`imath`/`little-cms2`/`openexr` 等 |
| `libavif` | 1.4.2 | core 同名接管（源码） | AVIF 编解码，提供 `avifenc`/`avifdec`；cmake；依赖本仓 `aom`/`dav1d` |
| `libdeflate` | 1.27 | core 同名接管（源码） | 快速压缩库；cmake；openexr 依赖 |
| `libtiff` | 4.7.2 | core 同名接管（源码） | TIFF 库；依赖本仓 `webp`/`jpeg-turbo`/`xz`/`zstd` |
| `libvmaf` | 3.2.1 | core 同名接管（源码） | 视频质量评估库；meson/ninja；aom 依赖 |
| `little-cms2` | 2.20 | core 同名接管（源码） | Little CMS 色彩管理；依赖本仓 `jpeg-turbo`/`libtiff` |
| `openexr` | 3.5.5 | core 同名接管（源码） | OpenEXR 库；cmake；依赖本仓 `imath`/`libdeflate`/`openjph` |
| `openjph` | 0.33.0 | core 同名接管（源码） | JPEG2000 编码库；cmake；依赖本仓 `libtiff` |
| `source-highlight` | 3.1.9 | core 同名接管（源码） | 源码高亮工具；autotools；依赖本仓 `boost`；asciidoc 依赖 |
| `sphinx-doc` | 9.2.0 | core 同名接管（源码） | Python 文档生成器；依赖本仓 `python@3.15`；jpeg-xl 构建依赖 |
| `webp` | 1.6.0 | core 同名接管（源码） | WebP 库；cmake；依赖本仓 `giflib`/`jpeg-turbo`/`libpng` |
| `aria2` | 1.37.0 | core 拷入（源码） | autotools；`c-ares`/`libssh2`/`sqlite`/openssl@4 |
| `audio.cpp` | 2026.11.24-0894a7cb | Bemly fork 固定 commit | CMake + in-tree ggml；Metal、三组 ASR 模型、Silero VAD 与预编译 metallib；gitHead 跟踪 main |
| `automake` | 1.20 | core 拷入（源码） | 纯 autotools；无运行时依赖 |
| `bash` | 5.3.20 | core 拷入（源码） | `ncurses`/readline/gettext；与 core 同名 |
| `bdw-gc` | 8.2.12 | core 同名接管（源码） | CMake；guile 与交叉工具链依赖 |
| `bison` | 3.8.2 | core 同名接管（源码） | 最小源码瓶；系统 bison 2.3 不满足 Graphviz/QEMU ≥3.0；`keg_only :provided_by_macos` |
| `binwalk` | 3.1.0 | 上游源码 tar.gz | 内嵌官方 Rust 1.91.1 rustc/cargo/rust-std 构建资源；backport `7zz`；运行时依赖本仓 `sevenzip`；与 core 同名 |
| `brotli` | 1.2.1 | core 同名接管（源码） | cmake；curl3 依赖 |
| `c-ares` | 1.34.9 | core 同名接管（源码） | cmake；aria2/nghttp2 依赖 |
| `capstone` | 5.0.9 | core 拷入（源码） | cmake；gettext；qemu 依赖 |
| `confuse` | 3.4 | core 同名接管（源码） | autotools；libftdi 依赖 |
| `curl3` | 8.23.0 | core 拷入（源码） | 改名 + `--enable-proxy-http3`；纯客户端；`brotli`/`libpsl`/`libssh2`/`libidn2`/`openssl@4`/`zstd` |
| `dtc` | 1.8.1 | core 拷入（源码） | meson；依赖 `libyaml`；qemu 依赖 |
| `dynet` | 2.1.2 | core 同名接管（源码） | cmake；`eigen@3` 依赖；freeling 依赖；`revision` 与 core 同步；上游 2020 停更 |
| `eigen@3` | 3.4.1 | core 同名接管（源码） | cmake；`keg_only :versioned_formula`；`dynet` 依赖 |
| `flashrom` | 1.8.0 | core 拷入（源码） | meson；libftdi/libjaylink/libusb/openssl@4；Intel DirectHW |
| `freeling` | 4.2.1 | core 同名接管（源码） | cmake；解捆自带 dynet/eigen；依赖本 tap `boost@1.85`/`icu4c@78`/`dynet`；`revision` 与 core 同步 |
| `gettext` | 1.0 | core 同名接管（源码） | autotools；libintl/libasprintf；依赖本 tap `json-c`/`libunistring` |
| `git` | 2.56.1 | core 拷入（源码） | make；`pcre2`/`gettext`（macOS 用 CommonCrypto，`openssl@4` 仅在 `on_linux`）；与 core 同名 |
| `glib` | 2.90.1 | core 同名接管（源码） | meson；libslirp/qemu 依赖；`pcre2`/`gettext` |
| `gmp` | 6.3.0 | core 同名接管（源码） | autotools；gnutls/guile/nettle 依赖 |
| `gnu-sed` | 4.10 | core 同名接管（源码） | 最小源码瓶；Guile 与交叉工具链构建依赖 |
| `gnupg` | 2.5.24 | core 同名接管（源码） | autotools；依赖本 tap `gnutls`/`libusb`/`readline`/`gettext` + 同名 GnuPG C 库全家桶；`revision` 与 core 同步 |
| `gnutls` | 3.8.14 | core 同名接管（源码） | autotools；`libidn2`/`nettle`/`p11-kit`/`gmp`/`libtasn1`/`libunistring`/`gettext` |
| `graphviz` | 16.1.2 | core 拷入（源码） | 零第三方渲染插件；autotools |
| `guile` | 3.0.11 | core 同名接管（源码） | bdw-gc/gmp/libunistring…；交叉工具链依赖 |
| `icu4c@78` | 78.3 | core 同名接管（源码） | autotools；`keg_only`；freeling 依赖；`revision` 与 core 同步 |
| `ideviceinstaller` | 1.2.0 | core 拷入（源码） | iOS app 安装工具；依赖本仓 idevice 栈与 `libzip`；与 core 同名 |
| `jemalloc` | 5.4.0 | core 同名接管（源码） | autotools；nghttp2 依赖 |
| `json-c` | 0.19 | core 同名接管（源码） | cmake；gettext 依赖 |
| `ldid` | 2.1.5 | core 拷入（源码） | Mach-O 签名工具；依赖本仓 `libplist`/openssl@3；上游停更，锁定版本 |
| `libassuan` | 3.0.2 | core 同名接管（源码） | autotools；`gnupg`/`pinentry` 依赖；依赖 `libgpg-error` |
| `libev` | 4.33 | core 同名接管（源码） | autotools；nghttp2 依赖 |
| `libftdi` | 1.5 | core 同名接管（源码） | CMake + Core 补丁；boost@1.85/confuse/libusb；swig 构建 |
| `libgcrypt` | 1.12.4 | core 同名接管（源码） | autotools；`gnupg` 依赖；依赖 `libgpg-error` |
| `libgpg-error` | 1.61 | core 同名接管（源码） | autotools；GnuPG 全家桶基础库；依赖 `gettext` |
| `libidn2` | 2.3.8 | core 同名接管（源码） | autotools；curl3/gnutls/libpsl/wget 依赖 |
| `libimobiledevice` | 1.4.0 | core 拷入（源码） | idevice 栈主包；30+ 工具；全部依赖自瓶化 |
| `libimobiledevice-glue` | 1.3.3 | core 拷入（源码） | 依赖 `libplist` |
| `libjaylink` | 0.5.0 | core 同名接管（源码） | meson；libusb；flashrom J-Link 依赖 |
| `libksba` | 1.9.1 | core 同名接管（源码） | autotools；`gnupg` 依赖；依赖 `libgpg-error` |
| `libnghttp2` | 1.71.0 | core 同名接管（源码） | lib-only；curl3/nghttp2 依赖 |
| `libnghttp3` | 1.19.0 | core 拷入（源码） | cmake；curl3 依赖 |
| `libngtcp2` | 1.26.0 | core 拷入（源码） | cmake；openssl@4 |
| `libplist` | 2.8.1 | core 拷入（源码） | idevice 栈叶子 |
| `libpng` | 1.6.59 | core 同名接管（源码） | autotools；qemu 依赖 |
| `libpsl` | 0.23.3 | core 同名接管（源码） | autotools；curl3/wget 依赖 |
| `libslirp` | 4.9.7 | core 拷入（源码） | meson；`glib`；qemu 依赖 |
| `libssh` | 0.12.2 | core 同名接管（源码） | cmake；openssl@4 |
| `libssh2` | 1.11.1 | core 同名接管（源码） | autotools；aria2/curl3 依赖；openssl@4 |
| `libtatsu` | 1.1.1 | core 拷入（源码） | TSS 库；revision 与 core 同步 |
| `libtasn1` | 4.21.0 | core 同名接管（源码） | autotools；gnutls/libimobiledevice/p11-kit 依赖 |
| `libunistring` | 1.5 | core 同名接管（源码） | autotools；gettext/gnutls/guile/libidn2/wget 依赖 |
| `libusb` | 1.0.30 | core 同名接管（源码） | autotools；gnupg/qemu 依赖 |
| `libusbmuxd` | 2.1.1 | core 拷入（源码） | idevice USB 复用；revision 同步 |
| `libyaml` | 0.2.5 | core 同名接管（源码） | autotools；dtc 依赖 |
| `libzip` | 1.12.1 | core 拷入（源码） | ZIP 库与工具；CMake；依赖本仓 `cmake`/`xz`/`zstd`；与 core 同名 |
| `llama.cpp` | 2026.11.24-6a6de2cd | Bemly fork 固定 commit | CMake + in-tree ggml；Metal server/bench/perplexity、动态 MoE 与内核指纹；gitHead 跟踪 main |
| `lzo` | 2.10 | core 同名接管（源码） | autotools；qemu 依赖 |
| `lz4` | 1.11.1 | core 同名接管（源码） | make + cmake；zstd 依赖 |
| `make` | 4.4.1 | core 拷入（源码） | 装成 `gmake`；与 core 同名 |
| `maven` | 3.10.3 | core 同名接管（Java 包） | Apache 官方归档直链；依赖本仓 `openjdk`（core 版已 arm64-only，见 §11.13）；与 core 同名 |
| `mercurial` | 7.2.4 | core 拷入（源码） | `pip install` + `contrib/chg`；依赖本 tap `python@3.11`（避开 Python 3.15 反爬补丁）；与 core 同名 |
| `meson` | 1.12.1 | core 拷入（pip 安装） | 依赖本 tap `ninja` + `python@3.15`；与 core 同名 |
| `mpdecimal` | 4.0.1 | core 同名接管（源码） | autotools；python 家族依赖 |
| `ncurses` | 6.6 | core 同名接管（源码） | autotools；`keg_only :provided_by_macos`；bash/qemu 依赖 |
| `neofetch` | 7.1.0 | GitHub archive tag（纯脚本） | 已归档最后一版；不检查更新 |
| `nettle` | 4.0 | core 同名接管（源码） | autotools；gnutls 依赖；gmp |
| `nghttp2` | 1.71.0 | core 拷入（源码） | `--enable-app`；`c-ares`/jemalloc/libev/libnghttp2/openssl@3 |
| `npth` | 1.8 | core 同名接管（源码） | autotools；`gnupg` 依赖；零运行时依赖 |
| `p11-kit` | 0.26.6 | core 同名接管（源码） | meson；gnutls 依赖；libtasn1 |
| `openssl@3` | 3.5.9 | core 同名接管（源码） | 固定 3.5 线；`keg_only :provided_by_macos`；Python 3.11/nghttp2/socat 依赖 |
| `openssl@4` | 4.1.0 | core 同名接管（源码） | 固定 4.1 线；Python 3.14/3.15、curl3、wget 等依赖；与 3.x ABI 隔离 |
| `pcre2` | 10.49 | core 同名接管（源码） | autotools；git/glib 依赖 |
| `pinentry` | 1.3.3 | core 同名接管（源码） | autotools；`gnupg` 依赖；依赖 `libassuan`/`libgpg-error` |
| `pixman` | 0.46.4 | core 同名接管（源码） | meson；qemu 依赖 |
| `pkgconf` | 3.0.11 | core 同名接管（源码） | autotools；提供 `pkgconf` 与 `pkg-config` 兼容入口 |
| `python@3.11` | 3.11.18 | core 拷入（源码） | `mpdecimal`/`sqlite`/openssl@3/xz；与 core 同名 |
| `python@3.14` | 3.14.10 | core 同名接管（源码） | `mpdecimal`/`sqlite`/openssl@4/xz/zstd；交叉工具链依赖 |
| `python@3.15` | 3.15.2 | core 拷入（源码） | `mpdecimal`/`sqlite`/openssl@4/xz/zstd；meson 依赖；与 core 同名 |
| `qemu` | 11.1.3 | 上游源码 tar.xz | CI 代编译 68 目标；`glib`/`gnutls`/`jpeg-turbo`/`libpng`/`libusb`/`lzo`/`ncurses`/`pixman`/`capstone`/`dtc`/`libslirp`/`vde`/zstd |
| `sd.cpp` | 2026.11.24-62953820 | Bemly fork 固定 commit | CMake + patched in-tree ggml；Metal CLI/server、关闭 WebP/WebM/前端、预编译 default.metallib；gitHead 跟踪 main |
| `readline` | 8.3.6 | core 同名接管（源码） | 8.3 + 官方 001–006 补丁；`keg_only :shadowed_by_macos`；人工同步小版本 |
| `shaderc` | 2026.5 | core 同名接管（源码） | `glslc` / `libshaderc`；上游无版本化预编译，CI 代编译；依赖本仓 `cmake`，DEPS 三个 resource pin；与 core 同名 |
| `simdjson` | 5.3.0 | core 同名接管（源码） | 本 tap `cmake` |
| `snappy` | 1.3.1 | core 同名接管（源码） | cmake；pkgconf 构建 |
| `socat` | 1.8.1.3 | core 拷入（源码） | openssl@3；test 走回环 |
| `spirv-tools` | 1.4.363.0 | core 同名接管（源码） | cmake；`glslang` 等着色器工具链依赖；零运行时依赖（`spirv-headers` 为纯构建依赖 `all` 瓶） |
| `sqlite` | 3.54.1 | core 同名接管（源码） | autotools；`keg_only :provided_by_macos`；aria2/python 依赖；readline |
| `svt-av1` | 4.3.0 | core 同名接管（源码） | cmake |
| `vde` | 2.3.3 | core 拷入（源码） | 2016 旧代码需 `-std=gnu17` |
| `vulkan-loader` | 1.4.363.0 | core 同名接管（源码） | cmake；Vulkan ICD Loader；运行时仅依赖 core `vulkan-headers`（`all` 瓶） |
| `wabt` | 1.0.42 | core 拷入（源码） | cmake；openssl@4 |
| `wget` | 1.25.0 | core 拷入（源码） | `libidn2`/`libpsl`/openssl@4/gettext |
| `wimlib` | 1.14.5 | core 拷入（源码） | autotools；pkgconf 构建 |
| `xz` | 5.8.4 | core 同名接管（源码） | autotools；liblzma 与命令行工具；零第三方运行时依赖 |
| `zstd` | 1.5.7_1 | core 同名接管（源码） | 固定兼容版本；cmake；依赖本 tap `cmake`/`lz4`/`xz` |

### 6.3 同名接管与 Core 共存边界

本仓的 57 个源码运行时依赖统一使用 core 原名并写全名 `bemly/tahoe/<name>`，不再保留 `fork-*` 层。Homebrew 禁止跨 tap 同时安装同名公式：Core 仍有大量反向依赖，因此用户必须从 Core 整栈切换到本 tap，不能把单个同名库与 Core 版混装。

`bison`、`openssl@3`、`readline` 按 core 语义保留 `keg_only`；`openssl@3` 与 `openssl@4` 是不同 ABI 线，禁止互换或合并。所有同名依赖仍走 brew JSON 全量流，版本耦合补丁（如 readline）继续走 `manualSyncReason`。

### 6.4 cask（29 个，桌面 app / 输入法）

cask 无 bottle 机制：watcher 检测到新版后下载发布包、上传本仓 GitHub Release、改写 `Casks/<name>.rb`，**不触发 `bottle.yml`**。

| 软件 | 版本 | 架构 | 说明 |
| --- | --- | --- | --- |
| `afm` | 2026.09.15 | arm64 | 输入法；用户级 `~/Library/Input Methods`；arm64 破例；不检查更新 |
| `activatemac` | 1.2.1 | universal | Windows 风格激活水印；universal app、Developer ID 签名+公证（免清 quarantine）；github 流；镜像 |
| `aida67` | 0.1.0 | universal | 硬件诊断与性能测试；universal zip；github 流（tag 无 v 前缀）；镜像 |
| `amd` | 2026.09.18 | universal | 自有软件；app + `obcli`；本地构建镜像；不检查更新 |
| `antigravity` | 2.34.0-5887025308631040-cn1 | Intel | 官方 darwin-x64 + 汉化/补充词典/页内 DOM 挂件/禁自更新；`patched.yml` 构建并传 `.sha256` sidecar；customRelease 动态读官方下载页判新 |
| `blender` | 5.3.0-beta | Intel | 社区 Beta；Atom 动态取最新 beta，不锁版本；镜像；与 core 同名互斥 |
| `blender@lts` | 5.2.2 | Intel | 社区稳定版；github 流；镜像；与 core 同名互斥 |
| `brewui` | 0.6.0 | universal | universal；github 流；镜像 |
| `checkra1n` | 0.12.4 | Intel | core cask 已 disable；镜像；不检查更新 |
| `doubao-ime` | 1.1.1 | universal | 输入法；custom API；声明式 steps；镜像 |
| `freerouting` | 2.6.0 | Intel | 官方 macos-x64 dmg（ad hoc 签名、GPL 许可）；github 流 + 镜像；postflight 清 quarantine；与 CLI 版共用 tag |
| `dsh-gui` | 0.2.1-rc.4 | Intel | nightly feed 判新；镜像 |
| `github-copilot-app` | 1.4.3 | Intel | brewCask 判新；Intel dmg 实算；镜像 |
| `grok-bot` | 1.2.3 | Intel | Cursor 下载页锚定；镜像 |
| `heliport` | 2.0.0-alpha | universal | universal；不检查更新 |
| `konsole` | 5493/5493 | dual | KDE CI 构建号；ARM/Intel 独立判版、各自镜像 |
| `lceda-pro` | 4.1.105 | Intel | 官网下载页 Intel 行；zip 套 dmg；镜像 |
| `lceda` | 6.5.61 | Intel | 官网下载页 Intel 行；镜像 |
| `lody` | 0.113.1 | Intel | brewCask 判新；镜像 |
| `macos-tskmgr` | 1.1.1 | dual | 双架构；不检查更新 |
| `mirage-wallpaper` | 1.1.6 | Intel | customRelease + `.sha256`；镜像 |
| `palera1n` | 3.0.0-beta.2 | universal | universal dmg；不检查更新 |
| `qoder` | 0.5.17 | Intel | qoder.cn 更新日志；镜像；与 core 同名 |
| `qwen-ime` | 1.2.60.60 | universal | 上游下载 API；镜像 |
| `toshllm` | 2026.11.24-ffbf427d | Intel | Bemly fork 源码构建；gitHead 检测 main，落后时触发 `patched.yml`；校验三引擎 gitlink 后打 dmg |
| `winstart` | 0.13.6 | universal | 本地包人工发版；不检查更新 |
| `wireshark` | 4.4.20 | Intel | Sparkle appcast Intel 项；镜像；ChmodBPF |
| `workbuddy` | 5.11.3.43806934 | Intel | Electron 更新接口；镜像 |
| `zcode` | 3.19.1 | dual | brewCask + 双架构；镜像 |

## 7. Watcher 工作原理

`watch-updates.yml`（只有全量模式）在 `ubuntu-latest` 上运行。手动 `workflow_dispatch`
可传 `mirror_casks`（逗号分隔）：仍全仓扫描，但指定 cask 即使版本相同也会重新下载、
实算 sha 并上传本仓 Release，适用于同版本迁移 token 或补镜像；文件无变化时不空提交。

1. 遍历 `Formula/*.rb` 与 `Casks/*.rb`，按同名匹配 `updater/<name>.swift`（12 个 pinned 包故意无检查器：`afm`、`amd`、`checkra1n`、`cmd`、`ffserver`、`heliport`、`ldid`、`llvm`、`macos-tskmgr`、`neofetch`、`palera1n`、`winstart`）。
2. `swiftc -O updater/UpdaterCore.swift updater/<name>.swift` 编译并运行（每包 `timeout 600`）；默认 8 路并发执行（`WATCH_JOBS` 可覆盖），各包写独立日志与 `GITHUB_OUTPUT`；启动时先按队列打印检查序号，主循环再按原队列顺序等待并立即流式输出详细日志和状态，避免交叉输出。
3. 本地版本优先取顶层 `version` 行（跳过 `fails_with` 块内），否则从 `url` 解析。
4. 上游来源（优先级 `gitHead` > `customRelease` > `raw` > `github` > `brew`）：

| 流 | 版本判据 | url / sha 来源 | 典型 |
| --- | --- | --- | --- |
| `gitHead` | 公式固定 commit 与自有 fork 指定分支 HEAD 的祖先关系 | `archive/<HEAD>.tar.gz`，下载实算 sha；快照版本为 `提交日期-短hash` | Bemly 的源码 fork |
| `customRelease` | 检查器闭包调上游接口 / 页面 | 返回 `UpstreamRelease`（sha 置空则下载实算） | workbuddy、dsh-gui、qwen-ime、openjdk、swift、antigravity |
| `raw` | 源 tap 公式 raw 文本 `version` | GoReleaser 结构（`rawDualArch` 同步双块） | opencode、sst、torpedo |
| `github` | `HEAD releases/latest` 跳转 tag | 剥 `githubTagPrefix` 套 `downloadURL` 模板 | fzf、chisel、brewui、frida-server、交叉工具链 |
| `brew` 模板式 | `api/formula/<brewName>.json` | 自拼 `downloadURL` / `checksumsURL`（无清单则实算） | gh、node 家族、fastfetch、cmake |
| `brew` 全量式 | 同上 | JSON 的 `urls.stable.url` / `.checksum` | 同名依赖层、qemu 链、ripgrep、python 家族 |
| `brew` cask | `api/cask/<brewName>.json` | 自给 x64 `downloadURL` 模板，sha 实算 | zcode、lody、github-copilot-app |

5. 版本按数值段比较（含预发布后缀 < 正式版；`alwaysUpdate` 例外）；设置了 `manualSyncReason` 的包（`git` / `bash` / `readline`）检测到新版时不自动改写，输出 `status=manual-sync` 触发 issue 告警；设置了 `patchedReadinessCheck` 的补丁成品 cask（`antigravity`）在 Release 尚未产出时检测上游依赖 tag，已就绪则发 `status=needs-patched-build` 自动触发 `patched.yml`，未就绪则发 `status=waiting-upstream` 暂缓等待；`HEAD` 探测失败时先用 1 字节 Range GET 复验，两者均不可达才发 `status=upstream-missing` 并开 `automated-alert` issue。
6. 改写前先在内存通过自检再落盘：同步 `url`、`mirror`（含 `vX.Y/` 段）、顶层 `version`、`sha256`，摘除公式旧 `bottle do` 块并折叠相邻多余空行，并在版本升级时清掉旧的 `revision N`；`uploadRelease: true` 的 cask 同步上传本仓 Release 并清掉该 cask 的旧 Release。

### 7.1 workflow 复核、提交与状态契约

- 改写文件统一过 `ruby -c`；公式先将工作区软链进 Taps 目录并 `brew trust` 再跑 `brew fetch --force`，失败则还原该文件并记入 `failed`，不污染其它包。
- 非 `dry_run` 时 cask 更新直接提交 `main`；公式更新保存为补丁并上传 `formula-updates` artifact，用**一次** `gh workflow run` 触发 `bottle.yml`（只传公式列表和 `watcher_run_id`），若有 `needs-patched-build` 则触发 `patched.yml`。`main` 在对应公式出瓶前保持旧版，全程不创建分支。

| status | 含义 | workflow 处理 |
| --- | --- | --- |
| `updated` | 已改写 | 语法 / fetch 复核后：cask 提交 `main`，公式补丁上传 artifact 并触发制瓶 |
| `needs-patched-build` | 补丁成品依赖已就绪 | 自动触发 `patched.yml` 构建发布 |
| `waiting-upstream` | 补丁上游尚未适配 | 暂缓跳过（不开告警 issue） |
| `up-to-date` / `newer-than-brew` | 无需更新 / 本地更新 | 跳过 |
| `brew-missing` | 未接入来源 | 跳过 |
| `manual-sync` | 含版本耦合资源 / 补丁列表 | 跳过改写 + 开 `[需人工同步]` issue |
| `upstream-missing` | 新版资源不可达 | 还原 + 开 `[告警]` issue |
| `check-failed` / 无 status | 网络故障 / 崩溃 | 还原 + 公示，绝不当成无需更新 |

## 8. GHCR 瓶策略

- **分发地址**：`root_url "https://ghcr.io/v2/bemly/tahoe"`（Homebrew 剥离 `homebrew-` 前缀）。
- **构建环境**：必须 `macos-26-intel` 才生成 `x86_64_tahoe` 标签；瓶只含当前公式自身 Cellar 内容，不含依赖，因此全部运行时依赖必须已在本仓出瓶并写全名引用。
- **核心实现细节（`bottle.yml`）**：
  - 将 `$GITHUB_WORKSPACE` 软链到 `Taps/bemly/homebrew-tahoe` 并 `brew trust bemly/tahoe`，`brew bottle --merge --write` 才会改到工作区文件。
  - 批内依赖做拓扑排序（被依赖者先出瓶）；安装前清理 runner 预装的冲突 keg（`node@24`、`cmake`、Python 3.11、`rust` 等）及本批用到的同源依赖。
  - 先 `brew install --only-dependencies` 再 `--build-bottle` + `brew bottle`；版本号取 `brew list --versions`。
  - **推送前删整个包重建**：GitHub 禁止删除最后一个带标签版本，而 `pr-upload` 撞已存在标签会直接报错，因此先通过 `DELETE users/{owner}/packages/container/tahoe%2F<pkg>` 删除旧包再由 `pr-upload` 重建（重建会继承公开状态，后续仍有匿名可拉体检）。
  - **逐包提交**：watcher 只把公式候选补丁上传为 `formula-updates` artifact；`bottle.yml` 检出 `main` 后下载并应用补丁，每包 `pr-upload` 成功后立即通过独立 main worktree 把该包相对 `origin/main` 的「版本+瓶块」补丁提交并推送。后续包失败或 job 被取消时，已完成包不受影响，未完成包仍保持 `main` 旧版；全程不创建分支。

## 9. 新增或修改软件 SOP

1. **调研原料**：优先找上游 **macOS amd64** 预编译包，并核对架构、版本、SHA/签名和安装布局；已有预编译公式不得随意改回源码。无预编译或预编译不可用时，记录原因后从 core 原文拷贝源码公式（`lib` 前缀公式在 `Formula/lib/`）。
2. **编写公式 / Cask**：严格按 §4 写 `Formula/<name>.rb` 或 `Casks/<name>.rb`，显式声明双门槛；不要手填 `bottle do`；所需运行时依赖一律在本仓闭环并写全名 `bemly/tahoe/<name>`，不得与裸 Core 名混用；若为纯源码拷贝，同步拷贝所需补丁进 `Patches/`。
3. **登记检查器与文档**：新增 `updater/<name>.swift`（如不锁定版本），并同步更新 `README.md`、`README.zh.md` 与 `AGENTS.md §6` 表格。
4. **本地轻量验证**：按 §10 运行语法、检查器编译与必要的 fetch/install 测试（**不在开发机跑重型全量 `brew style` / `audit` 或重打包**）。
5. **提交并触发 CI**：普通代码/文档直接 `git add` + `commit` + `push origin main`；watcher 的公式更新由 `watch-updates.yml` 自动暂存并触发 `bottle.yml`，不要绕过暂存流程提前提交公式版本；`patched.yml` 仍按需手动触发。阻塞等 CI 跑完后再本地 `git pull --ff-only` 验证。

## 10. 本地与 CI 验证边界

工作区路径为 `/Users/bemly/Projects/tahoe-intel`，本地开发建议将 Taps 目录软链到该工作区：

```bash
rm -rf "$(brew --repository)/Library/Taps/bemly/homebrew-tahoe"
ln -s /Users/bemly/Projects/tahoe-intel "$(brew --repository)/Library/Taps/bemly/homebrew-tahoe"
brew trust bemly/tahoe
```

- **开发机（轻量验证）**：
  - 语法检查：`"$(brew --repository)/Library/Homebrew/vendor/portable-ruby/current/bin/ruby" -c Formula/<name>.rb`（或 `Casks/<name>.rb`；macOS 自带 `/usr/bin/ruby` 为 2.6，遇到 `def foo = ...` 无尽方法会误报语法错）或 `brew readall bemly/tahoe`
  - 检查器编译与运行：`swiftc -O updater/UpdaterCore.swift updater/<name>.swift -o /tmp/check-<name> && /tmp/check-<name>`
  - 需要确认包体时：`brew info` / `brew fetch` / `brew install` / `brew test`
- **CI（重型任务）**：
  - 全仓或大包 `brew style` / `brew audit --strict`、瓶包构建（`bottle.yml`）、`antigravity` 补丁包重打与 lint（`patched.yml`）一律在 GitHub Actions `macos-26-intel` runner 执行，避免拖死 Intel 开发机。

### 10.1 Action 监控硬性检查

- 启动 `bottle.yml` / `patched.yml` 后必须用 `gh run watch` 盯到结束；不能只看成功/失败状态，还要逐个检查 `===== 处理 <formula> =====` 的依赖安装与构建日志。
- 每个目标公式都要建立来源链：**目标本体 → 直接依赖 → 递归依赖**。允许的源码构建只有目标本体；依赖必须来自本仓 `tahoe` 瓶或 Core 的 `all` / `x86_64_tahoe` / `tahoe` 瓶。
- 依赖阶段出现 `Installing <dep> from source`、`Building from source`、`cmake --build`、`cargo install`、`make`、Core `llvm`/`rust` 编译，或同一依赖被多次构建，视为**依赖回退编译**；记录完整依赖名、版本、来源和缺失瓶标签，按 §11.4 排查。目标公式自身的 `cargo install` / `cmake` / `make` 不属于问题。
- 每个包出瓶前在监控记录中写明：依赖闭包是否全部有瓶、是否有裸 Core 工具、是否有全名/裸名冲突。任一项不通过，不能把该包标记为验证完成。

## 11. 核心规范与避坑清单

### 11.1 公式解包、权限与版本扫描

- **解压路径用通配**：brew 解压若只有唯一顶层目录（过滤 `__MACOSX` 后）会自动下降进入；`install` 内用 `Dir["**/bin/foo"]` 或 `Dir["*"]` 兼容下降与否。
- **可执行位**：非归档裸二进制（含直下可执行文件、`xz` / `gz` 裸二进制）与 `write_exec_script` 不会在安装时自动带执行位（0444/0644），Homebrew `Cleaner` 仅在 `def install` 结束后才补 `0555`；因此凡在 `def install` 内执行自检（`Utils.safe_popen_read`）或需要执行位的目标，必须先显式 `chmod 0555`。公式安装勿手动清 `com.apple.quarantine`（`0555` 会 Permission denied，brew 公式层已处理）。
- **`version` 行准则**：与 URL 扫描结果一致时不能写（audit 判冗余）；仅当尾缀数字（`-x64` / `-X64` / `osx-13.3`）、版本目录（`/glib/2.88/`、`/v3.8/`）或无版本扩展名（`.pem`）导致扫错/扫不出时才显式声明。
- **其他公式约束**：闭源软件不写 `license`；在 core `curl` 递归树内的源码公式须保留至少一条 `http://` `mirror` 行；2016 年前后的旧 C 代码（如 `vde`）在 Xcode 26 Clang 默认 `gnu23` 下会因 `int f()` 语义改变报错，需加 `ENV.append "CFLAGS", "-std=gnu17"`；`brew test` 涉网用例（如 `socat`、`curl3`）须优先走本地回环以免沙箱挂死。

### 11.2 依赖闭环与同名冲突

- **跨 tap 同名互斥**：同名公式或同 token cask 与 core 共用 `Cellar/<name>` / `Caskroom/<token>`，Homebrew 会在安装校验无条件报错，依赖同样适用。本仓运行时依赖已全部同名接管，因此切换到本 tap 时必须先卸载 Core 版及其依赖方，再安装本仓整栈；`keg_only` 只控制符号链接，不能消除 Cellar/token 冲突。公式命名也不可撞 core 的历史改名别名（如 `rustup-init` → `rustup`）。
- **严禁全名与裸名在递归树共存**：同一软件在依赖树中同时以 `bemly/tahoe/X` 与 `X`（core）出现时，macOS `flock` 同进程双开会自锁卡死（如 `python@3.14` 隐含裸 `cmake`）。冲突的构建工具（如 `llvm`/`z3` 用到的 `cmake`）须摘除 `depends_on`，改在 `install` 顶部用 `ENV.prepend_path "PATH", Formula["bemly/tahoe/cmake"].opt_bin` 并在 `bottle.yml` 预装。
- **pkg-config shim 必须指向本仓**：`pkgconf` 同名接管后，Homebrew superenv 的 `pkg-config` shim 仍可能指向不存在的 Core `pkg-config` 公式。`bottle.yml` 在构建依赖 `bemly/tahoe/pkgconf` 的公式前显式导出 `PKG_CONFIG=<prefix>/opt/pkgconf/bin/pkgconf`，并把 superenv shim 的固定目标 `<prefix>/opt/pkg-config/bin/pkg-config` 链接到本仓 `pkgconf`；单公式需要额外锁定 Nettle 等 `.pc` 路径时，再在 `install` 内 prepend `PKG_CONFIG_PATH`。
- **runner 兼容**：`macos-26-intel` runner 镜像自带的 brew 版本较旧，抄写 core 新公式时须避开新引入的 helper（如 `Formula#python3`），改用 `formula_opt_bin(...)` 等既有 API；且依赖的本地补丁必须一并拷入 `Patches/`。
- **装后审计与豁免**：`audit --strict` 只在包**已安装**时扫描异架构二进制；随包附带、运行时用不到的文件（如 `deepseek-harness` 内的 `darwin-arm64` 预编译件与 `swift` 工具链内的跨架构运行时库）才进 `audit_exceptions/mismatched_binary_allowlist.json`（glob 须 `/**/*` 结尾），跑不起来的可执行文件直接不装。

### 11.3 Watcher 检查器与改写

- **Swift 编译规则**：`updater/` 必须用 `swiftc -O` 编译执行；检查器构造实参必须严格与 `CheckConfig.init` 声明同序；HTTP header 解析统一用 `CharacterSet.newlines` 兼容 runner curl 的纯 `\r` 分隔；`github` 流只认含 `/tag/` 的 `Location` 跳转。
- **自有 fork 的 hash 流**：`gitHeadRepo` 要求公式 url 固定 40 位 commit；`git ls-remote` 读取分支 HEAD，GitHub compare 的 `ahead` 表示主线领先、`behind` 表示本地领先、`diverged` 转人工同步。只有主线领先才下载归档、实算 SHA、改为 `YYYY.MM.DD-<shortsha>` 版本并走 `updated` → artifact → `bottle.yml`；compare 限流或 commit 不存在必须 `check-failed`，绝不能猜关系。
- **版本解析与比较**：解析与改写 `version` 时跳过 `fails_with ... do ... end` 块；数字段按数值判等（兼容去零/补零，如 `yt-dlp`），预发布后缀小于正式版；raw 流先截 `on_linux` 并识别 `intel?` 块。
- **sha 与改写安全**：brew JSON 的 `urls.stable.checksum` 只属于源码包（仅全量式可用），模板式必须读 `checksums.txt`（注意 `*` 前缀不匹配时置 `nil`）或下载实算；`customRelease` 与全量式整条替换 `url` 行（因此原本使用 `#{version}` 插值的镜像 cask 在 watcher 跑过后会变字面量，需保持插值时按需改回），模板式同步替换 `url` 与 `mirror` 版本子串及 `vX.Y/` 目录段；改写时摘除 `bottle do` 并折叠相邻多余空行、版本变更时清掉旧 `revision N`，且在内存自检通过后才落盘；含版本耦合资源/补丁列表的公式（`git`、`bash`、`readline`）通过 `manualSyncReason` 走 `status=manual-sync` 告警，无 `status` 输出一律视为失败还原。

### 11.4 GHCR 制瓶

- 传给 `bottle.yml` 的名单绝不能混入 cask 名；批内依赖靠 `bottle.yml` 拓扑排序保证先出瓶。
- **Python 瓶与消费者分批**：`--build-bottle` 会跳过 `post_install_steps`，同批新建的 Python 瓶因此尚未 bootstrap pip，Mercurial 等消费者会报 `No module named pip`。先单独提交 Python 瓶，再开一批让消费者从已发布 Python 瓶安装并正常执行 bootstrap；不要用 `allow_unbottled_core` 掩盖。
- **重建 Core curl 的动态依赖前先隔离下载器**：runner 预装的 Core `curl` 链到 `libnghttp3`/`libidn2`/`libssh2` 等；制瓶循环卸载并重建这些库后，brewed curl 会 dyld 失败，导致后续源码与瓶下载全部中断。`bottle.yml` 已在循环前卸载 Core curl 并改用 `/usr/bin/curl`，不要再把该保护移除。
- 同版本改布局验证必须用 `--build-from-source`（否则本机按有效瓶块倒旧瓶）；删包重建后若本机报错 `Couldn't find manifest matching bottle checksum`，执行 `brew fetch --force --bottle-tag=tahoe <formula>` 刷缓存即可。
- **依赖回退编译排查顺序**：先用 `brew deps --tree --include-build --full-name --union bemly/tahoe/<formula>` 展开完整闭包，再按以下顺序处理，直到整棵树都只剩瓶：
  1. 本仓依赖：公式必须存在且有 `tahoe` 瓶；引用写全名 `bemly/tahoe/<name>`，检查是否与裸 Core 同名共存。
  2. Core 依赖：核对 `formulae.brew.sh` 是否有 `all` / `x86_64_tahoe` / `tahoe` 瓶；无瓶则进入下一步，不能默认让用户源码编译。
  3. 查上游官方或可信 macOS x86_64 预编译包；有则重打包入源并出瓶。
  4. 无预编译时，把依赖源码公式以 core 原名并入本仓，在 CI 上代编译出瓶；**允许固定旧版工具链**，例如本仓 pin 住的 LLVM 19、Rust 1.91.1，只要真实构建与运行验证通过。
  5. 对新入源依赖递归执行同一检查，继续向上处理它的子依赖，形成完整瓶闭包；最后改引用、重出受影响的直接/间接依赖方，并重新监控 Action 确认没有依赖源码构建。

- **Core 工具缺瓶核查**：`ideviceinstaller 1.2.0`、`ldid 2.1.5`、`libzip 1.12.1` 的上游发布资产均只有源码，Core 当前 GHCR manifest 也没有 Intel macOS 层。历史 tag 中虽有旧版 `darwin/amd64` 层，但版本与依赖落后于本仓迁移栈，不能安全复用；三者按当前 Core 公式入源并在 `macos-26-intel` 出 Tahoe 瓶，运行时依赖全部写本仓全名。

### 11.5 Cask 镜像与声明式 Steps

- **全 cask 镜像策略**：所有 cask 均镜像最新版至本仓 Release（tag `<name>-<ver>`，空格与 `%20` 替换成 `.`），`deleteOldCaskReleases` 只删「`<name>-` 后紧跟数字」的旧 tag（防误删 `lceda-` 下的 `lceda-pro-*`）；`konsole` 两架构版本独立，清理时保留 ARM/Intel 各自的当前 tag。
- **旧 Release 清理必须全量枚举（2026-12-14 起）**：`gh release list --limit N` 是「取最新 N 条」的窗口，仓库 Release 总数一旦超过窗口，窗口外的旧 tag 永远进不了循环 → **静默漏删且不告警**（`toshllm` 每日快照会持续把水位推高）。现在 `updater/UpdaterCore.swift` 的 `deleteOldCaskReleases` 与 `Widgets/release-cleanup.sh`（`antigravity`/`toshllm` 构建脚本共用）统一走 `gh api --paginate` 全量分页，契约：`--keep` 为空直接拒绝执行；枚举失败/超时只告警、一条不删；删后复枚举点名残留；`RELEASE_CLEANUP_DRY_RUN=1` 只打印、`RELEASE_CLEANUP_TIMEOUT` 覆盖单次 gh 超时。改动这类逻辑必须先用假 `gh` 做 fixture mock 验证「不多删、不漏删」，再对真实仓库只读 dry-run。`toshllm` 的 Release 只留 cask 当前引用的那一个，清理放在 `patched.yml` 提交成功之后（提交/lint 失败则跳过，避免删掉 main 仍在引用的 tag）。
- **容器与命名**：zip 内含多文件套 dmg 时用 `container nested: "<name>.dmg"`；`Cask/ArrayAlphabetization` 按 `line.strip.downcase` 排序（如 `com.*` 排在大写开头的目录名之前）。
- **声明式 steps 与输入法**：brew 7 禁止命令式 `preflight`/`postflight`，统一用 `preflight_steps` / `postflight_steps`（内部使用 `{{staged_path}}` / `{{appdir}}` token，写家目录配置需声明 `writable_paths` + `writable_base: :home`）。输入法直接解出真身装到 `~/Library/Input Methods`（免 sudo）、`set_permissions` 加 `u+w`、幂等写入 `AppleEnabledInputSources` 并重启 `cfprefsd` / `TextInputMenuAgent` / `SystemUIServer`。

### 11.6 `antigravity` 补丁成品构建

- **asar 格式与完整性**：`tools/asar-lib.mjs` 写入头部的 `@4/@8` 必须使用 4 字节对齐后的长度（`align4(jsonLen)+8` / `+4`），`@12` 为真实 JSON 长度；官方包未启用 integrity fuse，修改 `app.asar` 后无需改动 `Info.plist`，写包器仍重算条目哈希。可用 `ELECTRON_RUN_AS_NODE=1 Antigravity ...` 实读 `app.asar` 验证。
- **汉化与注入**：`build.sh` 通过 `git ls-remote --tags` 自动解析汉化引擎最新适配 tag（缺失直接失败，绝不拿旧字典硬上）；引擎目录显式置 `{"type":"commonjs"}` 防外部 `"type":"module"` 污染；`ag_audit.js check` 作为硬质量门；`inject-widget.mjs` 禁用 `dist/updater.js` 中 4 处更新锚点（`AutoUpdater` 日志归零），并在 `dist/preload.js` 注入页内 DOM 挂件（门控选择器 `[data-testid="agent-input-box"]`，图片走 base64 data URL）及 `extra-l10n.js` 补充词典（元素级 `FILTER_REJECT` 剪枝、词边界匹配）。
- **重签与交付**：`codesign --force --deep --sign -` 绝不保留 hardened runtime（否则无 Team ID 会 SIGABRT）；cask 的 `postflight_steps` 用 `xattr -d -r -s com.apple.quarantine` 连同 framework 符号链接一起清零（`must_succeed: false`）。因 `hdiutil create` 不逐字节可复现，cask sha256 必须取当次上传 Release 的 `.sha256` sidecar（由 `patched.yml` 回填并 lint 后提交）。宿主版本优先动态取自官方下载页；`official-sha256.txt` 只按版本 pin 安装包哈希，不锁版本。显式锁定版本时须同时提供 `version` 与 `build`；sha 优先级为 `--official-sha` → pin → GCS 元数据校验 + 下载实算 bootstrap（见 §11.10）。

### 11.7 Binwalk / NZBget / Sevenzip 构建与重打包经验

- **上游证据与最终形态**：`nzbget 26.3` 官方提供 `nzbget-<ver>-bin-macos-x64.zip`，直接重打包 CLI/WebUI；`sevenzip 26.06` 官方提供 Intel `7zz`，由 `binwalk`、`nzbget`、`jpeg-turbo` 闭环引用并恢复原名；`binwalk 3.1.0` 无官方 macOS 二进制，但 Cargo 依赖均为纯 Rust，**不链接 LLVM**，无需本仓 LLVM 19。
- **小型构建基础设施**：GoogleTest 没有官方 macOS 二进制，Abseil 默认 `ABSL_BUILD_TEST_HELPERS=OFF`，本仓关闭 test helpers 并移除该依赖；系统 Bison 2.3 不满足 Graphviz/QEMU 的 ≥3.0，故做最小 `bison` 源码瓶；Core `gnu-sed` 无 Intel Tahoe 瓶，Guile/交叉工具链改用最小源码瓶并显式 prepend `libexec/gnubin`；NASM 官方提供 universal macOS zip，thin x86_64 后直接作为预编译瓶。
- **基础库预编译核查**：`bison`、`gettext`、`openssl@3/@4`、`pkgconf`、`readline`、`xz`、`zstd` 上游均无官方 macOS x86_64 安装包；MacPorts 无 `darwin_26.x86_64` 包且采用 `/opt/local` 布局，不能直接重打包。因此保留兼容固定版本在 `macos-26-intel` 源码出瓶；`zstd 1.5.7_1` 的 `libzstd.1` 与现有消费者 ABI 兼容，OpenSSL 3 与 4 继续分别隔离 dylib、模块、cnf、`.pc` 和 CMake 配置。
- **构建工具链内嵌，不单独出瓶**：Binwalk 公式内用官方 `rustc`/`cargo`/`rust-std` 1.91.1 资源组装临时工具链。曾把 Rust 1.91.1 单独做成公式并制瓶，体积过大导致 hosted runner 失联；用户端不需要该构建工具，最终不回退为独立 Rust 公式。
- **`nounzip` 与解包路径**：`using: :nounzip` 会禁止解包、只复制压缩文件，Rust 的 `.tar.xz` 绝不能使用；所有组件定位用 `Dir["**/bin/rustc"]` 等通配，兼容 Homebrew 是否自动下降。
- **`Pathname#install` 是移动语义**：先 `share.install` 后再从源目录读取许可证/配置会失败；许可证先安装，配置从已安装的 `share` 路径读取。`rustc` 组件已创建 `lib/rustlib/x86_64-apple-darwin`（链接器工具），`rust-std` 必须把 target 目录**内容**合并进去，不能再次移动同名目录，否则会嵌套成 `x86_64-apple-darwin/x86_64-apple-darwin`。
- **Cargo 环境**：显式设置 `ENV["RUSTC"]` 指向内嵌 `rustc`，并 prepend 工具链 `bin`；只改 PATH 仍会被 Homebrew rustc shim 拦截。`std_cargo_args` 已包含 `--locked` 与 `--offline`，不得重复传 `--locked`。
- **NZBget 细节**：官方 zip 唯一顶层是 `NZBGet.app`，daemon 根目录用 `Dir["**/Resources/daemon/usr/local"]` 定位；官方配置已是 `DirectWrite=no`、`ArticleCache=700`，只改 `SevenZipCmd`/`UnrarCmd` 为 `7zz`。`-V` 查询运行中的服务器，本地版本自检必须用 `--version`。
- **验证闭环**：CI 用 `macos-26-intel` 真实编译 Binwalk；本地只用 `brew readall`、`brew fetch` 和临时工具链编译探针。出瓶后执行 `brew fetch --force --bottle-tag=tahoe` 实拉校验，并核对 GHCR 匿名 tags。

### 11.8 ToshLLM 源码 cask 与 Metal 引擎

- `toshllm` 保持 cask：`gitHead` 只比较 Bemly fork 的 pinned commit 与 `main` HEAD，主线领先时输出 `needs-source-build`，由 `patched.yml` 构建 dmg 并回填 Release URL/version/sha；分叉转人工同步。
- `Widgets/toshllm/build.sh` 校验版本短 SHA 与 commit 一致，并读取 ToshLLM git tree 的 `vendor/llama.cpp`、`vendor/stable-diffusion.cpp`、`vendor/audio.cpp` gitlink，与三个公式 pin 完全一致才允许打包；不一致直接失败，避免同一 ToshLLM commit 随引擎瓶演进产出不同 App。
- 三个引擎公式关闭 OpenSSL/OpenMP/WebP/WebM/pnpm 前端等可选外部依赖，使用 in-tree ggml、Metal 和系统 Accelerate；`bottle.yml` 先确保 Metal Toolchain 可用。llama 的内核目录必须带 `fingerprint`，sd/audio 的 `default.metallib` 在 CI 预编译。

### 11.9 AssetRipper 预编译包与安装布局

- **上游证据**：AssetRipper/AssetRipper 2.0.0（2026-08-24，stable）Release 提供六种平台资产；Intel macOS 为 `AssetRipper_mac_x64.tar.xz`，GitHub API `digest` 为 `sha256:1b3836f135d16845cb57595fadff5739cbb86d28caaf621005b4301dba9b5a56`，本地下载实算一致。第三方 wiki 的版本/资产清单只作线索，不作公式依据。
- **为何是 Formula 而非 Cask**：包内没有 `.app`，只有 `AssetRipper.GUI.Free`（约 149MB 的 Mach-O x86_64 单文件）、`libcapstone.dylib` 与 `compile_time.txt`；它是启动本地 Web 服务的可执行程序，按扁平预编译包处理（整体进 `libexec`，`bin` 暴露包装脚本）。
- **零依赖与 dylib**：`otool -L` 只引用系统库与 `/usr/lib/swift`，未直接链接 capstone；上游 dylib 的 install_name 是 `@@HOMEBREW_PREFIX@@/opt/capstone/lib/libcapstone.4.dylib` 占位符。不改写、不引入本仓 `capstone`，保留同目录并在包装脚本兜底 `DYLD_FALLBACK_LIBRARY_PATH`，避免把可用的官方包改成不可复现的重打包。
- **自检与更新**：`--version` 输出 `AssetRipper.GUI.Web 2.0.0+<sha>`（不会拉起浏览器），`--help` 才列参数；架构校验走 `/usr/bin/file`。上游 tag 是裸 `2.0.0`，检查器 github 流设 `githubTagPrefix: ""`；仓库无 checksums 清单，故下载发布包本地实算 sha。

### 11.10 antigravity 下载页解析降级（CI runner 无 Intel 链接）

- **根因**：2026-12-05 / 12-06 `patched.yml` 连续两天在 `macos-26-intel` runner 上以 `官方下载页没有 macOS Intel 链接` 失败（run `47522929959`、`47652523340`）；同一时段 `ubuntu-latest` 上的 watcher 却从同页解析到 `2.38.0-4725664708952064` 并触发构建，本地 `curl` 也稳定拿到 `darwin-x64` 直链。判定为下载页对 runner 侧网络/UA 返回内容差异，而非上游撤掉 Intel 包：GCS `.../2.38.0-4725664708952064/darwin-x64/Antigravity.dmg` 实测 HTTP 200、size `254414306`、generation `1796339823226192`，汉化引擎 `Silas-02/antigravity-desktop-cn` 的 `v2.38.0` tag 已就绪。
- **修复**：`build.sh` 把下载页降级为「自动判版的可选来源」，解析不到 `darwin-x64` 时只告警；只要调用方显式给出 `version` + `build`（watcher 已把两者传入 `patched.yml`），就直接拼 GCS 直链继续，不再因页面内容失败。sha 优先级改为 `--official-sha` → `official-sha256.txt` pin → GCS size/generation 校验 + 下载实算 bootstrap；既没判到页面版本又没显式参数时才硬失败（无法自动判版）。
- **第二个根因（同轮暴露）**：页面修复后构建推进到 `inject-widget.mjs:75`，报 `dist/main.js 里没有汉化注入标记`。汉化引擎 v2.38.0 把 `__AG_CTX_MONITOR_START__` 降为可选模块标记（默认关闭，显式 `--context-monitor` 才注入），而注入脚本把它当成「汉化已执行」的硬判据；此时 `ag_audit.js check` 已通过、`app.asar.bak` 已存在，属判据过时而非未汉化。修复：前置检查与写回复验都改以「当前 `dist/main.js` 与 `app.asar.bak` 原始包内容不同」为准，绝不为了过门去开启原本关闭的监控模块。
- **验证**：修复后重跑 `patched.yml`（version=2.38.0、build=4725664708952064、revision=1），确认产物上传、sidecar 回填、cask lint 与提交全部通过。

### 11.11 zoxide 与 shaderc 收录决策

- **zoxide（预编译直引）**：官方 v0.11.0 提供 `zoxide-0.11.0-x86_64-apple-darwin.tar.gz`（GitHub digest `e14c3f17…`），thin x86_64，只引用 libSystem/libiconv，零 brew 依赖；包内 man 页与 bash/zsh/fish 补全整体安装。core 有同名 0.10.0，共用 Cellar 不能并存。检查器走 github 流（tag 带 v）。
- **shaderc（源码代编译）**：`google/shaderc` 没有 GitHub Releases（`releases/latest` 404），上游 downloads 页只有 storage.googleapis.com 的 rolling 构建产物且官方自述 "not QA / unsupported"，无法做版本化 sha pin；因此按源码公式收录，版本与三个 third_party pin 与 homebrew/core v2026.5 一致，在 `macos-26-intel` 一次性代编译出瓶。构建依赖写全名 `bemly/tahoe/cmake` 并 prepend PATH，避免裸 cmake 解析到无 Intel 瓶的 core。
- **resource 判版陷阱**：`UpdaterCore.currentVersion` 取公式内第一处 `version "..."` 行；shaderc 的 git resource 若照抄 core 写 `version "<40位revision>"`，会被误当成公式版本并恒判 `newer-than-brew`。git resource 只写 `revision:`（版本由 revision 承担），公式版本回退到 URL 扫描的 2026.5，检查器（brew 流读 formulae.brew.sh）才报 `up-to-date`。

### 11.12 shaderc 制瓶 runner 失联与分瓶规避

- **现象**：2026-12-07 一次 `bottle.yml` 同时制 `shaderc,zoxide`（run `47820657260`），50 分钟后在「循环制瓶并推 GHCR」阶段 hosted runner 失联（`The hosted runner lost communication with the server`）；日志不可取、瓶块未写回、GHCR 无产物。公式列表按 shaderc 先 zoxide 后执行，两个包都未出瓶。
- **根因判断**：shaderc 是源码包，一次构建同时展开 glslang + SPIRV-Tools + SPIRV-Headers 三个 DEPS resource 与 shaderc 本体，峰值 CPU/内存显著高于本仓既有源码包（spirv-tools 单独制瓶成功）；与 §11.7 中 Rust 工具链体积过大导致 hosted runner 失联同类。runner 失联后日志丢失，未取到具体 OOM 证据。
- **规避**：① 分瓶——先单独制 zoxide，再单独制 shaderc，不让一个 runner 连续吃两个重任务；② shaderc 构建把 CMake 并行度降到 2（`ENV["CMAKE_BUILD_PARALLEL_LEVEL"] = "2"`）压低峰值资源。绝不因失联而放宽失败门槛或用 `continue-on-error` 掩盖。

### 11.13 maven 同名接管：core openjdk 的 arm64-only 门槛

- **现象**：Intel Mac（macOS 26.7.4，x86_64）上 `brew upgrade --dry-run maven` 报 `openjdk: The arm64 architecture is required for this software.` + `Error: maven: An unsatisfied requirement failed this build.`。这是依赖解析阶段的失败，不是编译失败。
- **根因**：core 的 `openjdk`（27.0.1.1）在 `on_macos do` 内声明 `depends_on arch: :arm64`，macOS 包只提供 aarch64；core `maven.rb` 依赖裸名 `openjdk`，按 core 命名空间解析后命中 arm64-only 公式。本仓 `bemly/tahoe/openjdk`（26.0.2.1，x86_64）虽已 shadow core 同名公式，但 core 公式的依赖不会改解析到 tap 版本——这正是 §6.3「跨 tap 同名互斥，依赖同样适用」的边界。
- **修复**：同名接管 `maven 3.10.3`，依赖写全名 `bemly/tahoe/openjdk`；URL 用 Apache 官方归档直链（与 core 的 `closer.lua` 动态镜像同一文件、sha256 一致）避免动态镜像限速；install/test 沿用 core 逻辑，`JAVA_HOME` 显式指向本仓 openjdk。用户切换时需先 `brew uninstall maven`。
- **注意**：core 已宣布 Intel 为 Tier 3，类似「core 上游公式自身 arm64 门槛」会逐步增多；同名接管时必须同时检查其全部依赖是否能解析到本仓全名版本，不能只看目标公式本身。

### 11.14 bottle.yml 准备阶段的 skopeo 依赖链问题

- **现象**：2026-12-13 的 bottle run `49148731960`、`49150528663` 都在「安装 skopeo 并更新 Homebrew」阶段失败（exit 1），尚未进入制瓶循环；后者排队约 2 小时后执行，光 skopeo 及其依赖就从源码编译约 1.5 小时。重试 run `49169279336` 后同样失败；随后改用 `brew install --force skopeo` 的 run `49177296700` 在编译 skopeo 依赖链时因 `libunistring 1.5` 从 `ftp.gnu.org` 下载连续超时，最终报 `Errno::EEXIST: File exists @ dir_s_mkdir - /usr/local/var/homebrew/locks` 退出。
- **根因**：`brew install skopeo` 会拉入 `go`、`python@3.15`、`gnupg`、`libunistring` 等整条 core 源码依赖链；`python@3.15` 与 runner 镜像预装的 `python@3.14`（3.14.7）在 `brew link` 时冲突，同时 core `skopeo` 1.25.2 已撤回 x86_64 瓶，导致每次制瓶都在准备阶段耗费大量时间并暴露上游下载/锁竞态。
- **证据与合规**：核查 `containers/skopeo` 上游 Release（`v1.25.2`）未提供任何二进制资产（`assets: []`），`go.mod` 为 `go 1.26.0` 且仓库自带 `vendor/`；core `skopeo` 1.25.2 也已撤回 x86_64 瓶。`skopeo` 仅作 CI 推 GHCR 工具使用，不进入 `Formula/` 或 GHCR。
- **处理**：废弃 `brew install --force skopeo` 方案。`bottle.yml` 改为浅克隆上游 `containers/skopeo` `v1.25.2`、由 `actions/setup-go@v5` 读取其 `go.mod` 准备 Go 工具链，以 `CGO_ENABLED=0 GOTOOLCHAIN=local go build -mod=vendor` 直编出纯 Go 的 x86_64 `skopeo` 二进制放进 `GITHUB_PATH`，并写入用户级 `~/.config/containers/policy.json`，彻底不经过 Homebrew（`brew pr-upload` 通过 `ensure_executable!("skopeo")` 发现 PATH 中的可执行文件即可）。不跳过任何质量门，不使用 `continue-on-error`。后续升级 skopeo 时修改 `bottle.yml` 中的 `SKOPEO_VERSION` 即可。

### 11.15 rustup 每日制瓶失败：core rust 的代理垫片撞名

- **现象**：2026-12-18 / 19 / 20 / 21 连续四轮 `bottle.yml` 都在 rustup 上失败（run `50274885266` / `50473815076` / `50610719428` / `50792173501`），rustup 是每轮唯一或最后的失败包，日志固定为：`Could not symlink bin/cargo` → `is a symlink belonging to rust` → `rustup 制瓶失败（exit 1）`。
- **根因**：`macos-26-intel` 镜像预装了 core `rust` 1.98.0，它已把 `cargo` / `rustc` / `rustdoc` / `rustfmt` / `clippy-driver` / `cargo-*` / `rust-gdb*` / `rust-lldb` 等 10 个代理链接进 `/usr/local/bin`；本仓 `rustup` 为对齐 core 行为刻意安装同一批垫片，于是 `keg.link` 抛 `Keg::ConflictError`。`formula_installer.rb` 对该异常走 `ofail`（置 `Homebrew.failed=true`），`brew install --build-bottle` 因此返回 1，`set -e` 在 `brew bottle` 之前终止 —— 瓶子根本没生成。
- **死循环成因**：瓶没出，`main` 的 `rustup` 就停在旧版（1.29.3，GHCR 只有这一个 tahoe 层），watcher 每天仍按上游 `release-stable.toml` 判出 1.29.4 并再次触发制瓶，于是每天重复同一次失败。
- **修复**：`bottle.yml` 的 `build_one` 在 node / Python 清理块后新增 rust 清理 —— `brew uninstall --force --ignore-dependencies rust`，再兜底删除 `/usr/local/bin` 中仍指向 `Cellar/rust/` 的残留链接（预装 keg 登记不全时 uninstall 不清链接）；与 `node@24` 同法，runner 一次性环境安全。本仓无公式 `depends_on "rust"`（binwalk 用内嵌 Rust 1.91.1 工具链），卸载不会误伤依赖。
- **验证**：链接清扫片段用 fixture 前缀单测过（只删 `Cellar/rust/*` 目标，保留 node 链接与实体文件，`set -euo pipefail` 下退出码 0）；workflow YAML 与抽取出的 16KB 制瓶脚本分别过 `ruby -ryaml` 与 macOS bash 3.2 的 `bash -n`。出瓶以真实 `bottle.yml` 跑通为准（见 §10.1）。

## 12. 后续演进

- [ ] 在真实多包更新下持续验证 `watch-updates.yml` → 单次 `bottle.yml` 端到端链路稳定性。
- [ ] 评估接入 `brew livecheck` 作为辅助版本验证手段。
- [ ] 新增或移除公式 / cask 时，同步保持 `AGENTS.md §6`、`README.md`、`README.zh.md` 与 `updater/` 完全一致。
