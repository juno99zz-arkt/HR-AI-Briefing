#!/usr/bin/env bash
# Claude(총괄) → Codex(부하) 작업 위임 래퍼.
# 사용: scripts/ask-codex.sh [-r] "지시문"
#   -r : 읽기 전용(분석·리뷰). 기본은 저장소 쓰기 허용(workspace-write).
# 결과(Codex 최종 답변)는 stdout 으로, 전체 로그는 /tmp/codex-last.log 로.
set -euo pipefail
mode=workspace-write
if [[ "${1:-}" == "-r" ]]; then mode=read-only; shift; fi
[[ $# -ge 1 ]] || { echo "usage: $0 [-r] \"prompt\"" >&2; exit 2; }
command -v codex >/dev/null || npm i -g @openai/codex >/dev/null 2>&1
if [[ ! -f "$HOME/.codex/auth.json" ]]; then
  echo "Codex 미로그인: 'codex login --device-auth' 로 ChatGPT 구독 로그인 필요" >&2; exit 3
fi
root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
out="$(mktemp)"
codex exec --skip-git-repo-check -s "$mode" -C "$root" -o "$out" "$1" < /dev/null > /tmp/codex-last.log 2>&1
cat "$out"; rm -f "$out"
