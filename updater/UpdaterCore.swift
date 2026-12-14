// updater/UpdaterCore.swift
//
// 批量版本检查的共享核心。各包的 <name>.swift（与 Formula/<name>.rb 一一同名）是
// 唯一含 @main 入口的文件，只声明自己的上游配置；全部逻辑集中在本文件。
//
// 运行方式（CI 与本地一致）：
//   swiftc updater/UpdaterCore.swift updater/<name>.swift -o /tmp/check-<name> && /tmp/check-<name>
// 两个实测结论（勿改回）：
//   1. 解释器模式 `swift Core.swift <name>.swift` 会静默跳过第二个文件的顶层代码
//      （exit 0 但什么都不做），不能用；
//   2. swiftc 只允许 main.swift 含裸的顶层代码，所以各包入口用 @main 结构体。
//
// 版本来源四种（CheckConfig 四选一，优先级 customRelease > raw > github > brew）：
//   - brew 流：formulae.brew.sh 的 versions.stable 判新。url/sha 两种给法：
//       a) 模板式：downloadURL/asset/checksumsURL 指向上游产物与汇总清单
//          （gh / fastfetch / node 家族，sha 走 checksums.txt）；
//       b) 全量式：只给 brewName，url 与 sha256 直取 JSON 的 urls.stable.url
//          / .checksum——这两个值就是 core 公式 url 行指向的真实上游直链与
//          其 sha256（Homebrew 维护），随上游换镜像自动跟随，免维护模板
//          （qemu 及其依赖树，2026-09-03 起）。
//   - raw 流：源 tap 仓库的公式 raw 文本（如 anomalyco/homebrew-tap 的
//     <name>.rb），核心按 GoReleaser 结构解析 version + Intel mac 的 url/sha256
//     （opencode / sst / torpedo，2026-09-04 起）。不消耗 GitHub API 限额
//     （走 raw.githubusercontent.com），sha 直接取自源文件，无需下载。
//     置 rawDualArch 即双架构 raw（opencode）：mac 的 intel/arm 双块各取各的
//     url/sha，走 runRawDualCheck（改写公式内双 `if Hardware::CPU` 块）。
//   - github 流：直接跟踪 GitHub release（不在 brew core、又无自有更新接口的
//     软件，如 BrewUI）。版本判据是 releases/latest 的跳转目标 tag（HEAD 取
//     Location，不跟随、不消耗 GitHub API 限额）；剥离 tag 前缀（默认 "v"，
//     见 githubTagPrefix）即版本号，downloadURL 模板收版本号（与 brew 流一致）。
//   - 自定义流 customRelease：brew 未收录软件的上游自有更新接口（WorkBuddy），
//     接口直接给版本号、下载直链、sha256。
//
// 产物维度（与版本来源正交）：默认单产物；置 archArtifacts 即双架构产物。
// zcode 是同一版本多份产物，走 runDualArchCheck；konsole 两架构版本独立，
// 由 customReleaseByArch + on_arm/on_intel 块走 runIndependentArchCheck。
//
// 输出契约与旧版 scripts/check-updates.sh 一致（GITHUB_OUTPUT 键名不变）；
// brew 流查不到软件（API 404）时输出 status=brew-missing 并停（TODO 见 runCheck）。

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif
import Foundation
import Dispatch

/// 自定义版本来源的一次发布信息
struct UpstreamRelease {
    let version: String
    let downloadURL: String
    /// 上游直接给出的 sha256。仅当实测确认它对应 downloadURL 产物本身时才提供，
    /// 否则置 nil（回退本地实算）。WorkBuddy 的该值是 dmg 的 sha（zip 的不是！）。
    let sha256: String?
}

/// 自有 fork 的快照版本：日期 + 主线 commit 短 hash，确保同一天多次提交也可区分。
struct GitHeadSnapshot {
    let sha: String
    let date: String
    var version: String { "\(date)-\(sha.prefix(8))" }
}

/// 补丁成品依赖就绪状态（如 antigravity 需等汉化引擎仓库发布对应版本 tag）
enum PatchedBuildReadiness {
    case ready
    case waiting(String)
    case checkFailed(String)
}

struct CheckConfig {
    /// 对应 Formula/<formula>.rb 或 Casks/<formula>.rb
    let formula: String
    /// 公式所在目录："Formula"（默认）或 "Casks"
    let formulaPath: String
    /// 是否为 cask（决定改写规则与是否上传 Release）
    let isCask: Bool
    /// brew 流：formulae.brew.sh 上的公式名
    let brewName: String?
    /// brew 流：版本 -> 资产文件名
    let asset: ((String) -> String)?
    /// brew 流：版本 -> 发布包直链（制瓶原料，公式 url 指向它）
    let downloadURL: ((String) -> String)?
    /// brew 流：版本 -> checksums 文件地址；上游不提供则置 nil（回退下载发布包本地计算）
    let checksumsURL: ((String) -> String)?
    /// 自定义流：上游自有更新接口（brew 未收录软件的版本来源）
    let customRelease: (() -> UpstreamRelease?)?
    /// raw 流：源 tap 仓库公式的 raw 地址（如
    /// https://raw.githubusercontent.com/anomalyco/homebrew-tap/master/opencode.rb），
    /// 核心按 GoReleaser 结构解析 version + Intel mac 的 url/sha256。
    let rawFormulaURL: String?
    /// brew 流：查 **cask** 版本（formulae.brew.sh/api/cask/）而非公式（api/formula/）。
    /// 用于 zcode 这类「在 core 里是 cask」的软件——版本字段是 .version 不是 .versions.stable。
    /// 注意：core 的 cask url 是 arm64 的，不能直接取，必须配合 downloadURL 模板给 x64 直链。
    let brewCask: Bool
    /// cask 专用：是否把发布包上传本仓 Release 并把 url 改写为 Release 地址。
    /// 直引上游 CDN 且链接稳定的 cask（如 zcode）置 false；链接带构建哈希、
    /// 每次部署都变的（workbuddy / doubao-ime）置 true 走镜像。
    let uploadRelease: Bool
    /// github 流：跟踪的仓库（"Owner/Repo"，如 "Homebrew/BrewUI"）。
    /// 版本判据是 releases/latest 的跳转目标 tag，不消耗 GitHub API 限额。
    let githubRepo: String?
    /// github 流：tag 前缀（默认 "v"：tag v0.2.1 → 版本 0.2.1）。
    /// 剥离后即版本号（downloadURL 模板收版本号）；tag 无此前缀则原样作版本。
    let githubTagPrefix: String?
    /// 双架构产物：URL token 列表（如 zcode ["arm64", "x64"]、
    /// konsole ["arm64", "x86_64"]），与 downloadURLForArch 配合。
    /// konsole 使用 customReleaseByArch 独立判版，此时不需要 downloadURLForArch。
    /// 置空 = 单产物（现有行为）。
    let archArtifacts: [String]?
    /// 双架构产物：(version, archToken) -> 下载直链。archArtifacts 非空时必填。
    /// token → cask sha 行 key 由 caskArchKey 显式映射
    ///（arm64/aarch64→arm，x64/x86_64/amd64→intel），未知 token 直接 fail。
    let downloadURLForArch: ((String, String) -> String)?

    /// raw 流：是否按双架构解析（mac 的 intel/arm 双块各取 url/sha，
    /// 改写公式内双 `if Hardware::CPU` 块）。默认单架构（只取 intel 段）。
    let rawDualArch: Bool
    /// 必触发模式：版本相同也跳过 up-to-date 直接走下载/sha/改写全链路。
    /// 给浮动直链（dsh-gui 的 dsh-latest-*.dmg）与只留最新快照（konsole）这类
    /// "内容会变但版本号不变" 的上游准备——默认 false，其他包行为逐字节不变。
    let alwaysUpdate: Bool
    /// 需人工同步原因：非 nil 时检测到新版不自动改写，输出 status=manual-sync
    /// 由 watch-updates.yml 发 `[需人工同步]` issue 告警（适用于含版本耦合
    /// resource 或 patch_checksum_pairs 的公式，如 git / bash / readline）。
    let manualSyncReason: String?
    /// 补丁成品依赖就绪检查：当产物（如本仓 patched Release）尚未发布时，检查上游补丁依赖
    /// 是否就绪，决定触发 `patched.yml`（status=needs-patched-build）还是暂缓等待（waiting-upstream）。
    let patchedReadinessCheck: ((String) -> PatchedBuildReadiness)?
    /// 分架构独立版本来源：每个 token 各自返回版本与下载直链。
    /// 用于 on_arm / on_intel 块内版本号不同的 cask（如 konsole）。
    let customReleaseByArch: ((String) -> UpstreamRelease?)?
    /// 自有 fork 主线快照流：公式 url 固定 commit，检查指定分支 HEAD 是否领先。
    /// 命中后走独立 compare/改写流程，不再按版本号判断。
    let gitHeadRepo: String?
    /// 分支名，默认 main。
    let gitHeadBranch: String?

    init(formula: String,
         formulaPath: String = "Formula",
         isCask: Bool = false,
         brewName: String? = nil,
         asset: ((String) -> String)? = nil,
         downloadURL: ((String) -> String)? = nil,
         checksumsURL: ((String) -> String)? = nil,
         customRelease: (() -> UpstreamRelease?)? = nil,
         rawFormulaURL: String? = nil,
         brewCask: Bool = false,
         uploadRelease: Bool = false,
         githubRepo: String? = nil,
         githubTagPrefix: String? = "v",
          archArtifacts: [String]? = nil,
          downloadURLForArch: ((String, String) -> String)? = nil,
          rawDualArch: Bool = false,
          alwaysUpdate: Bool = false,
          manualSyncReason: String? = nil,
          patchedReadinessCheck: ((String) -> PatchedBuildReadiness)? = nil,
          customReleaseByArch: ((String) -> UpstreamRelease?)? = nil,
         gitHeadRepo: String? = nil,
         gitHeadBranch: String? = nil) {
        self.formula = formula
        self.formulaPath = formulaPath
        self.isCask = isCask
        self.brewName = brewName
        self.asset = asset
        self.downloadURL = downloadURL
        self.checksumsURL = checksumsURL
        self.customRelease = customRelease
        self.rawFormulaURL = rawFormulaURL
        self.brewCask = brewCask
        self.uploadRelease = uploadRelease
        self.githubRepo = githubRepo
        self.githubTagPrefix = githubTagPrefix
        self.archArtifacts = archArtifacts
        self.downloadURLForArch = downloadURLForArch
        self.rawDualArch = rawDualArch
        self.alwaysUpdate = alwaysUpdate
        self.manualSyncReason = manualSyncReason
        self.patchedReadinessCheck = patchedReadinessCheck
        self.customReleaseByArch = customReleaseByArch
        self.gitHeadRepo = gitHeadRepo
        self.gitHeadBranch = gitHeadBranch
    }
}

// MARK: - 输出协议（沿用 check-updates.sh 的 GITHUB_OUTPUT 契约）

private let githubOutput = ProcessInfo.processInfo.environment["GITHUB_OUTPUT"]

func emit(_ line: String) {
    if let path = githubOutput, let handle = FileHandle(forWritingAtPath: path) {
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        handle.write((line + "\n").data(using: .utf8)!)
    } else {
        print(line)
    }
}

func fail(_ message: String) -> Never {
    print("::error::\(message)")
    exit(1)
}

// MARK: - 外部进程（curl / sha256，两条平台都自带，行为与旧脚本一致）

private func which(_ name: String) -> String? {
    let searchPath = ProcessInfo.processInfo.environment["PATH"]
        ?? "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    for dir in searchPath.split(separator: ":") {
        let candidate = "\(dir)/\(name)"
        if FileManager.default.isExecutableFile(atPath: candidate) { return candidate }
    }
    return nil
}

