#!/usr/bin/env bash
# Claude(총괄) → Gemini(부하) 위임 래퍼. Google AI Studio 무료 등급 전용.
# 사용: scripts/ask-gemini.sh "지시문"            (gemini-3.5-flash → 한도 차면 gemini-3.5-flash-lite)
#       cat 자료.md | scripts/ask-gemini.sh "이 자료를 요약해줘"   (stdin 을 자료로 첨부)
#       GEMINI_MODEL=gemini-3.5-flash-lite scripts/ask-gemini.sh "..."   (모델 하나만 지정)
# API 키는 환경의 네트워크 프록시가 주입한다(코드에 키 없음).
# 무료 한도 보호: 무료 등급 모델만 쓰고, 429(한도 초과)·503(과부하)면 다음 무료 모델로 넘어가며 모두 차면 중단.
# 하루 호출 상한 GEMINI_MAX_CALLS(기본 50, 요청 단위).
set -euo pipefail
[[ $# -ge 1 ]] || { echo "usage: $0 \"prompt\" [< context]" >&2; exit 2; }
models="${GEMINI_MODEL:-gemini-3.5-flash gemini-3.5-flash-lite}"
max="${GEMINI_MAX_CALLS:-50}"
counter="/tmp/gemini-calls-$(date +%F)"
ctx=""; if [[ -p /dev/stdin || -f /dev/stdin ]]; then ctx="$(cat)"; fi
for model in $models; do
  n=$(( $(cat "$counter" 2>/dev/null || echo 0) + 1 ))
  if (( n > max )); then echo "Gemini 호출 상한($max/일) 도달: 무료 한도 보호로 중단" >&2; exit 4; fi
  echo "$n" > "$counter"
  body=$(PROMPT="$1" CTX="$ctx" MODEL="$model" node -e '
const p=process.env.PROMPT, c=process.env.CTX;
const content = c ? p + "\n\n--- 자료 ---\n" + c : p;
process.stdout.write(JSON.stringify({model:process.env.MODEL,messages:[{role:"user",content}]}));')
  resp=$(curl -sS --max-time 180 -w '\n%{http_code}' \
    https://generativelanguage.googleapis.com/v1beta/openai/chat/completions \
    -H "Authorization: Bearer proxy-injected" -H "Content-Type: application/json" -d "$body")
  code="${resp##*$'\n'}"; json="${resp%$'\n'*}"
  case "$code" in
    200) printf '%s' "$json" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).choices[0].message.content))'
         [[ "$model" == "${models%% *}" ]] || echo "(대체 모델 $model 사용)" >&2
         exit 0 ;;
    429|503) echo "$model 사용 불가(HTTP $code: 무료 한도 초과 또는 과부하), 다음 무료 모델로" >&2 ;;
    *)   echo "Gemini 오류 HTTP $code ($model): $(printf '%s' "$json" | head -c 300)" >&2; exit 1 ;;
  esac
done
echo "모든 무료 모델 사용 불가: 재시도하지 않고 중단" >&2; exit 5
