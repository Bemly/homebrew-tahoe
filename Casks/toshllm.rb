cask "toshllm" do
  version "2026.12.23-cb4d6897"
  sha256 "b133c41e156aacef3d9269c7b9c2dfa1f8c0832810e6406e892c1ea37d925de6"

  # 源码构建自 Bemly/toshllm 的固定 commit，watcher 比较 main HEAD，
  # 落后时由 patched.yml 构建 dmg、上传本仓 Release 并回填版本/sha。
  # source: https://github.com/Bemly/toshllm/archive/cb4d68975e5feadec069fb0c65dd0d5fd6539478.tar.gz
  url "https://github.com/Bemly/homebrew-tahoe/releases/download/toshllm-#{version}/ToshLLM-v#{version}.dmg"
  name "ToshLLM"
  desc "Run local LLMs on Intel hardware with AMD GPU acceleration"
  homepage "https://github.com/Bemly/toshllm"

  # Intel-only：app 与三个 Metal 引擎均为 thin x86_64，构建时禁用 app 自更新。
  depends_on arch: :x86_64
  depends_on macos: :tahoe

  app "ToshLLM.app"

  uninstall quit: "dev.engel.toshllm"

  caveats <<~EOS
    需要 Intel Mac + 支持 Metal 的 AMD 独立显卡，建议 16 GB 以上内存
    （35B 级 MoE 模型建议 32 GB）。

    本 cask 从 Bemly fork 源码构建，捆绑本 tap 的 llama.cpp、sd.cpp、
    audio.cpp 三个 Metal 引擎；仅支持 AVX2 及更新的 Intel Mac。
  EOS
end
