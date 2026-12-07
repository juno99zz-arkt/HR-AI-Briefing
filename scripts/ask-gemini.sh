#!/usr/bin/env bash
# Claude(총괄) → Gemini(부하) 위임 래퍼. Google AI Studio 무료 등급 전용.
# 사용: scripts/ask-gemini.sh "지시문"            (기본 모델 gemini-3.5-flash-lite)
#       cat 자료.md | scripts/ask-gemini.sh "이 자료를 요약해줘"   (stdin 을 자료로 첨부)
#       GEMINI_MODEL=gemini-3.5-flash scripts/ask-gemini.sh "..."
# API 키는 환경의 네트워크 프록시가 주입한다(코드에 키 없음).
# 무료 한도 보호: 429(한도 초과)면 재시도 없이 즉시 중단. 세션당 호출 상한 GEMINI_MAX_CALLS(기본 50).
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: $0 \"prompt\" [< context]" >&2; exit 2; }
model="${GEMINI_MODEL:-gemini-3.5-flash-lite}"
max="${GEMINI_MAX_CALLS:-50}"
counter="/tmp/gemini-calls-$(date +%F)"
n=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 ))
if (( n > max )); then echo "Gemini 호출 상한($max/일) 도달: 무료 한도 보호로 중단" >&2; exit 4; fi
echo "$n" > "$counter"
ctx=""; [[ -t 0 ]] || ctx="$(cat)"
body=$(PROMPT="$1" CTX="$ctx" MODEL="$model" node -e '
const p=process.env.PROMPT, c=process.env.CTX;
const content = c ? p + "\n\n--- 자료 ---\n" + c : p;
process.stdout.write(JSON.stringify({model:process.env.MODEL,messages:[{role:"user",content}]}));')
resp=$(curl -sS --max-time 180 -w '\n%{http_code}' \
  https://generativelanguage.googleapis.com/v1beta/openai/chat/completions \
  -H "Authorization: Bearer proxy-injected" -H "Content-Type: application/json" -d "$body")
code="${resp##*$'\n'}"; json="${resp%$'\n'*}"
case "$code" in
  200) printf '%s' "$json" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).choices[0].message.content))' ;;
  429) echo "Gemini 무료 한도 초과(429): 재시도하지 않고 중단" >&2; exit 5 ;;
  *)   echo "Gemini 오류 HTTP $code: $(printf '%s' "$json" | head -c 300)" >&2; exit 1 ;;
esac