private func run(_ launchPath: String, _ arguments: [String]) -> (status: Int32, stdout: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: launchPath)
    process.arguments = arguments
    let stdout = Pipe()
    process.standardOutput = stdout
    process.standardError = Pipe()  // 丢弃 curl 的进度/错误细节
    do { try process.run() } catch { return (127, "") }
    let data = stdout.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
}

/// GET 文本；-f 使 HTTP >= 400 走非零退出
func curlText(_ url: String, timeout: Int = 30) -> (status: Int32, body: String) {
    guard let curl = which("curl") else { return (127, "") }
    let (status, out) = run(curl, ["-fsSL", "--retry", "2", "--retry-delay", "3",
                                   "--max-time", String(timeout), url])
    return (status, out)
}

/// GET JSON 对象；失败或非 JSON 返回 nil
func fetchJSON(_ url: String) -> [String: Any]? {
    let (status, body) = curlText(url)
    guard status == 0,
          let json = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any] else {
        return nil
    }
    return json
}

/// 不带 -f 的 GET，附 HTTP 状态码（最后一行）：用于区分 404 与网络故障
private func curlHTTP(_ url: String) -> (httpCode: Int?, body: String) {
    guard let curl = which("curl") else { return (nil, "") }
    let (status, out) = run(curl, ["-sS", "--retry", "2", "--retry-delay", "3",
                                   "--max-time", "30", "-w", "\n%{http_code}", url])
    var lines = out.components(separatedBy: "\n")
    let code = lines.popLast().flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
    guard status == 0 || (code ?? 0) >= 400 else { return (nil, "") }
    return (code, lines.joined(separator: "\n"))
}

/// HEAD 探测资源可达性；失败时用 1 字节 GET 复验，避免 CDN 临时拒绝 HEAD 造成误报。
private func curlHeadOK(_ url: String) -> Bool {
    guard let curl = which("curl") else { return false }
    let headArgs = ["-fsI", "--retry", "2", "--retry-all-errors", "--retry-delay", "3",
                    "--max-time", "30", url]
    if run(curl, headArgs).status == 0 { return true }
    let getArgs = ["-fsSL", "--retry", "2", "--retry-all-errors", "--retry-delay", "3",
                   "--max-time", "30", "--range", "0-0", "-o", "/dev/null", url]
    if run(curl, getArgs).status == 0 {
        print("HEAD 探测失败，1 字节 GET 复验通过：\(url)")
        return true
    }
    return false
}

/// 取 GitHub 仓库最新 release 的 tag：HEAD 请求 releases/latest，
/// 只读跳转目标的 Location（形如 .../releases/tag/v0.2.1），不跟随跳转、
/// 不调 GitHub API（不消耗 API 限额）。
/// 刻意保持匿名：不带 GH_TOKEN 认证（限流就等下次跑；反复跑只会更限）。
/// 失败重试 3 次；仍失败返回 nil（由调用方发 status=check-failed 明示，
/// 而不是静默跳过——见 runCheck）。
private func githubLatestTag(repo: String) -> String? {
    guard let curl = which("curl") else { return nil }
    let args = ["-fsSI", "--retry", "2", "--retry-delay", "3",
                "--max-time", "30",
                "https://github.com/\(repo)/releases/latest"]
    // 诊断用：最终失败时把最后一次 curl 退出码与输出规模打出来，
    // 否则 runner 上永远不知道是 DNS/限流/无 Location（2026-09-04 brewui 三连败）。
    var lastStatus: Int32 = -1
    var lastBytes = 0
    for attempt in 1...3 {
        let (status, out) = run(curl, args)
        lastStatus = status
        lastBytes = out.utf8.count
        if status == 0 {
            // 注意：runner 上 curl 吐出的响应头可能以纯 \r 分隔（无 \n，
            // 2026-09-04 brewui 实测：4888B 输出竟是"1 行"），只按 \n 切
            // 会永远找不到 Location——必须按全套换行符切分。
            for line in out.components(separatedBy: CharacterSet.newlines) {
                guard line.lowercased().hasPrefix("location:") else { continue }
                let loc = line.dropFirst("location:".count)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                // 只认 .../releases/tag/<tag> 形态：某些仓库（如 rust-lang/rustup）
                // 的 releases/latest 跳到 /releases 列表页，末段是 "releases"——
                // 这种 Location 没有 tag，继续重试而不是拿垃圾版本去误报
                // （2026-09-05 实测；rustup-init 已改走 release-stable.toml）。
                if let tagRange = loc.range(of: "/tag/") {
                    let tag = loc[tagRange.upperBound...].split(separator: "/").first
                        .map(String.init) ?? ""
                    if !tag.isEmpty { return tag }
                }
            }
        }
        if attempt < 3 { _ = sleep(5) }
    }
    print("::warning::githubLatestTag(\(repo)) 3 次均失败（curl exit=\(lastStatus)，末次输出 \(lastBytes)B）")
    return nil
}

/// 列出 GitHub 仓库的所有 tag 名（走 `git ls-remote --tags`，不消耗 GitHub API 限额）
func gitRemoteTags(repo: String) -> [String]? {
    guard let git = which("git") else { return nil }
    let (status, out) = run(git, ["ls-remote", "--tags", "https://github.com/\(repo)"])
    guard status == 0 else { return nil }
    var seen = Set<String>()
    var tags: [String] = []
    for line in out.components(separatedBy: CharacterSet.newlines) {
        let fields = line.split(whereSeparator: { $0.isWhitespace })
        guard fields.count >= 2 else { continue }
        var ref = String(fields[1])
        guard ref.hasPrefix("refs/tags/") else { continue }
        ref.removeFirst("refs/tags/".count)
        if ref.hasSuffix("^{}") { ref.removeLast(3) }
        if !ref.isEmpty && seen.insert(ref).inserted {
            tags.append(ref)
        }
    }
    return tags
}

/// 读取指定分支 HEAD，不走 GitHub API，也不依赖 releases/tag。
func gitRemoteBranchHead(repo: String, branch: String) -> String? {
    guard let git = which("git"), !branch.isEmpty,
          !branch.contains(where: { $0.isWhitespace }) else { return nil }
    let ref = "refs/heads/\(branch)"
    let (status, out) = run(git, ["ls-remote", "--exit-code",
                                  "https://github.com/\(repo).git", ref])
    guard status == 0 else { return nil }
    for line in out.components(separatedBy: CharacterSet.newlines) {
        let fields = line.split(whereSeparator: { $0.isWhitespace })
        guard fields.count >= 2, String(fields[1]) == ref,
              fields[0].count == 40,
              fields[0].allSatisfy({ $0.isHexDigit }) else { continue }
        return String(fields[0]).lowercased()
    }
    return nil
}

private func gitSnapshotVersion(repo: String, sha: String) -> GitHeadSnapshot? {
    guard let commit = fetchJSON("https://api.github.com/repos/\(repo)/commits/\(sha)"),
          let details = commit["commit"] as? [String: Any] else { return nil }
    let author = details["author"] as? [String: Any]
    let committer = details["committer"] as? [String: Any]
    let iso = (committer?["date"] as? String) ?? (author?["date"] as? String) ?? ""
    let parts = String(iso.prefix(10)).split(separator: "-")
    guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty }) else { return nil }
    return GitHeadSnapshot(sha: sha, date: parts.joined(separator: "."))
}

private func pinnedGitCommit(in content: String, repo: String) -> String? {
    let repoPattern = NSRegularExpression.escapedPattern(for: repo)
    let pattern = #"https://github\.com/"# + repoPattern
        + #"/archive/(?:refs/tags/)?([0-9a-f]{40})(?:\.tar\.gz)?"#
    guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
          let match = regex.firstMatch(in: content, range: fullRange(content)),
          let range = Range(match.range(at: 1), in: content) else { return nil }
    return String(content[range]).lowercased()
}

/// 下载到临时文件（发布包可能几百 MB，走文件不走管道）
func curlDownload(_ url: String, postData: [String: String]? = nil) -> String? {
    guard let curl = which("curl") else { return nil }
    let dest = FileManager.default.temporaryDirectory
        .appendingPathComponent("updater-\(UUID().uuidString)").path
    var args = ["-fsSL", "--retry", "2", "--retry-delay", "3", "--max-time", "300"]
    if let postData {
        for key in postData.keys.sorted() {
            args += ["--data-urlencode", "\(key)=\(postData[key]!)"]
        }
    }
    args += ["-o", dest, url]
    let (status, _) = run(curl, args)
    guard status == 0 else { return nil }
    return dest
}

func sha256(ofFile path: String) -> String? {
    let tool: (path: String, args: [String])?
    if let sha256sum = which("sha256sum") {          // Linux（coreutils）
        tool = (sha256sum, [path])
    } else if let shasum = which("shasum") {         // macOS 回退
        tool = (shasum, ["-a", "256", path])
    } else { return nil }
    let (status, out) = run(tool!.path, tool!.args)
    guard status == 0 else { return nil }
    return out.split(separator: "\n").first?.split(separator: " ").first.map(String.init)
}

// MARK: - 版本解析与比较

private func firstMatch(_ pattern: String, in string: String) -> NSTextCheckingResult? {
    let regex = try! NSRegularExpression(pattern: pattern)
    return regex.firstMatch(in: string, range: NSRange(string.startIndex..<string.endIndex, in: string))
}

