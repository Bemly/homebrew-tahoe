#!/usr/bin/env bash
# Widgets/release-cleanup.sh — 本仓 cask Release 的旧版清理
#
#   Widgets/release-cleanup.sh --formula <cask> --keep <tag>[,<tag>...]
#                              [--repo owner/repo] [--dry-run]
#
# 规则（与 updater/UpdaterCore.swift 的 deleteOldCaskReleases 逐条一致）：
#   删除满足全部条件的 Release：非 draft、tag 以 "<formula>-" 开头、剩余部分以数字
#   开头、且不在 --keep 里。「前缀 + 数字」是防误删隔壁 cask 的硬判据
#   （lceda vs lceda-pro、blender vs blender@lts）。
#
# 为什么全量枚举：gh release list 是「取最新 N 条」的窗口（旧实现 --limit 100 /
# 200）。仓库 Release 总数一旦超过窗口，窗口外的旧 tag 永远看不到 → 静默漏删。
# 本脚本用 gh api --paginate 走完所有分页，没有窗口。
#
# 契约：
#   * --keep 为空 → 拒绝执行（防止变量没传导致清空整个 cask 的 Release）；
#   * 全量枚举失败 → 只告警、不删任何东西（宁可留旧 tag，不冒误删风险）；
#   * 单个删除失败不中断，但会在结尾汇总告警；
#   * 删完复枚举校验，仍有残留 → ::warning:: 点名，绝不静默；
#   * --dry-run（或 RELEASE_CLEANUP_DRY_RUN=1）只打印将删清单，不调删除。

set -euo pipefail

repo="${GITHUB_REPOSITORY:-bemly/homebrew-tahoe}"
formula=""
keep_raw=""
dry_run="${RELEASE_CLEANUP_DRY_RUN:-0}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) repo="$2"; shift 2 ;;
    --formula) formula="$2"; shift 2 ;;
    --keep) keep_raw="$2"; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    *) echo "release-cleanup: unknown argument: $1" >&2; exit 2 ;;
  esac
done

[[ -n "$formula" ]] || { echo "::error::release-cleanup: 缺少 --formula" >&2; exit 2; }
if [[ -z "$keep_raw" ]]; then
  echo "::warning::release-cleanup: ${formula} 的 --keep 为空，拒绝清理（防止误删正在使用的 Release）"
  exit 0
fi
if ! command -v gh >/dev/null 2>&1; then
  echo "::warning::release-cleanup: 未找到 gh CLI，跳过 ${formula} 的旧版清理"
  exit 0
fi

# keep 用「换行包夹」字符串匹配，避免 bash 3.2 没有关联数组。
keep_list=$'\n'"${keep_raw//,/$'\n'}"$'\n'
is_kept() { [[ "$keep_list" == *$'\n'"$1"$'\n'* ]]; }

# gh 自身没有请求超时：网络抖动时 --paginate 会长时间挂住。这里给每次调用设上界，
# 超时按失败处理（只告警，绝不删）。RELEASE_CLEANUP_TIMEOUT 覆盖秒数（默认 120）。
cleanup_timeout="${RELEASE_CLEANUP_TIMEOUT:-120}"
run_gh() {
  if command -v timeout >/dev/null 2>&1; then
    timeout "$cleanup_timeout" gh "$@"
  elif command -v gtimeout >/dev/null 2>&1; then
    gtimeout "$cleanup_timeout" gh "$@"
  else
    # macOS 自带 perl；alarm 定时器跨 exec 保留，等价于 timeout
    perl -e 'alarm shift; exec @ARGV' "$cleanup_timeout" gh "$@"
  fi
}

# 非 draft 的 tag 全量清单；失败返回非零（调用方决定是否放弃）。
list_tags() {
  run_gh api --paginate "repos/${repo}/releases?per_page=100" \
    --jq '.[] | [(.draft|tostring), .tag_name] | @tsv' 2>/dev/null \
    | awk -F'\t' '$1 == "false" && NF >= 2 && $2 != "" { print $2 }'
}

# 本 cask 的陈旧 tag（严格同一判据，主清理与复验共用）。
stale_tags() {
  awk -v prefix="${formula}-" '
    index($0, prefix) == 1 {
      rest = substr($0, length(prefix) + 1)
      if (rest ~ /^[0-9]/) print
    }' | while IFS= read -r tag; do
      is_kept "$tag" || printf '%s\n' "$tag"
    done
}

if ! listing="$(list_tags)"; then
  echo "::warning::release-cleanup: 列出 ${repo} 的 Release 失败，跳过 ${formula} 的旧版清理"
  exit 0
fi

total="$(printf '%s\n' "$listing" | awk 'NF { n++ } END { print n + 0 }')"
stale="$(printf '%s\n' "$listing" | stale_tags)"
stale_count="$(printf '%s\n' "$stale" | awk 'NF { n++ } END { print n + 0 }')"
echo "release-cleanup: ${formula} 全量枚举 ${total} 条，待清理 ${stale_count} 条（保留 ${keep_raw}）"

failed=0
while IFS= read -r tag; do
  [[ -n "$tag" ]] || continue
  if [[ "$dry_run" == "1" || "$dry_run" == "true" || "$dry_run" == "yes" ]]; then
    echo "[dry-run] 将删除 Release：${tag}"
    continue
  fi
  if run_gh release delete "$tag" --repo "$repo" --yes >/dev/null 2>&1; then
    echo "已删除旧版 Release：${tag}"
  else
    failed=$((failed + 1))
    echo "::warning::删除旧版 Release ${tag} 失败，跳过（不影响发版结果）"
  fi
done <<< "$stale"

if [[ "$dry_run" == "1" || "$dry_run" == "true" || "$dry_run" == "yes" ]]; then
  echo "release-cleanup: dry-run 结束，未删除任何 Release"
  exit 0
fi

# 没删东西就没有漏删可言，跳过复验（watcher 每天每个 cask 都要跑，省一半 API 调用）。
if [[ "$stale_count" -eq 0 ]]; then
  echo "release-cleanup: ${formula} 无陈旧 Release，无需清理"
  exit 0
fi

# 删后复枚举：漏删必须显式告警，绝不能静默。
if after="$(list_tags)"; then
  leftover="$(printf '%s\n' "$after" | stale_tags)"
  if [[ -n "$leftover" ]]; then
    echo "::warning::${formula} 仍有未清掉的旧版 Release（删除失败或权限不足）：$(printf '%s' "$leftover" | tr '\n' ' ')"
  else
    echo "release-cleanup: ${formula} 复验通过，无陈旧 Release 残留"
  fi
else
  echo "::warning::删除后复枚举失败，无法确认 ${formula} 的旧 Release 是否清干净"
fi
if [[ "$failed" -gt 0 ]]; then
  echo "::warning::${formula} 本次有 ${failed} 个旧版 Release 删除失败"
fi
