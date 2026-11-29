cask "aida67" do
  version "0.1.0"
  sha256 "d6b93142bbb731dc69ad7445fd92ac57fc25bc5befd8f48a0b12656d4bedd516"

  # 镜像到本仓 Release（tag aida67-<ver>，资产名沿用上游 AIDA67.zip）：
  # 本 tap 政策是所有 cask 都镜像最新版（直引只做过渡）；url 用 #{version}
  # 插值（tag 带版本、文件名无版本），否则 audit 会因"URL 无版本"要求
  # sha256 :no_check。
  # 版本更新由 updater/aida67.swift 跟 GitHub release（UpdaterCore github 流），
  # 有更新时下载、上传本仓 Release、改写本文件。
  url "https://github.com/Bemly/homebrew-tahoe/releases/download/aida67-#{version}/AIDA67.zip"
  name "AIDA67"
  desc "Hardware diagnostics and benchmarking app"
  homepage "https://github.com/JOHN-decm/AIDA67"

  # 上游要求 macOS 14+；本 tap 只收录 macOS 26(Tahoe) 及以上可用的软件。
  # Universal 包（x86_64+arm64 双切片，实测），单包覆盖双架构。
  depends_on macos: :tahoe

  app "AIDA67.app"

  # 上游为 ad hoc 签名且未公证（spctl 实测 rejected），残留 quarantine
  # 会触发 Gatekeeper 拦截；包体 sha256 已校验，完整性不依赖 Gatekeeper。
  # 只清 quarantine，不碰其他属性。
  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-d", "-r", "-s", "com.apple.quarantine", "{{appdir}}/AIDA67.app"],
        writable_paths: ["{{appdir}}/AIDA67.app"],
        must_succeed:   false
  end

  uninstall quit: "local.macdiagnostics.app"

  caveats <<~EOS
    安装时已自动清除隔离属性（上游 ad hoc 签名且未公证）；如仍被拦截，
    在 /Applications 里右键 AIDA67.app → 打开 → 仍要打开一次即可。
  EOS
end