/// 公式当前版本：优先公式级 version 行（本 tap 公式不写，保留兼容），
/// 回退 url 行内第一处 [^0-9]点分段数字（与 brew 从 URL 扫描版本对应）。
/// 支持任意段数：2.99.0（gh）、2.68.1（fastfetch）、5.4.7.37521366（workbuddy）。
/// 注意：必须跳过 fails_with 块内的 version 行——那是编译器版本号
/// （如 nghttp2 的 `fails_with :gcc do version "13"`），误取会导致恒判
/// newer-than-brew 而静默跳过更新（2026-09-05 实测）。
func currentVersion(in content: String) -> String? {
    let failsStart = try! NSRegularExpression(pattern: #"^[ \t]*fails_with\b.*\bdo[ \t]*$"#)
    let blockEnd = try! NSRegularExpression(pattern: #"^[ \t]*end[ \t]*$"#)
    let versionLine = try! NSRegularExpression(pattern: #"^[ \t]*version "([^"]+)""#)
    var failsDepth = 0
    for line in content.components(separatedBy: "\n") {
        let r = fullRange(line)
        if failsStart.firstMatch(in: line, range: r) != nil {
            failsDepth += 1
            continue
        }
        if failsDepth > 0 {
            if blockEnd.firstMatch(in: line, range: r) != nil { failsDepth -= 1 }
            continue
        }
        if let m = versionLine.firstMatch(in: line, range: r),
           let vr = Range(m.range(at: 1), in: line) {
            return String(line[vr])
        }
    }
    for line in content.components(separatedBy: "\n") {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        guard trimmed.hasPrefix(#"url ""#) else { continue }
        let s = String(trimmed)
        let urlStr: String = {
            if let um = firstMatch(#"^url[ \t]+"([^"]+)""#, in: s),
               let ur = Range(um.range(at: 1), in: s) {
                return String(s[ur])
            }
            return s
        }()
        let tail = "/" + (urlStr.split(separator: "/").last.map(String.init) ?? "")
        // url 行回退解析：点分段数字，另带可选的 semver 预发布后缀（-rc.1 / -alpha.2 …）。
        // 后缀只认关键词开头——平台后缀（-darwin / -x86_64 / -macos-amd64）不是版本，
        // 不能吞进来（hyperfine 的 1.20.0-x86_64 仍解析为 1.20.0）；
        // 而 npm 包的 dsh-0.1.1-rc.2.tgz 必须拿全 0.1.1-rc.2，否则改写时旧版本只是
        // 新文件名的前缀，替换完变 dsh-0.1.2-rc.1-rc.2.tgz（残 URL，见 fish 同类）。
        // 两处收紧：后续点分组必须含数字（.2 行、.tgz 扩展名不行，否则连扩展名一起吞），
        // 关键词后允许直接跟数字（-rc1 形态）。
        // 优先从文件名段（最后一个 '/' 之后）匹配，避免 /glib/2.90/glib-2.90.1.tar.xz、
        // /gnutls/v3.8/gnutls-3.8.13.tar.xz、/files/0.12/libssh-0.12.2.tar.xz 先命中目录段；
        // 文件名无版本（如 docker-compose-darwin-x86_64）再回退整条 URL。
        let semverPattern = #"[^0-9]([0-9]+(?:\.[0-9]+)+(?:-(?:preview|alpha|beta|canary|rc|pre|dev|next)[0-9]*(?:\.(?:[0-9A-Za-z-]*[0-9])[0-9A-Za-z-]*)*)?)"#
        let datePattern = #"[^0-9](20[0-9]{6})(?![0-9])"#
        for scope in [tail, urlStr] {
            if let m = firstMatch(semverPattern, in: scope),
               let r = Range(m.range(at: 1), in: scope) {
                return String(scope[r])
            }
            // 日期版回退（llvm-mingw 首例：tag/文件名均为 20261020，无点分段）：
            // brew 能从 URL 扫出纯数字日期版（audit 不允许多写 version 行），核心也要认，
            // 否则 currentVersion 为 nil 直接 fail。只认 20 开头 8 位日期，避免误吞 x64 的 64。
            if let m = firstMatch(datePattern, in: scope),
               let r = Range(m.range(at: 1), in: scope) {
                return String(scope[r])
            }
        }
    }
    return nil
}

/// 等价 sort -V 的数字分段比较：负数 a<b，0 相等，正数 a>b。
/// 段数不等时不用 0 补齐——sort -V 里 1.2 < 1.2.0（前缀相等时较短的更小）。
func compareVersions(_ a: String, _ b: String) -> Int {
    let sa = a.split(separator: ".").map(String.init)
    let sb = b.split(separator: ".").map(String.init)
    for i in 0..<max(sa.count, sb.count) {
        guard i < sa.count, i < sb.count else {
            return sa.count < sb.count ? -1 : 1
        }
        let av = sa[i]
        let bv = sb[i]
        if av == bv { continue }
        // 纯数字段按数值比：前导零只影响字面（如 yt-dlp 的 brew 判据 "2026.8.19"
        // vs GitHub tag "2026.08.19"，数值相等即同一版本；见 AGENTS.md §11.3）。
        // 不这么判则每次都误报更新，重写出 404 URL（brew 侧无零可补）。
        if let ai = Int(av), let bi = Int(bv) {
            if ai != bi { return ai < bi ? -1 : 1 }
            continue
        }
        // 预发布 < 正式版：一段是另一段 + "-后缀" 时，带后缀的小。
        // 如本地 0.1.2-rc.1 vs 上游 0.1.2 final，必须判"有更新"而非"本地更新"——
        // 纯字符串比较会得出 "2-rc" > "2" 的反结论，rc 一旦装上就永远升不到 final。
        if av.hasPrefix(bv + "-") { return -1 }
        if bv.hasPrefix(av + "-") { return 1 }
        return av < bv ? -1 : 1
    }
    return 0
}

// MARK: - raw 流解析（GoReleaser 结构，如 anomalyco/homebrew-tap）

/// 从源 tap 仓库的公式 raw 文本解析发布信息：`version "..."` +
/// `on_macos` 段内 `Hardware::CPU.intel?` 块后的第一组 url/sha256。
/// 三个约束（缺一返回 nil）：
///   1. 先截断 `on_linux` 段——linux 资产名也带 x64（如 opencode-linux-x64），
///      不截断会误取；
///   2. 只认 `Hardware::CPU.intel?` 标记后的 url（torpedo 的 arm 块在前，
///      intel 块在后，直接取第一个 url 会拿到 arm64 包）；
///   3. sha256 必须是 64 位 hex（源文件里只有一处，防御性校验）。
func parseGoReleaserRaw(_ text: String) -> UpstreamRelease? {
    guard let vm = firstMatch(#"(?m)^[ \t]*version\s+"([^"]+)""#, in: text),
          let vr = Range(vm.range(at: 1), in: text) else {
        return nil
    }
    let version = String(text[vr])
    // 只看 on_linux 之前的部分（即 on_macos 段）
    let macScope = text.components(separatedBy: "on_linux").first ?? text
    let pattern = #"Hardware::CPU\.intel\?.*?url\s+"([^"]+)".*?sha256\s+"([0-9a-fA-F]{64})""#
    guard let regex = try? NSRegularExpression(pattern: pattern,
                                               options: [.dotMatchesLineSeparators]),
          let m = regex.firstMatch(in: macScope, range: fullRange(macScope)),
          let ur = Range(m.range(at: 1), in: macScope),
          let sr = Range(m.range(at: 2), in: macScope) else {
        return nil
    }
    return UpstreamRelease(version: version,
                           downloadURL: String(macScope[ur]),
                           sha256: String(macScope[sr]).lowercased())
}

/// 双架构 raw 解析：version + mac 的 intel/arm 双块各取 url/sha256。
/// 约束与单架构流一致（先截 on_linux；intel 块与 arm 块各取标记后第一组；
/// sha 校验 64 位 hex），任一取不到返回 nil。
func parseGoReleaserRawDual(_ text: String) -> (
    version: String, intelURL: String, intelSHA: String,
    armURL: String, armSHA: String)? {
    guard let vm = firstMatch(#"(?m)^[ \t]*version\s+"([^"]+)""#, in: text),
          let vr = Range(vm.range(at: 1), in: text) else {
        return nil
    }
    let version = String(text[vr])
    let macScope = text.components(separatedBy: "on_linux").first ?? text
    func block(_ cpu: String) -> (String, String)? {
        let pattern = #"Hardware::CPU\."# + cpu + #"\?.*?url\s+"([^"]+)".*?sha256\s+"([0-9a-fA-F]{64})""#
        guard let regex = try? NSRegularExpression(pattern: pattern,
                                                   options: [.dotMatchesLineSeparators]),
              let m = regex.firstMatch(in: macScope, range: fullRange(macScope)),
              let ur = Range(m.range(at: 1), in: macScope),
              let sr = Range(m.range(at: 2), in: macScope) else {
            return nil
        }
        return (String(macScope[ur]), String(macScope[sr]).lowercased())
    }
    guard let intel = block("intel"), let arm = block("arm") else { return nil }
    return (version, intel.0, intel.1, arm.0, arm.1)
}

// MARK: - 公式改写

private func fullRange(_ s: String) -> NSRange {
    NSRange(s.startIndex..<s.endIndex, in: s)
}

private func isURLDefinitionLine(_ line: String) -> Bool {
    line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix(#"url ""#)
}

private func isMirrorDefinitionLine(_ line: String) -> Bool {
    line.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix(#"mirror ""#)
}

/// 改写公式：version 行（如有）同步为新版本、sha256 行替换、
/// 摘除失效的 bottle do...end 块。url 行两种处理：
///   - replaceURLLine=true（cask 镜像流与 brew 全量式：前者每次部署文件名都变，
///     如 workbuddy；后者 url 是 JSON 给的不透明直链，版本子串替换必写残）→
///     第一条 url 行整条替换为 newURL；
///   - replaceURLLine=false（模板式公式与直引 cask）→ 只在第一条 url 行内把
///     旧版本号替换为新版本（数字边界防误伤），保留 #{version}/#{arch} 插值；
///     行内本就没有旧版本号（纯插值 url）则不动该行——插值已覆盖新版本。
/// 双架构（archShas 非空）：额外按 key 改写 `sha256 arm:/intel:` 行，
/// 此时单 sha 参数忽略、url 行不动。找不到对应 key 的行直接 fail。
/// version 行只有部分公式需要显式声明（brew 从 URL 扫不出正确版本时，如 node 的
/// darwin-x64.tar.gz 会扫出 "64"），有则必须同步，否则 url 与 version 脱节。
/// 镜像 URL 里常见的 `v<major>.<minor>/` 目录段（cmake.org 的 `/files/v4.4/`）。
/// 版本子串替换只能换文件名，换不到目录段；major/minor 变化时单独同步这一层。
private func versionDirectory(_ version: String) -> String? {
    let parts = version.split(separator: ".")
    guard parts.count >= 2 else { return nil }
    return "v\(parts[0]).\(parts[1])"
}

func rewriteFormula(_ content: String, newURL: String, newVersion: String,
                    oldVersion: String, sha: String,
                    archShas: [(key: String, sha: String)]? = nil,
                    replaceURLLine: Bool = true) -> (content: String, bottleStale: Bool) {
    let shaLine = try! NSRegularExpression(pattern: #"^([ \t]*)sha256 "[0-9a-f]{64}""#)
    // 双架构 sha 行：首行 `sha256 arm: "..."` + 可能的换行延续 `intel: "..."`
    //（core 通行写法，sha256 只出现一次；注意延续行没有 sha256 前缀，
    // 且 key 与引号之间可能有多个对齐空格）。
    let archShaFirst = try! NSRegularExpression(pattern: #"^([ \t]*)sha256 ([A-Za-z0-9_]+):\s+"[0-9a-f]{64}""#)
    let archShaCont = try! NSRegularExpression(pattern: #"^([ \t]+)([A-Za-z0-9_]+):\s+"[0-9a-f]{64}""#)
    let versionLine = try! NSRegularExpression(pattern: #"^([ \t]*)version "[^"]+""#)
    let bottleStart = try! NSRegularExpression(pattern: #"^[ \t]*bottle do[ \t]*$"#)
    let blockEnd = try! NSRegularExpression(pattern: #"^[ \t]*end[ \t]*$"#)
    let revisionLine = try! NSRegularExpression(pattern: #"^  revision [0-9]+[ \t]*$"#)
    // fails_with 块守卫（与 currentVersion 同套正则）：块内的 version 行是编译器
    // 版本（如 gcc "13"），绝不能当公式版本改写，见下。
    let failsStart = try! NSRegularExpression(pattern: #"^[ \t]*fails_with\b.*\bdo[ \t]*$"#)
    // 旧版本号子串替换（数字边界，与 check-updates.sh 时代一致）。
    // 前瞻只挡"数字"与".数字"（更长点分段版本，如 2.88.3 里的 2.88），不挡裸点——
    // 旧写法 (?![0-9.]) 会把 "fish-4.9.0.app.zip" 里版本号后的 ".app" 误判成
    // 版本延续，导致只换路径段、不换文件名，提交残 URL（2026-09-09 fish 4.9.3 实测）。
    // 同理 go（go1.27.1.darwin-amd64）、npm 包（dsh-0.1.1-rc.2.tgz）都靠这一挡。
    let oldVerPattern = try! NSRegularExpression(
        pattern: "(?<![0-9.])" + NSRegularExpression.escapedPattern(for: oldVersion) + #"(?![0-9]|\.[0-9])"#)

    var result: [String] = []
    var bottleStale = false
    var skipping = false
    var justClosedBottle = false
    var revisionRemoved = false
    var urlReplaced = false
    var shaReplaced = false
    var versionReplaced = false
    var archMatched = Set<String>()
    var inArchSha = false
    var failsDepth = 0

    for line in content.components(separatedBy: "\n") {
        if skipping {
            // bottle 块内容与 do/end 行都丢掉；遇到块内第一个 end 即结束
            if blockEnd.firstMatch(in: line, range: fullRange(line)) != nil {
                skipping = false
                justClosedBottle = true
            }
            continue
        }
        if justClosedBottle {
            justClosedBottle = false
            if line.trimmingCharacters(in: .whitespaces).isEmpty,
               result.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
                continue
            }
        }
        if bottleStart.firstMatch(in: line, range: fullRange(line)) != nil {
            skipping = true
            bottleStale = true
            continue
        }
        // fails_with 块深度跟踪：块内 version 行是编译器版本，版本同步必须跳过
        //（无顶层 version 行的公式如 protobuf，第一命中即块内行——此前只守了
        // 解析侧，改写侧漏网把 gcc "12" 污染成 36.x，2026-10-09 实测）。
        // bare 形态（make 的 `fails_with :clang` 无 do）不进深度，配套 end 照常忽略。
        if failsStart.firstMatch(in: line, range: fullRange(line)) != nil {
            failsDepth += 1
        } else if failsDepth > 0,
                  blockEnd.firstMatch(in: line, range: fullRange(line)) != nil {
            failsDepth -= 1
        }

        // 上游版本升级时清除旧版本的 revision N（core 每次大/小版本升级会归零 revision）
        if oldVersion != newVersion, !revisionRemoved, failsDepth == 0,
           revisionLine.firstMatch(in: line, range: fullRange(line)) != nil {
            revisionRemoved = true
            continue
        }

        var replaced = line
        // 双架构 sha 行（与单 sha 行互斥）：首行匹配，或缩进延续行且上一行
        // 也是 sha 行（防 `arch arm: "arm64"` 这类 DSL 行误伤——它的值不是 64 位 hex）。
        // 行内已知 key 逐个替换，`:\s+` 原样保留（不对齐空格不动，免得触发布局检查）。
        if let archShas = archShas {
            let isFirst = archShaFirst.firstMatch(in: replaced, range: fullRange(replaced)) != nil
            let isCont = inArchSha
                && archShaCont.firstMatch(in: replaced, range: fullRange(replaced)) != nil
            if isFirst || isCont {
                inArchSha = true
                for e in archShas {
                    let pat = try! NSRegularExpression(
                        pattern: "(?<![A-Za-z0-9_])("
                            + NSRegularExpression.escapedPattern(for: e.key)
                            + #")(:\s+)("[0-9a-f]{64}")"#)
                    let r = fullRange(replaced)
                    if pat.firstMatch(in: replaced, range: r) != nil {
                        replaced = pat.stringByReplacingMatches(
                            in: replaced, range: r, withTemplate: "$1$2\"\(e.sha)\"")
                        archMatched.insert(e.key)
                    }
                }
            } else {
                inArchSha = false
            }
        } else if !shaReplaced, let m = shaLine.firstMatch(in: replaced, range: fullRange(replaced)) {
            // 主 sha256 行（瓶块行是 sha256 cellar: ... 形态，天然不匹配）；
            // 只处理第一条（resource / patch 块若有自己的 sha256 不受影响）。
            let indent = (replaced as NSString).substring(with: m.range(at: 1))
            replaced = "\(indent)sha256 \"\(sha)\""
            shaReplaced = true
        }
        // 只处理第一条 url 定义行（resource 块若有自己的 url 不受影响）
        if !urlReplaced, isURLDefinitionLine(replaced) {
            if replaceURLLine {
                let indent = String(replaced.prefix(while: { $0 == " " || $0 == "\t" }))
                replaced = "\(indent)url \"\(newURL)\""
            } else {
                let range = fullRange(replaced)
                if oldVerPattern.firstMatch(in: replaced, range: range) != nil {
                    replaced = oldVerPattern.stringByReplacingMatches(
                        in: replaced, range: range, withTemplate: newVersion)
                }
                // 行内无旧版本号（纯 #{version}/#{arch} 插值）：不动，插值已覆盖新版本
            }
            urlReplaced = true
        }
        // 镜像行（audit --strict 强制要求至少一个，见 AGENTS.md §11.1）：永远做版本子串
        // 替换，保持可下载。只处理点分段格式（下划线变体如 curl 的
        // curl-8_22_0 不在此列——这类公式只保留点分段镜像，见各公式头注）；
        // cask 无 mirror 行，此分支天然空转。
        if isMirrorDefinitionLine(replaced) {
            let range = fullRange(replaced)
            if oldVerPattern.firstMatch(in: replaced, range: range) != nil {
                replaced = oldVerPattern.stringByReplacingMatches(
                    in: replaced, range: range, withTemplate: newVersion)
            }
            // 目录段版本（如 cmake.org/files/v4.4/）：子串替换够不到，major/minor
            // 变化时同步。只处理完整路径段，避免误伤文件名里的 v4.4。
            if let oldDir = versionDirectory(oldVersion),
               let newDir = versionDirectory(newVersion),
               oldDir != newDir {
                let dirPattern = try! NSRegularExpression(
                    pattern: "(?<=/)" + NSRegularExpression.escapedPattern(for: oldDir) + "(?=/)")
                replaced = dirPattern.stringByReplacingMatches(
                    in: replaced, range: fullRange(replaced), withTemplate: newDir)
            }
        }
        // 顶层 version 行同步（公式级唯一 version；fails_with 块内与 resource
        // 块内的 version 行一律跳过——前者是编译器版本（如 gcc "13"），后者是
        // 独立资源版本，都与包版本无关；只换第一次的保护保留作兜底）
        if failsDepth == 0, !versionReplaced,
           let m = versionLine.firstMatch(in: replaced, range: fullRange(replaced)) {
            let indent = (replaced as NSString).substring(with: m.range(at: 1))
            replaced = "\(indent)version \"\(newVersion)\""
            versionReplaced = true
        }
        result.append(replaced)
    }
    if let archShas = archShas {
        let missing = archShas.map { $0.key }.filter { !archMatched.contains($0) }
        if !missing.isEmpty {
            fail("改写失败：未找到 sha256 行 \(missing.joined(separator: ", "))")
        }
    }
    return (result.joined(separator: "\n"), bottleStale)
}

// MARK: - 单包检查主流程

/// cask arch token → sha256 行的 key（`sha256 arm:/intel:`）。
/// 未知 token 直接 fail（绝不静默错配）。
private func caskArchKey(for token: String) -> String {
    switch token {
    case "arm64", "aarch64": return "arm"
    case "x64", "x86_64", "amd64": return "intel"
    default: fail("未知架构 token：\(token)（caskArchKey 需显式登记）")
    }
}

private func caskArchBlockName(for token: String) -> String {
    caskArchKey(for: token) == "arm" ? "on_arm" : "on_intel"
}

private func caskArchBlockMatch(in content: String, token: String) -> NSTextCheckingResult? {
    let name = NSRegularExpression.escapedPattern(for: caskArchBlockName(for: token))
    let pattern = "(?ms)^[ \\t]*" + name + #" do[ \t]*\n(.*?)^[ \t]*end[ \t]*$"#
    return try? NSRegularExpression(pattern: pattern).firstMatch(
        in: content, range: fullRange(content))
}

private func caskArchVersion(in content: String, token: String) -> String? {
    guard let match = caskArchBlockMatch(in: content, token: token),
          let bodyRange = Range(match.range(at: 1), in: content) else { return nil }
    let body = String(content[bodyRange])
    guard let versionMatch = firstMatch(#"(?m)^[ \t]*version\s+"([^"]+)""#, in: body),
          let range = Range(versionMatch.range(at: 1), in: body) else { return nil }
    return String(body[range])
}

private func rewriteCaskArchBlock(_ content: String, token: String, version: String,
                                  sha: String, url: String) -> String? {
    guard let match = caskArchBlockMatch(in: content, token: token),
          let bodyRange = Range(match.range(at: 1), in: content) else { return nil }
    var body = String(content[bodyRange])
    let replacements: [(pattern: String, value: String)] = [
        (#"(?m)^([ \t]*)version\s+"[^"]+""#, "version \"\(version)\""),
        (#"(?m)^([ \t]*)sha256\s+"[0-9a-f]{64}""#, "sha256 \"\(sha)\""),
        (#"(?m)^([ \t]*)url\s+"[^"]+""#, "url \"\(url)\""),
    ]
    for replacement in replacements {
        guard let stanza = try? NSRegularExpression(pattern: replacement.pattern),
              stanza.numberOfMatches(in: body, range: fullRange(body)) == 1 else { return nil }
        body = stanza.stringByReplacingMatches(
            in: body, range: fullRange(body), withTemplate: "$1\(replacement.value)")
    }
    return content.replacingCharacters(in: bodyRange, with: body)
}

private func rewriteFormulaArmBlock(_ content: String, sha: String) -> String? {
    guard let match = caskArchBlockMatch(in: content, token: "arm64"),
          let bodyRange = Range(match.range(at: 1), in: content) else { return nil }
    var body = String(content[bodyRange])
    guard let stanza = try? NSRegularExpression(pattern: #"(?m)^([ \t]*)sha256\s+"[0-9a-f]{64}""#),
          stanza.numberOfMatches(in: body, range: fullRange(body)) == 1 else { return nil }
    body = stanza.stringByReplacingMatches(
        in: body, range: fullRange(body), withTemplate: "$1sha256 \"\(sha)\"")
    return content.replacingCharacters(in: bodyRange, with: body)
}

private func caskReleaseAssetName(from url: String) -> String {
    let rawName = URL(string: url)?.lastPathComponent ?? ""
    var name = (rawName.removingPercentEncoding ?? rawName)
        .replacingOccurrences(of: " ", with: ".")
        .replacingOccurrences(of: "(", with: ".")
        .replacingOccurrences(of: ")", with: ".")
    // GitHub 会把资产名中的连续点折叠为一个（qwen-ime 的 `).dmg` → `..dmg` → `.dmg`）。
    while name.contains("..") { name = name.replacingOccurrences(of: "..", with: ".") }
    return name
}

private func uploadIndependentCaskAsset(repo: String, tag: String, sourcePath: String,
                                        upstreamURL: String, createRelease: Bool) -> Bool {
    guard let gh = which("gh") else {
        print("::error::分架构镜像（\(tag)）需要 gh CLI 上传 Release")
        return false
    }
    let assetName = caskReleaseAssetName(from: upstreamURL)
    let namedPath = FileManager.default.temporaryDirectory
        .appendingPathComponent("updater-\(UUID().uuidString)")
        .appendingPathComponent(assetName).path
    do {
        try FileManager.default.createDirectory(
            atPath: (namedPath as NSString).deletingLastPathComponent,
            withIntermediateDirectories: true)
        try FileManager.default.moveItem(atPath: sourcePath, toPath: namedPath)
    } catch {
        print("::error::重命名待上传文件失败：\(error)")
        return false
    }
    defer {
        try? FileManager.default.removeItem(
            atPath: (namedPath as NSString).deletingLastPathComponent)
    }

    if createRelease {
        let (createStatus, createOut) = run(gh, ["release", "create", tag, namedPath,
                                                  "--repo", repo, "--generate-notes",
                                                  "--title", "\(tag)"])
        if createStatus == 0 { return true }
        let (uploadStatus, uploadOut) = run(gh, ["release", "upload", tag, namedPath,
                                                  "--repo", repo, "--clobber"])
        if uploadStatus == 0 { return true }
        print("::error::上传 Release 失败：\(createOut)\n\(uploadOut)")
        return false
    }

    let (uploadStatus, uploadOut) = run(gh, ["release", "upload", tag, namedPath,
                                              "--repo", repo, "--clobber"])
    if uploadStatus != 0 { print("::error::上传 Release 失败：\(uploadOut)") }
    return uploadStatus == 0
}

private func runIndependentArchCheck(config: CheckConfig, content: String,
                                     formulaFile: String, tokens: [String],
                                     releases: [String: UpstreamRelease]) {
    guard config.uploadRelease else {
        fail("分架构独立版本（\(config.formula)）目前只支持 Release 镜像")
    }
    let repo = ProcessInfo.processInfo.environment["GITHUB_REPOSITORY"] ?? "Bemly/homebrew-tahoe"
    var currentVersions: [String: String] = [:]
    var finalVersions: [String: String] = [:]
    var updates: [(token: String, current: String, release: UpstreamRelease, sha: String, tmp: String)] = []

    for token in tokens {
        guard let current = caskArchVersion(in: content, token: token) else {
            fail("无法从 \(formulaFile) 解析 \(caskArchBlockName(for: token)) 的版本号")
        }
        guard let release = releases[token] else {
            fail("缺少 \(token) 的上游版本信息")
        }
        currentVersions[token] = current
        let order = compareVersions(current, release.version)
        if order > 0 {
            finalVersions[token] = current
            print("\(token) 本地版本(\(current)) 比上游(\(release.version))更新，保持不动。")
            continue
        }
        if order == 0 {
            finalVersions[token] = current
            if !config.alwaysUpdate {
                print("\(token) 已是最新：\(current)")
                continue
            }
        } else {
            finalVersions[token] = release.version
        }

        if !curlHeadOK(release.downloadURL) {
            print("::warning::\(token) 新版本资源不可下载：\(release.downloadURL)")
            emit("status=upstream-missing")
            emit("current_version=\(current)")
            emit("new_version=\(release.version)")
            emit("failed_arch=\(token)")
            return
        }
        print("下载 \(token) 发布包后本地计算 sha256")
        guard let tmp = curlDownload(release.downloadURL),
              let hash = sha256(ofFile: tmp),
              hash.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
            fail("无法获取 \(release.downloadURL) 的 sha256")
        }
        updates.append((token: token, current: current, release: release, sha: hash, tmp: tmp))
    }

    if updates.isEmpty {
        print("所有架构均已是最新，无需更新。")
        emit("status=up-to-date")
        emit("current_version=\(tokens.map { "\($0)=\(currentVersions[$0]!)" }.joined(separator: ","))")
        return
    }

    var createdTags = Set<String>()
    for update in updates {
        let tag = "\(config.formula)-\(update.release.version)"
        guard uploadIndependentCaskAsset(
            repo: repo, tag: tag, sourcePath: update.tmp,
            upstreamURL: update.release.downloadURL,
            createRelease: !createdTags.contains(tag)) else {
            fail("上传 \(update.token) 发布包失败")
        }
        createdTags.insert(tag)
    }

    var newContent = content
    for update in updates {
        let assetName = caskReleaseAssetName(from: update.release.downloadURL)
        let mirrorURL = "https://github.com/\(repo)/releases/download/\(config.formula)-\(update.release.version)/\(assetName)"
        guard let rewritten = rewriteCaskArchBlock(
            newContent, token: update.token, version: update.release.version,
            sha: update.sha, url: mirrorURL) else {
            fail("改写 \(update.token) 的 version/sha256/url 失败")
        }
        newContent = rewritten
    }

    do {
        try newContent.write(toFile: formulaFile, atomically: true, encoding: .utf8)
    } catch {
        fail("写回 \(formulaFile) 失败：\(error)")
    }

    let keepTags = Set(finalVersions.values.map { "\(config.formula)-\($0)" })
    deleteOldCaskReleases(repo: repo, formula: config.formula, keepTags: keepTags)
    print("公式已更新：\(tokens.map { "\($0) \(currentVersions[$0]!)->\(finalVersions[$0]!)" }.joined(separator: ", "))")
    emit("status=updated")
    emit("current_version=\(tokens.map { "\($0)=\(currentVersions[$0]!)" }.joined(separator: ","))")
    emit("new_version=\(tokens.map { "\($0)=\(finalVersions[$0]!)" }.joined(separator: ","))")
    for update in updates { emit("sha256_\(caskArchKey(for: update.token))=\(update.sha)") }
}

/// 同版本双架构检查主流程（zcode）：逐个产物 HEAD 探测 → 下载实算 →
/// 改写 version 行 + 各 arch sha 行 + url 行版本子串替换。
/// url 行不动结构（#{version}/#{arch} 插值或字面版本号只换版本部分）；
/// 镜像模式（uploadRelease=true，zcode）下先把双包上传本仓 Release
///（tag `<formula>-<stable>`，资产名沿用上游 basename，旧快照清理），
/// 再改写——Release tag 与资产名都含字面版本号，子串替换即跟随。
func runDualArchCheck(config: CheckConfig, content: String, formulaFile: String,
                      current: String, stable: String) {
    guard let tokens = config.archArtifacts, !tokens.isEmpty,
          let tmpl = config.downloadURLForArch else {
        fail("双架构产物（\(config.formula)）必须提供 archArtifacts + downloadURLForArch")
    }
    let mirroring = config.uploadRelease

    // 4. 逐个 HEAD 探测（任一缺失即 upstream-missing，不误改公式）
    var urls: [(token: String, url: String)] = []
    for t in tokens {
        let u = tmpl(stable, t)
        urls.append((token: t, url: u))
        if !curlHeadOK(u) {
            print("::warning::新版本资源不可下载：\(u)")
            emit("status=upstream-missing")
            emit("current_version=\(current)")
            emit("new_version=\(stable)")
            return
        }
    }

    // 5. 逐个下载实算（双产物无 checksums 模板，始终实算；仅新版本时发生。
    //    暂存文件统一留到最后删——镜像模式上传要用，直引模式算完即无用。）
    var dls: [(key: String, url: String, sha: String, tmp: String)] = []
    for (t, u) in urls {
        let key = caskArchKey(for: t)
        print("下载 \(t) 发布包后本地计算 sha256")
        guard let tmp = curlDownload(u), let h = sha256(ofFile: tmp) else {
            fail("无法获取 \(u) 的 sha256")
        }
        guard h.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
            fail("得到的 sha256 不合法：\(h)")
        }
        print("sha256（\(t) 实算）：\(h)")
        dls.append((key: key, url: u, sha: h, tmp: tmp))
    }
    let keyed = dls.map { (key: $0.key, sha: $0.sha) }

    // 5b. 双架构 + 镜像（konsole）：双包上传本仓 Release（tag `<formula>-<stable>`，
    //     资产名沿用上游 basename；旧快照按 workbuddy 模式清理）。
    //     url 行随后走版本子串替换——Release tag 与资产名都含字面版本号。
    if mirroring {
        let tagName = "\(config.formula)-\(stable)"
        let repo = ProcessInfo.processInfo.environment["GITHUB_REPOSITORY"] ?? "Bemly/homebrew-tahoe"
        guard let gh = which("gh") else {
            fail("双架构 + 镜像（\(config.formula)）需要 gh CLI 上传 Release")
        }
        var created = false
        for d in dls {
            // gh 以本地文件名做资产名：改成上游 basename（单包镜像流同例，见 AGENTS.md §11.5）。
            // 空格同步换成点（GitHub 存资产时会这么干，见本文件单包分支注释；
            // %20 先解码，wireshark 的 appcast 直链是编码形态）。
            let assetName = caskReleaseAssetName(from: d.url)
            let namedPath = FileManager.default.temporaryDirectory
                .appendingPathComponent("updater-\(UUID().uuidString)")
                .appendingPathComponent(assetName).path
            do {
                try FileManager.default.createDirectory(
                    atPath: (namedPath as NSString).deletingLastPathComponent,
                    withIntermediateDirectories: true)
                try FileManager.default.moveItem(atPath: d.tmp, toPath: namedPath)
            } catch {
                fail("重命名待上传文件失败：\(error)")
            }
            if !created {
                let (cStatus, cOut) = run(gh, ["release", "create", tagName, namedPath,
                                               "--repo", repo, "--generate-notes",
                                               "--title", "\(config.formula) \(stable)"])
                if cStatus != 0 {
                    // 同名 tag 已存在（重复运行）→ 改为覆盖上传资产
                    let (uStatus, uOut) = run(gh, ["release", "upload", tagName, namedPath,
                                                   "--repo", repo, "--clobber"])
                    if uStatus != 0 { fail("上传 Release 失败：\(cOut)\n\(uOut)") }
                }
                created = true
            } else {
                let (uStatus, uOut) = run(gh, ["release", "upload", tagName, namedPath,
                                               "--repo", repo, "--clobber"])
                if uStatus != 0 { fail("上传 Release 失败：\(uOut)") }
            }
            print("已上传 Release 资产：\(assetName)")
            try? FileManager.default.removeItem(
                atPath: (namedPath as NSString).deletingLastPathComponent)
        }
        // 旧快照清理：只保留本次 tag（月度快照会堆积，不清不行；单包流同例）
        deleteOldCaskReleases(repo: repo, formula: config.formula, keepTag: tagName)
    } else {
        for d in dls { try? FileManager.default.removeItem(atPath: d.tmp) }
    }

    // 6. 改写 version + 双架构 sha；cask 的 #{arch} URL 或公式的 on_arm 块都保持插值结构。
    //    先验后写：自检在内存里通过才落盘（单包流同例）。
    let newContent: String
    let bottleStale: Bool
    if caskArchBlockMatch(in: content, token: "arm64") != nil {
        guard let intel = keyed.first(where: { $0.key == "intel" }),
              let arm = keyed.first(where: { $0.key == "arm" }) else {
            fail("双架构公式缺少 intel/arm sha")
        }
        let (base, stale) = rewriteFormula(content, newURL: "",
                                           newVersion: stable, oldVersion: current,
                                           sha: intel.sha, replaceURLLine: false)
        guard let rewritten = rewriteFormulaArmBlock(base, sha: arm.sha) else {
            fail("改写 on_arm sha256 失败")
        }
        newContent = rewritten
        bottleStale = stale
        guard newContent.contains("sha256 \"\(intel.sha)\""),
              newContent.contains("sha256 \"\(arm.sha)\"") else {
            fail("双架构公式 sha256 未成功更新")
        }
    } else {
        let (rewritten, stale) = rewriteFormula(content, newURL: "",
                                                newVersion: stable, oldVersion: current,
                                                sha: "", archShas: keyed,
                                                replaceURLLine: false)
        newContent = rewritten
        bottleStale = stale
        guard newContent.contains("#{arch}") else { fail("url 的 arch 插值丢失") }
        for (k, h) in keyed {
            let pat = try! NSRegularExpression(
                pattern: "(?:sha256\\s+)?" + NSRegularExpression.escapedPattern(for: k)
                    + ":\\s+\"" + h + "\"")
            guard pat.firstMatch(in: newContent, range: fullRange(newContent)) != nil else {
                fail("sha256 \(k) 未成功更新")
            }
        }
    }

    do {
        try newContent.write(toFile: formulaFile, atomically: true, encoding: .utf8)
    } catch {
        fail("写回 \(formulaFile) 失败：\(error)")
    }
    if bottleStale {
        print("已摘除失效的 bottle 块（其 sha256 属于旧版本），需重跑 bottle workflow 重建 GHCR 瓶")
    }

    print("公式已更新：\(current) -> \(stable)")
    emit("status=updated")
    emit("current_version=\(current)")
    emit("new_version=\(stable)")
    for (k, h) in keyed { emit("sha256_\(k)=\(h)") }
    emit("bottle_stale=\(bottleStale)")
}

/// 改写双架构 raw 公式：顶层 url/sha（Intel 段）与 `on_macos` 内
/// `if Hardware::CPU.arm?` 块的 url/sha 整条替换为源文件值，并摘除失效的 bottle 块。
/// 块作用域用缩进判定（标记行缩进为界，`end` 缩进 ≤ 标记才出块——块内
/// `def install...end` 缩进更深，不会误出块）。
/// url/sha 按"槽位内第一次出现"替换（intel 槽含顶层，arm 槽只在 arm 块内）；
/// 找不到对应行直接 fail。
func rewriteFormulaRawDual(_ content: String,
                           intelURL: String, intelSHA: String,
                           armURL: String, armSHA: String) -> (content: String, bottleStale: Bool) {
    let bottleStart = try! NSRegularExpression(pattern: #"^[ \t]*bottle do[ \t]*$"#)
    let blockEnd = try! NSRegularExpression(pattern: #"^[ \t]*end[ \t]*$"#)
    let marker = try! NSRegularExpression(pattern: #"^([ \t]*)if Hardware::CPU\.(intel|arm)\?"#)
    let urlLine = try! NSRegularExpression(pattern: #"^([ \t]*)url "[^"]+""#)
    let shaLine = try! NSRegularExpression(pattern: #"^([ \t]*)sha256 "[0-9a-f]{64}""#)

    var result: [String] = []
    var bottleStale = false
    var skipping = false
    var justClosedBottle = false
    // nil = 块外，"intel"/"arm" = 块内；附标记行缩进用于出块判定。
    // 槽位规则：arm 块内归 arm，其余（顶层 url/sha、intel 块内）归 intel——
    // 顶层必须是 Intel 段（brew readall 在 Linux 下验公式，顶层无 url 直接
    // 报 requires at least a URL；on_macos 包不住 Linux）。
    var mode: String? = nil
    var modeIndent = 0
    var doneURL = Set<String>()
    var doneSHA = Set<String>()

    func indentOf(_ line: String) -> Int {
        line.prefix(while: { $0 == " " || $0 == "\t" }).count
    }

    for line in content.components(separatedBy: "\n") {
        if skipping {
            if blockEnd.firstMatch(in: line, range: fullRange(line)) != nil {
                skipping = false
                justClosedBottle = true
            }
            continue
        }
        if justClosedBottle {
            justClosedBottle = false
            if line.trimmingCharacters(in: .whitespaces).isEmpty,
               result.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
                continue
            }
        }
        if bottleStart.firstMatch(in: line, range: fullRange(line)) != nil {
            skipping = true
            bottleStale = true
            continue
        }

        var replaced = line
        if let m = marker.firstMatch(in: replaced, range: fullRange(replaced)) {
            mode = (replaced as NSString).substring(with: m.range(at: 2))
            modeIndent = indentOf(replaced)
        } else if mode != nil, blockEnd.firstMatch(in: replaced, range: fullRange(replaced)) != nil,
                  indentOf(replaced) <= modeIndent {
            mode = nil
        } else {
            let slot = (mode == "arm") ? "arm" : "intel"
            if !doneURL.contains(slot),
               let m = urlLine.firstMatch(in: replaced, range: fullRange(replaced)) {
                let indent = (replaced as NSString).substring(with: m.range(at: 1))
                replaced = "\(indent)url \"\(slot == "intel" ? intelURL : armURL)\""
                doneURL.insert(slot)
            } else if !doneSHA.contains(slot),
                      let m = shaLine.firstMatch(in: replaced, range: fullRange(replaced)) {
                let indent = (replaced as NSString).substring(with: m.range(at: 1))
                replaced = "\(indent)sha256 \"\(slot == "intel" ? intelSHA : armSHA)\""
                doneSHA.insert(slot)
            }
        }
        result.append(replaced)
    }
    let missingURL = ["intel", "arm"].filter { !doneURL.contains($0) }
    let missingSHA = ["intel", "arm"].filter { !doneSHA.contains($0) }
    if !missingURL.isEmpty || !missingSHA.isEmpty {
        fail("改写失败：未找到 \(missingURL.map { $0 + " url" }.joined(separator: ", "))"
            + "\(missingSHA.map { $0 + " sha256" }.joined(separator: ", ")) 行")
    }
    return (result.joined(separator: "\n"), bottleStale)
}

/// 双架构 raw 检查主流程（opencode）：版本已定，双 url 逐个 HEAD 探测 →
/// 改写公式内双块 → 自检。sha 直接取自源文件（已校验归属，无需下载）。
func runRawDualCheck(config: CheckConfig, content: String, formulaFile: String,
                     current: String,
                     dual: (version: String, intelURL: String, intelSHA: String,
                            armURL: String, armSHA: String)) {
    let stable = dual.version
    if current == stable {
        print("已是最新，无需更新。")
        emit("status=up-to-date")
        emit("current_version=\(current)")
        return
    }
    if compareVersions(current, stable) > 0 {
        print("本地版本(\(current)) 比 上游版本(\(stable)) 更新，保持不动。")
        emit("status=newer-than-brew")
        emit("current_version=\(current)")
        return
    }
    print("发现新版本 : \(current) -> \(stable)")

    for u in [dual.intelURL, dual.armURL] {
        if !curlHeadOK(u) {
            print("::warning::新版本资源不可下载：\(u)")
            emit("status=upstream-missing")
            emit("current_version=\(current)")
            emit("new_version=\(stable)")
            return
        }
    }

    let (newContent, bottleStale) = rewriteFormulaRawDual(
        content, intelURL: dual.intelURL, intelSHA: dual.intelSHA,
        armURL: dual.armURL, armSHA: dual.armSHA)
    // 先验后写：自检在内存里通过才落盘（单包流同例）。
    guard newContent.contains("url \"\(dual.intelURL)\""),
          newContent.contains("url \"\(dual.armURL)\""),
          newContent.contains("sha256 \"\(dual.intelSHA)\""),
          newContent.contains("sha256 \"\(dual.armSHA)\"") else {
        fail("双架构 url/sha 未成功更新")
    }

    do {
        try newContent.write(toFile: formulaFile, atomically: true, encoding: .utf8)
    } catch {
        fail("写回 \(formulaFile) 失败：\(error)")
    }
    if bottleStale {
        print("已摘除失效的 bottle 块（其 sha256 属于旧版本），需重跑 bottle workflow 重建 GHCR 瓶")
    }

    print("公式已更新：\(current) -> \(stable)")
    emit("status=updated")
    emit("current_version=\(current)")
    emit("new_version=\(stable)")
    emit("sha256_intel=\(dual.intelSHA)")
    emit("sha256_arm=\(dual.armSHA)")
    emit("bottle_stale=\(bottleStale)")
}

func runGitHeadCheck(config: CheckConfig, repo: String, branch: String,
                     content: String, formulaFile: String) {
    guard let local = pinnedGitCommit(in: content, repo: repo) else {
        fail("\(formulaFile) 的 url 必须固定 \(repo) 的 40 位 commit SHA")
    }
    print("自有 fork : \(repo)")
    print("固定 commit : \(local)")
    guard let remote = gitRemoteBranchHead(repo: repo, branch: branch) else {
        print("::warning::无法读取 \(repo) 的 \(branch) HEAD")
        emit("status=check-failed")
        emit("current_version=\(local)")
        return
    }
    print("主线 commit : \(remote)")
    if local == remote {
        print("已与 \(branch) 主线一致，无需更新。")
        emit("status=up-to-date")
        emit("current_version=\(local)")
        emit("commit=\(remote)")
        return
    }

    let compareURL = "https://api.github.com/repos/\(repo)/compare/\(local)...\(remote)"
    guard let comparison = fetchJSON(compareURL),
          let relation = comparison["status"] as? String else {
        print("::warning::无法确认 commit 祖先关系（GitHub compare 限流或 commit 不存在）")
        emit("status=check-failed")
        emit("current_version=\(local)")
        return
    }
    switch relation {
    case "behind":
        print("本地 commit 领先主线，保持不动。")
        emit("status=newer-than-brew")
        emit("current_version=\(local)")
        emit("commit=\(remote)")
    case "diverged":
        guard let snapshot = gitSnapshotVersion(repo: repo, sha: remote) else {
            print("::warning::无法解析主线 commit 日期，拒绝生成快照版本")
            emit("status=check-failed")
            emit("current_version=\(local)")
            return
        }
        print("::warning::本地 commit 与 \(branch) 主线已分叉，需人工确认后替换")
        emit("status=manual-sync")
        emit("current_version=\(local)")
        emit("new_version=\(snapshot.version)")
        emit("commit=\(remote)")
    case "ahead":
        guard let snapshot = gitSnapshotVersion(repo: repo, sha: remote) else {
            print("::warning::无法解析主线 commit 日期，拒绝生成快照版本")
            emit("status=check-failed")
            emit("current_version=\(local)")
            return
        }
        if config.isCask {
          guard config.formula == "toshllm" else {
            fail("gitHead cask \(config.formula) 尚未配置源码成品构建")
          }
          print("\(config.formula) 主线已更新，交由源码成品 workflow 构建：\(snapshot.version)")
            emit("status=needs-source-build")
            emit("current_version=\(local)")
            emit("new_version=\(snapshot.version)")
            emit("commit=\(remote)")
            return
        }
        let downloadURL = "https://github.com/\(repo)/archive/\(remote).tar.gz"
        if !curlHeadOK(downloadURL) {
            print("::warning::主线源码归档不可下载：\(downloadURL)")
            emit("status=upstream-missing")
            emit("current_version=\(local)")
            emit("new_version=\(snapshot.version)")
            emit("commit=\(remote)")
            return
        }
        print("本地落后主线，下载源码归档并计算 sha256：\(snapshot.version)")
        guard let tmp = curlDownload(downloadURL), let sha = sha256(ofFile: tmp) else {
            fail("无法获取 \(downloadURL) 的 sha256")
        }
        try? FileManager.default.removeItem(atPath: tmp)
        guard sha.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
            fail("得到的 sha256 不合法：\(sha)")
        }
        guard let current = currentVersion(in: content) else {
            fail("无法从 \(formulaFile) 解析当前快照版本")
        }
        let (newContent, bottleStale) = rewriteFormula(
            content, newURL: downloadURL, newVersion: snapshot.version,
            oldVersion: current, sha: sha)
        guard newContent.contains("url \"\(downloadURL)\""),
              newContent.contains("sha256 \"\(sha)\""),
              newContent.contains("version \"\(snapshot.version)\"") else {
            fail("fork commit/version/sha256 未成功更新")
        }
        do {
            try newContent.write(toFile: formulaFile, atomically: true, encoding: .utf8)
        } catch {
            fail("写回 \(formulaFile) 失败：\(error)")
        }
        print("公式已更新：\(current) -> \(snapshot.version)（\(local.prefix(8)) -> \(remote.prefix(8))）")
        emit("status=updated")
        emit("current_version=\(current)")
        emit("new_version=\(snapshot.version)")
        emit("sha256=\(sha)")
        emit("commit=\(remote)")
        emit("bottle_stale=\(bottleStale)")
    default:
        print("::warning::未知 compare 状态：\(relation)")
        emit("status=check-failed")
        emit("current_version=\(local)")
    }
}

func runCheck(_ config: CheckConfig) {
    let formulaFile = "\(config.formulaPath)/\(config.formula).rb"
    guard let content = try? String(contentsOfFile: formulaFile, encoding: .utf8) else {
        fail("找不到文件：\(formulaFile)（须在仓库根目录运行）")
    }
    if let repo = config.gitHeadRepo {
        runGitHeadCheck(config: config, repo: repo,
                        branch: config.gitHeadBranch ?? "main",
                        content: content, formulaFile: formulaFile)
        return
    }
    if let releaseForArch = config.customReleaseByArch {
        guard let tokens = config.archArtifacts, !tokens.isEmpty else {
            fail("分架构版本来源（\(config.formula)）必须提供 archArtifacts")
        }
        var releases: [String: UpstreamRelease] = [:]
        for token in tokens {
            guard let release = releaseForArch(token) else {
                print("::warning::无法从自定义更新接口获取 \(config.formula) 的 \(token) 版本信息（网络故障或接口变化），跳过")
                emit("status=check-failed")
                return
            }
            releases[token] = release
        }
        runIndependentArchCheck(config: config, content: content, formulaFile: formulaFile,
                                tokens: tokens, releases: releases)
        return
    }

    // 1. 本地版本
    guard let current = currentVersion(in: content) else {
        fail("无法从 \(formulaFile) 解析当前版本号")
    }
    print("本地版本 : \(current)")

    // 2. 上游版本与下载直链（优先级：自定义接口 > 源仓库 raw > github > brew）
    let upstream: UpstreamRelease
    if let custom = config.customRelease {
        // 自定义接口取不到（断网/限流/接口改版）发 check-failed 明示——绝不能静默
        // 跳过，否则 workflow 会把它当"无需更新"吃掉（github 流同例，见 AGENTS.md §11.3）。
        guard let release = custom() else {
            print("::warning::无法从自定义更新接口获取 \(config.formula) 的版本信息（网络故障或接口变化），跳过")
            emit("status=check-failed")
            emit("current_version=\(current)")
            return
        }
        if release.downloadURL.isEmpty, let template = config.downloadURL {
            upstream = UpstreamRelease(version: release.version,
                                       downloadURL: template(release.version),
                                       sha256: release.sha256)
        } else {
            upstream = release
        }
        print("上游版本 : \(upstream.version)（自定义更新接口）")
    } else if let rawURL = config.rawFormulaURL {
        let (status, body) = curlText(rawURL)
        guard status == 0, !body.isEmpty else {
            fail("无法从源仓库 raw 获取 \(config.formula) 的版本信息：\(rawURL)")
        }
        // 双架构 raw（opencode）：双块解析后分流，全程不再走单产物路径
        if config.rawDualArch {
            guard let dual = parseGoReleaserRawDual(body) else {
                fail("无法从源仓库 raw 解析 \(config.formula) 的双架构版本信息：\(rawURL)")
            }
            print("上游版本 : \(dual.version)（源仓库 raw，双架构）")
            runRawDualCheck(config: config, content: content, formulaFile: formulaFile,
                            current: current, dual: dual)
            return
        }
        guard let release = parseGoReleaserRaw(body) else {
            fail("无法从源仓库 raw 获取 \(config.formula) 的版本信息：\(rawURL)")
        }
        upstream = release
        print("上游版本 : \(upstream.version)（源仓库 raw）")
    } else if let repo = config.githubRepo {
        // github 流：releases/latest 跳转目标 tag 判新（不消耗 GitHub API 限额）。
        // tag 前缀（默认 "v"）剥离后即版本号，downloadURL 模板收版本号。
        // tag 取不到（限流/断网）时发 check-failed 明示——绝不能静默跳过，
        // 否则 workflow 会把它当"无需更新"吃掉（2026-09-04 brewui 实测）。
        guard let tag = githubLatestTag(repo: repo), !tag.isEmpty else {
            print("::warning::无法获取 \(repo) 的最新 release tag（限流或网络故障），跳过")
            emit("status=check-failed")
            emit("current_version=\(current)")
            return
        }
        var tagVersion = tag
        if let prefix = config.githubTagPrefix, !prefix.isEmpty,
           tagVersion.hasPrefix(prefix) {
            tagVersion = String(tagVersion.dropFirst(prefix.count))
        }
        guard let template = config.downloadURL else {
            fail("github 流（\(repo)）必须提供 downloadURL 模板")
        }
        upstream = UpstreamRelease(version: tagVersion,
                                   downloadURL: template(tagVersion),
                                   sha256: nil)
        print("上游版本 : \(upstream.version)（github release tag \(tag)）")
    } else {
        guard let brewName = config.brewName else {
            fail("CheckConfig 配置不完整：需要 customRelease、rawFormulaURL、githubRepo 或 brew 流（至少提供 brewName）")
        }
        // 变量名避开外层的 stable / downloadURL（第 4 步之后还要用）
        let resolvedVersion: String
        let resolvedURL: String
        let hintSHA: String?

        if config.brewCask {
            // cask 流：软件在 core 里是 cask（如 zcode），版本字段是 .version 而非
            // .versions.stable。core 的 cask url 是 arm64 的，绝不能直接取 urls——
            // 必须由 downloadURL 模板给出 x64 直链；sha 同样不能用 core 那份
            // （属于另一个架构的包），置 nil 让核心回退下载实算。
            let apiURL = "https://formulae.brew.sh/api/cask/\(brewName).json"
            let (httpCode, body) = curlHTTP(apiURL)
            if httpCode == 404 {
                print("brew 上没有 cask \(brewName)（formulae.brew.sh 404），跳过")
                emit("status=brew-missing")
                emit("current_version=\(current)")
                return
            }
            guard httpCode == 200,
                  let json = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any],
                  let caskVersion = json["version"] as? String, !caskVersion.isEmpty else {
                fail("无法从 formulae.brew.sh 获取 cask \(brewName) 的版本（HTTP \(httpCode.map(String.init) ?? "请求失败")）")
            }
            print("brew cask 版本 : \(caskVersion)")
            if config.archArtifacts != nil {
                // 双架构：逐个 url 由 downloadURLForArch 给（见 runDualArchCheck），
                // 此处只需版本，单 downloadURL 模板不需要（resolvedURL 会被双分支忽略）
                resolvedVersion = caskVersion
                resolvedURL = ""
            } else {
                guard let template = config.downloadURL else {
                    fail("cask 流（\(brewName)）必须提供 downloadURL 模板：core 的 url 是 arm64 的，不能直接使用")
                }
                resolvedVersion = caskVersion
                resolvedURL = template(caskVersion)
            }
            hintSHA = nil
        } else {
            // brew 的 versions.stable 是判据：这是 brew 上的版本号，不是上游 GitHub 的最新版
            let apiURL = "https://formulae.brew.sh/api/formula/\(brewName).json"
            let (httpCode, body) = curlHTTP(apiURL)
            if httpCode == 404 {
                // TODO(brew-missing)：brew 没有收录且未接 customRelease/raw 流的软件，无法判新。
                // 需要为该软件适配版本来源（源 tap 仓库 raw 接 rawFormulaURL，见
                // opencode.swift；或照抄 workbuddy.swift 接上游自有接口），
                // 适配前先明确报告并停在这里（登记于 AGENTS.md §12 待办）。
                print("brew 上没有 \(brewName)（formulae.brew.sh 404），跳过（TODO：适配版本来源）")
                emit("status=brew-missing")
                emit("current_version=\(current)")
                return
            }
            guard httpCode == 200,
                  let json = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any],
                  let versions = json["versions"] as? [String: Any],
                  let formulaVersion = versions["stable"] as? String, !formulaVersion.isEmpty else {
                fail("无法从 formulae.brew.sh 获取 \(brewName) 的 stable 版本（HTTP \(httpCode.map(String.init) ?? "请求失败")）")
            }
            print("brew 版本 : \(formulaVersion)")
            // 全量式：JSON 的 urls.stable.url / .checksum 就是 core 公式 url 行指向的
            // 真实上游直链与其 sha256；模板式（downloadURL 闭包）仍优先，兼容老用法。
            let stableEntry = (json["urls"] as? [String: Any])?["stable"] as? [String: Any]
            if let template = config.downloadURL {
                resolvedURL = template(formulaVersion)
            } else if let jsonURL = stableEntry?["url"] as? String, !jsonURL.isEmpty {
                resolvedURL = jsonURL
            } else {
                fail("无法确定 \(brewName) 的上游下载直链（JSON 缺 urls.stable.url 且未提供 downloadURL 模板）")
            }
            resolvedVersion = formulaVersion
            // hint（JSON 的 checksum）只给全量式：它属于 core 公式指向的源码包，
            // 与全量式写入的 url 是同一 artifact，可直接采用（qemu 链）。
            // 模板式绝不能用 hint：它属于源码 tarball，与模板资产（gh zip /
            // node darwin 包 / buildx 二进制）根本不是同一文件——用了就是错 sha，
            // 制瓶 fetch 即报 reports different checksum
            //（2026-09-16 node/gh/docker-buildx 三连中毒）。
            hintSHA = (config.downloadURL == nil)
                ? stableEntry?["checksum"] as? String : nil
        }

        upstream = UpstreamRelease(version: resolvedVersion,
                                   downloadURL: resolvedURL,
                                   sha256: hintSHA)
    }
    let stable = upstream.version
    let mirrorList = ProcessInfo.processInfo.environment["FORCE_MIRROR_CASKS"] ?? ""
    let forceMirror = config.isCask && config.uploadRelease && mirrorList
        .split(separator: ",")
        .contains { String($0).trimmingCharacters(in: .whitespacesAndNewlines) == config.formula }

    // 3. 版本比较（alwaysUpdate 跳过相等判定：浮动直链/只留最新快照类上游，
    // 内容变化不体现在版本号上，相等也必须走完全链路重验；newer-than 守卫保留）
    if current == stable {
        if config.alwaysUpdate || forceMirror {
            print("强制触发模式：版本相同（\(current)）仍继续更新。")
        } else {
            print("已是最新，无需更新。")
            emit("status=up-to-date")
            emit("current_version=\(current)")
            return
        }
    }
    if compareVersions(current, stable) > 0 {
        print("本地版本(\(current)) 比 上游版本(\(stable)) 更新，保持不动。")
        emit("status=newer-than-brew")
        emit("current_version=\(current)")
        return
    }
    // 数值相等但字面不同（如 yt-dlp 本地 "2026.08.19" vs brew "2026.8.19"）：
    // 同一版本，不更新——否则每次都误报并写出 404 URL（见 AGENTS.md §11.3）。
    // alwaysUpdate 仍只处理字面相等；手动 forceMirror 也允许数值相等的字面差异。
    if current != stable, compareVersions(current, stable) == 0, !forceMirror {
        print("已是最新（数值相等，字面差异：本地 \(current) vs 上游 \(stable)），无需更新。")
        emit("status=up-to-date")
        emit("current_version=\(current)")
        return
    }
    if current == stable {
        print("强制重新镜像：\(config.formula) \(stable)")
    } else {
        print("发现新版本 : \(current) -> \(stable)")
    }

    // 需人工同步的公式（版本耦合 resource / patch_checksum_pairs）：仅告警不自动改写
    if let reason = config.manualSyncReason {
        print("::warning::\(config.formula) 有新版本 \(current) -> \(stable)，但需人工同步：\(reason)")
        emit("status=manual-sync")
        emit("current_version=\(current)")
        emit("new_version=\(stable)")
        return
    }

    // 双架构产物（zcode / konsole）：同一版本多份产物，分流处理后返回
    if config.archArtifacts != nil {
        runDualArchCheck(config: config, content: content, formulaFile: formulaFile,
                         current: current, stable: stable)
        return
    }

    // 4. HEAD 探测新版本资源是否可下载（几乎不产生流量）
    let downloadURL = upstream.downloadURL
    if !curlHeadOK(downloadURL) {
        if let checkReadiness = config.patchedReadinessCheck {
            switch checkReadiness(stable) {
            case .ready:
                print("上游宿主与补丁依赖均已就绪（\(stable)），交由 patched.yml 构建发布")
                emit("status=needs-patched-build")
                emit("current_version=\(current)")
                emit("new_version=\(stable)")
                let parts = stable.split(separator: "-", omittingEmptySubsequences: false)
                if let revision = parts.last, revision.hasPrefix("cn"),
                   Int(revision.dropFirst(2)) != nil {
                    emit("patched_revision=\(revision.dropFirst(2))")
                    emit("patched_host=\(parts.dropLast().joined(separator: "-"))")
                }
                return
            case .waiting(let reason):
                print("暂缓触发 patched.yml（\(stable)）：\(reason)")
                emit("status=waiting-upstream")
                emit("current_version=\(current)")
                emit("new_version=\(stable)")
                return
            case .checkFailed(let reason):
                print("::warning::检查补丁依赖状态失败（\(stable)）：\(reason)")
                emit("status=check-failed")
                emit("current_version=\(current)")
                return
            }
        }
        print("::warning::新版本资源不可下载：\(downloadURL)")
        emit("status=upstream-missing")
        emit("current_version=\(current)")
        emit("new_version=\(stable)")
        return
    }

    // 5. 计算 sha256：上游直接给出的（实测确认归属）> checksums.txt（~2KB）> 下载发布包实算
    var sha = ""
    if let hint = upstream.sha256,
       hint.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil {
        sha = hint
        print("sha256（上游接口直接给出）：\(sha)")
    }
    if sha.isEmpty, let checksumsURL = config.checksumsURL?(stable) {
        let (status, text) = curlText(checksumsURL)
        if status == 0 {
            // 等价 awk -v f="$asset" '$2==f {print $1}'
            let asset = config.asset?(stable) ?? ""
            for line in text.components(separatedBy: "\n") {
                let fields = line.split(separator: " ", omittingEmptySubsequences: true)
                if fields.count >= 2, fields[1] == asset {
                    sha = String(fields[0])
                    break
                }
            }
            if !sha.isEmpty { print("sha256（取自 checksums.txt，仅 2KB）：\(sha)") }
        }
    }
    if sha.isEmpty {
        print("checksums 不可用，回退：下载发布包后本地计算 sha256")
        guard let tmp = curlDownload(downloadURL), let hash = sha256(ofFile: tmp) else {
            fail("无法获取 \(downloadURL) 的 sha256")
        }
        try? FileManager.default.removeItem(atPath: tmp)
        sha = hash
    }
    guard sha.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
        fail("得到的 sha256 不合法：\(sha)")
    }

    // cask：把安装包上传到本仓 Release，url 取 Release 资产地址（而非上游 COS 直链）。
    // 仅 uploadRelease=true 的 cask 走这条路（链接带构建哈希、每次部署都变的那些）；
    // 直引上游 CDN 且链接稳定的 cask（zcode）置 false，url 保持上游直链。
    var finalURL = downloadURL
    if config.isCask && config.uploadRelease {
        let tagName = "\(config.formula)-\(stable)"
        // GitHub 会把空格/括号换成点并折叠连续点；上传名与 cask URL 必须使用
        // 同一个规范化名称，否则会出现 qwen-ime 那种资产已上传但 URL 404。
        let assetName = caskReleaseAssetName(from: downloadURL)
        let repo = ProcessInfo.processInfo.environment["GITHUB_REPOSITORY"] ?? "Bemly/homebrew-tahoe"
        guard let zipPath = curlDownload(downloadURL) else {
            fail("下载 \(config.formula) 发布包失败，无法上传 Release")
        }
        // 校验已算好的 sha 与文件一致（防御性）
        if let fileHash = sha256(ofFile: zipPath), fileHash != sha {
            fail("文件 sha256 不一致：期望 \(sha)，实算 \(fileHash)")
        }
        // gh 用本地文件名做资产名：必须先把 curl 的随机临时文件名
        // （updater-<UUID>）改成上游资产名，否则 Release 里资产名与 cask url
        // 对不上、下载 404（2026-09-04 实测，doubao 首发即因此 404）。
        let namedPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("updater-\(UUID().uuidString)")
            .appendingPathComponent(assetName).path
        do {
            try FileManager.default.createDirectory(
                atPath: (namedPath as NSString).deletingLastPathComponent,
                withIntermediateDirectories: true)
            try FileManager.default.moveItem(atPath: zipPath, toPath: namedPath)
        } catch {
            fail("重命名待上传文件失败：\(error)")
        }
        let gh = which("gh")
        if let gh {
            let repoFlag = "--repo"
            let createArgs = ["release", "create", tagName, namedPath,
                              repoFlag, repo, "--generate-notes", "--title", "\(config.formula) \(stable)"]
            let (cStatus, cOut) = run(gh, createArgs)
            if cStatus != 0 {
                // 同名 tag 已存在（重复运行）→ 改为覆盖上传资产
                let uploadArgs = ["release", "upload", tagName, namedPath, repoFlag, repo, "--clobber"]
                let (uStatus, uOut) = run(gh, uploadArgs)
                if uStatus != 0 {
                    fail("上传 Release 失败：\(cOut)\n\(uOut)")
                }
            }
            finalURL = "https://github.com/\(repo)/releases/download/\(tagName)/\(assetName)"
            print("已上传 Release 资产：\(finalURL)")
        } else {
            print("::warning::未找到 gh CLI，跳过 Release 上传（本地测试时正常）；url 回退为上游直链")
        }
        try? FileManager.default.removeItem(atPath: zipPath)
        try? FileManager.default.removeItem(
            atPath: (namedPath as NSString).deletingLastPathComponent)

        // 清理该 cask 的旧版 Release：只保留本次发布的 tagName，其余 <formula>-* 全删。
        // 删除单个失败只警告不阻断（旧 release 残留只占空间，不影响安装走新版）。
        deleteOldCaskReleases(repo: repo, formula: config.formula, keepTag: tagName)
    }

    // 6. 改写公式/cask：镜像流与全量式（无 downloadURL 模板）整条换 url——
    // JSON 给的是不透明直链，版本子串替换会写出"路径新、文件名旧"的残 URL
    //（2026-09-16 graphviz：path 16.1.0 + 文件名 15.1.1 → 404，且静默进了 main）；
    // 只有模板式才做版本子串替换（保 #{version}/#{arch} 插值）。
    let (newContent, bottleStale) = rewriteFormula(content, newURL: finalURL,
                                                   newVersion: stable, oldVersion: current,
                                                   sha: sha,
                                                   replaceURLLine: (config.uploadRelease
                                                       || config.downloadURL == nil))
    // 7. 改后自检（注意：原始字符串 #"..."# 里 \(...) 不是插值，这里必须用普通字符串）。
    //    自检在内存里做，通过才落盘——先验后写：自检失败直接 fail 退出时文件保持原样，
    //    绝不能把残 URL 写进文件再提交（2026-09-16 graphviz 残 URL 进 main 的教训）。
    if config.uploadRelease {
        guard newContent.contains("url \"\(finalURL)\"") else { fail("url 未成功更新到 \(finalURL)") }
    } else {
        // 字面 url（版本号替换后应与 finalURL 一致），或插值 url（#{version}，
        // version 行已同步则自动指向新版）。
        // 注意：插值判定只看 url 定义行——全文件 contains 会命中 pre/post_install
        // 里无关的 Ruby #{version} 插值，让残 URL 空过自检（2026-09-09 fish 实测：
        // 文件名没换上 4.9.3，自检却因 install 方法里的 #{version} 放行）。
        let literalOK = newContent.contains("url \"\(finalURL)\"")
        let interpOK = newContent.components(separatedBy: "\n").contains {
            isURLDefinitionLine($0) && $0.contains("#{version}")
        }
        guard literalOK || interpOK else { fail("url 未成功更新到 \(finalURL)") }
    }
    guard newContent.contains("sha256 \"\(sha)\"") else { fail("sha256 未成功更新") }

    do {
        try newContent.write(toFile: formulaFile, atomically: true, encoding: .utf8)
    } catch {
        fail("写回 \(formulaFile) 失败：\(error)")
    }
    if bottleStale {
        print("已摘除失效的 bottle 块（其 sha256 属于旧版本），需重跑 bottle workflow 重建 GHCR 瓶")
    }

    print("公式已更新：\(current) -> \(stable)")
    emit("status=updated")
    emit("current_version=\(current)")
    emit("new_version=\(stable)")
    emit("sha256=\(sha)")
    emit("bottle_stale=\(bottleStale)")
}

/// 清理某 cask 的旧版 GitHub Release：只保留 keepTag，其余 tagName 形如 "<formula>-*" 的旧 release 全删。
private func deleteOldCaskReleases(repo: String, formula: String, keepTag: String) {
    deleteOldCaskReleases(repo: repo, formula: formula, keepTags: Set([keepTag]))
}

/// 清理某 cask 的旧版 GitHub Release（全量枚举；判据与 Widgets/release-cleanup.sh 一致）。
/// internal 而非 private：mock 测试要直接调它验证「不多删、不漏删」。
///
/// 旧实现用 `gh release list --limit 100`——那是「取最新 N 条」的窗口：仓库 Release
/// 总数一旦超过窗口，窗口外的旧 tag 永远进不了循环，于是**静默漏删**且不报任何告警
/// （toshllm 的每日快照会持续把水位推高，第一批被漏掉的就是最久没更新的 cask）。
/// 现在改用 `gh api --paginate` 走完全部分页，没有窗口。
func deleteOldCaskReleases(repo: String, formula: String, keepTags: Set<String>) {
    guard let gh = which("gh") else {
        print("::warning::未找到 gh CLI，跳过 \(formula) 的旧版清理")
        return
    }
    // keepTags 为空说明调用方没拿到本次版本号——此时删任何一条都可能删掉正在使用的
    // Release，必须拒绝执行：宁可留旧 tag，也不能误删。
    guard !keepTags.isEmpty else {
        print("::warning::\(formula) 的保留 tag（--keep）为空，拒绝清理（防止误删正在使用的 Release）")
        return
    }
    let dryRunValue = (ProcessInfo.processInfo.environment["RELEASE_CLEANUP_DRY_RUN"] ?? "").lowercased()
    let dryRun = ["1", "true", "yes"].contains(dryRunValue)

    // gh 自身没有请求超时：网络抖动时 --paginate 会长时间挂住，把整个 checker 拖到
    // job 超时。这里给每次 gh 调用设上界，超时按失败处理（只告警，绝不删）。
    // 可用 RELEASE_CLEANUP_TIMEOUT 覆盖（秒），便于本地/测试压缩等待。
    let timeout = TimeInterval(ProcessInfo.processInfo.environment["RELEASE_CLEANUP_TIMEOUT"] ?? "") ?? 120
    func runBounded(_ arguments: [String]) -> (status: Int32, stdout: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gh)
        process.arguments = arguments
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = Pipe()
        do { try process.run() } catch { return (127, "") }
        let watchdog = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        watchdog.cancel()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    /// 非 draft 的 tag 全量清单；失败返回 nil（调用方放弃清理，绝不猜）。
    func listTags() -> [String]? {
        let (status, out) = runBounded(["api", "--paginate",
                                        "repos/\(repo)/releases?per_page=100",
                                        "--jq", ".[] | [(.draft|tostring), .tag_name] | @tsv"])
        guard status == 0 else { return nil }
        return out.split(separator: "\n").compactMap { line -> String? in
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard cols.count >= 2, cols[0] == "false" else { return nil }
            return String(cols[1])
        }
    }

    /// 本 cask 的陈旧 tag：前缀 + 数字（防误删隔壁 lceda-pro / blender@lts），且不在 keepTags。
    func staleTags(from listing: [String]) -> [String] {
        let prefix = "\(formula)-"
        return listing.filter { tag in
            guard tag.hasPrefix(prefix) else { return false }
            let remainder = tag.dropFirst(prefix.count)
            guard remainder.first?.isNumber == true else { return false }
            return !keepTags.contains(tag)
        }
    }

    guard let listing = listTags() else {
        print("::warning::列出 Release 失败，跳过 \(formula) 的旧版清理")
        return
    }
    let stale = staleTags(from: listing)
    print("\(formula) 旧版清理：全量枚举 \(listing.count) 条，待清理 \(stale.count) 条"
          + "（保留 \(keepTags.sorted().joined(separator: ", "))）")

    var failed = 0
    for tag in stale {
        if dryRun {
            print("[dry-run] 将删除 Release：\(tag)")
            continue
        }
        let (status, _) = runBounded(["release", "delete", tag, "--repo", repo, "--yes"])
        if status == 0 {
            print("已删除旧版 Release：\(tag)")
        } else {
            failed += 1
            print("::warning::删除旧版 Release \(tag) 失败，跳过（不影响发版结果）")
        }
    }
    if dryRun {
        print("\(formula) 旧版清理：dry-run 结束，未删除任何 Release")
        return
    }

    // 没删东西就没有漏删可言，跳过复验（watcher 每天每个 cask 都要跑一遍，
    // 省掉这次全量枚举能把整轮 API 调用砍半）。
    guard !stale.isEmpty else { return }

    // 删后复枚举：漏删必须显式点名告警，绝不能静默。
    if let after = listTags() {
        let leftover = staleTags(from: after)
        if leftover.isEmpty {
            print("\(formula) 旧版清理：复验通过，无陈旧 Release 残留")
        } else {
            print("::warning::\(formula) 仍有未清掉的旧版 Release（删除失败或权限不足）："
                  + leftover.joined(separator: ", "))
        }
    } else {
        print("::warning::删除后复枚举失败，无法确认 \(formula) 的旧 Release 是否清干净")
    }
    if failed > 0 {
        print("::warning::\(formula) 本次有 \(failed) 个旧版 Release 删除失败")
    }
}
