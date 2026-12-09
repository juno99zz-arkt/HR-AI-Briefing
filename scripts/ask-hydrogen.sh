#!/usr/bin/env bash
# Claude(총괄) → Gemini 4 Hydrogen(부하, Antigravity CLI 구독 한도) 위임 래퍼.
# 사용: scripts/ask-hydrogen.sh "지시문"
#       cat 자료.md | scripts/ask-hydrogen.sh "이 자료를 요약해줘"
#       HYDROGEN_EFFORT=xhigh scripts/ask-hydrogen.sh "..."   (low|medium|high|xhigh, 기본 high)
# 읽기 전용: sandbox, 빈 임시 폴더에서 실행하며 도구 권한을 주지 않는다.
# 실패(미로그인·한도 초과·오류)하면 scripts/ask-gemini.sh(무료 API)로 넘긴다.
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: $0 \"prompt\" [< context]" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
export PATH="$HOME/.local/bin:$PATH"
effort="${HYDROGEN_EFFORT:-high}"
ctx=""; if [[ -p /dev/stdin || -f /dev/stdin ]]; then ctx="$(cat)"; fi
prompt="$1"; [[ -n "$ctx" ]] && prompt="$1"$'\n\n--- 자료 ---\n'"$ctx"
prompt="도구(파일·명령·검색)를 쓰지 말고, 아래 지시에 대한 최종 답만 바로 텍스트로 출력하라."$'\n\n'"$prompt"
run_gemini() { echo "Hydrogen 사용 불가($1) → Gemini 무료 API 로 대체" >&2
  if [[ -n "$ctx" ]]; then printf '%s' "$ctx" | "$here/ask-gemini.sh" "$2"; else "$here/ask-gemini.sh" "$2" < /dev/null; fi; exit $?; }
command -v agy >/dev/null || run_gemini "agy 미설치" "$1"
# agy 는 지시문을 명령줄 인자로 받으므로 인자 길이 제한(약 128KB) 아래에서만 쓴다
(( ${#prompt} < 100000 )) || run_gemini "자료가 100KB 초과" "$1"
[[ -s "$HOME/.gemini/antigravity-cli/antigravity-oauth-token" ]] || run_gemini "미로그인" "$1"
work="$(mktemp -d)"; out="$(mktemp)"; trap 'rm -rf "$work" "$out"' EXIT
if (cd "$work" && timeout 600 agy -p "$prompt" --model "gemini-4-hydrogen-$effort" --sandbox \
      --print-timeout 580s < /dev/null > "$out" 2>&1) && [[ -s "$out" ]] && ! grep -qiE '^jetski: |quota|rate.?limit|RESOURCE_EXHAUSTED' "$out"; then
  cat "$out"
else
  run_gemini "$(head -c 200 "$out" | tr '\n' ' ')" "$1"
fi
