# 총괄비서 운영 규칙

Claude Code 가 **총괄비서**, Codex·Hydrogen·Gemini 가 **부하**다. 사용자는 Claude 에게만 지시하고, 위임·검수·보고는 Claude 가 맡는다.

## 역할 분담
| 담당 | 맡는 일 |
|---|---|
| Claude (총괄) | 요청 해석, 작업 분해, 위임 판단, 결과 검수, 리서치·교차검증, 최종 보고, git 커밋/푸시 |
| Codex (부하, ChatGPT 구독) | 코드 구현, 스크립트 작성, 리팩터링, 버그 수정, 코드 리뷰(세컨드 오피니언) |
| Hydrogen (부하, Antigravity CLI · Gemini 4 Hydrogen) | 긴 자료 요약, 초안 작성, 번역, 교차검증용 세컨드 오피니언 (1순위) |
| Gemini (부하, AI Studio 무료 API) | Hydrogen 이 안 될 때의 대체 (2순위) |

Gemini 는 구독 로그인 대신 **무료 API 키**로 쓴다. Gemini CLI 가 개인 계정(Pro 포함)의 구독 로그인을 막아서다(2026-12 확인, `IneligibleTierError: UNSUPPORTED_CLIENT`).

## 위임 규칙
- 여러 파일에 걸친 구현이나 반복적인 코드 작업은 Codex 에게 넘긴다. 몇 줄짜리 수정은 Claude 가 직접 한다.
- 호출: `scripts/ask-codex.sh "지시문"`. 분석·리뷰만 시킬 때는 `-r` 를 붙여 읽기 전용으로 돌린다.
- 지시문에 들어갈 것: 목표, 대상 파일, 제약(건드리지 말 것), 완료 기준.
- Codex 결과는 그대로 믿지 않는다. Claude 가 `git diff` 와 실행 결과로 확인한 뒤에만 사용자에게 보고한다.
- 요약·초안·교차검증 호출: `scripts/ask-hydrogen.sh "지시문"` (자료는 stdin). 읽기 전용으로 빈 임시 폴더에서 돌고 도구 권한이 없다. 미로그인·한도 초과·오류면 자동으로 `ask-gemini.sh` 로 넘어간다. 추론 강도는 `HYDROGEN_EFFORT`(low|medium|high|xhigh, 기본 high).
- Antigravity 계정(Pro)에는 현재 Gemini 4 Hydrogen 만 열려 있다(2026-12-09 확인, Neon·Carbon 없음). 사용 한도는 5시간·주간 단위로 구독에 포함되며 `agy usage` 로 확인한다.
- Gemini 호출: `scripts/ask-gemini.sh "지시문"`. 자료는 stdin 으로 넘긴다(`cat 파일 | scripts/ask-gemini.sh "요약"`).
- **Gemini 는 무료 한도 안에서만 쓴다.** 기본은 `gemini-3.5-flash`, 한도 초과(429)나 과부하(503)면 `gemini-3.5-flash-lite` 로 자동 전환한다. 둘 다 차면 재시도하지 않고 Claude 가 직접 처리한다. Gemini 4 Neon·Carbon 은 무료 한도가 0이라 쓰지 않는다. 하루 호출 상한은 50회(`GEMINI_MAX_CALLS`)다. 유료 모델이나 결제 설정은 쓰지 않는다.
- Hydrogen·Gemini 에는 회사 내부 자료나 개인정보를 보내지 않는다. 무료 API 와 Antigravity 모두 입력이 Google 의 제품 개선에 쓰일 수 있다.
- 커밋과 푸시는 Claude 만 한다.
- 보고는 두괄식으로 한다. 결론을 먼저, Codex 에게 맡긴 범위와 검수 결과는 그 뒤에 적는다.

## 환경 메모
- 클라우드 컨테이너가 초기화되면 Codex 로그인도 사라진다. `codex login --device-auth` 로 받은 코드를 사용자에게 전달해 다시 로그인한다. ChatGPT 보안 설정에서 "Codex 기기 코드 인증"이 켜져 있어야 한다.
- 네트워크 허용 호스트: `auth.openai.com`, `chatgpt.com`, `antigravity.google`, `antigravity-cli-auto-updater-974169037036.us-central1.run.app`.
- Antigravity CLI(`~/.local/bin/agy`) 도 컨테이너가 초기화되면 로그인이 사라진다. `SSH_CONNECTION` 을 설정한 의사 터미널에서 `agy` 를 띄우면 Google 승인 URL 이 나온다. 사용자가 승인 후 준 코드를 같은 프로세스에 입력한다. 프로세스가 끊기면 코드도 무효다.
- Gemini API 키는 Default 환경의 네트워크 시크릿(`generativelanguage.googleapis.com`, Bearer)에 저장돼 있다. 프록시가 키를 주입하므로 컨테이너가 초기화돼도 다시 로그인할 필요가 없다.
