# 릴스 "클로드 무제한급 필수 플러그인 3가지" 검증 노트

결론: 쓸 만한 건 **Task Observer** 하나, **Claude Mem**은 PC에서만 조건부, **OmniRoute**는 회사 업무에 쓰지 않는다.

- 출처 릴스: instagram.com/reel/Df4Xb4_yrXD (계정 reelta.gangsa, 40.8초, 조회 92,363 · 댓글 5,313, 2026-12-09 확인)
- 영상은 내레이션 없이 화면 자막으로 3개를 소개한다. "설치법은 팔로우 후 댓글 달면 DM"으로 끝나는 댓글 유도형이다. 설치법은 아래에 정리했으니 댓글은 필요 없다.
- 확인 방법: 각 저장소를 2026-12-09에 직접 받아 README·설치 문서·라이선스를 읽었다.

## 1. 한눈에 보기

| # | 릴스 이름 | 실제 저장소 (확인 버전) | 릴스 주장 | 확인된 사실 | 판정 |
|---|---|---|---|---|---|
| 1 | OmniRoute | `diegosouzapw/OmniRoute` (v3.8.56, MIT) | 무료 API 200개 연결, 매달 16억 토큰 무료 | 여러 AI 업체의 **무료 요금제를 각자 가입해서** 한 주소로 묶는 로컬 중계 서버. 저장소 README 스스로 "합계 약 118억은 종료된 혜택까지 단순 합산, 중복 없이 세면 월 약 1.16억"이라고 적음 | **쓰지 않음** |
| 2 | Claude Mem | `thedotmack/claude-mem` (v17.3.1, Apache-2.0) | 프로젝트·파일을 전부 기억, 같은 설명 반복 불필요 | 세션의 도구 사용 기록을 요약해 `~/.claude-mem`(SQLite + Chroma 벡터DB)에 쌓고, 다음 세션 시작 때 색인을 넣어 줌. 요약은 별도 모델이 하므로 **토큰이 추가로 든다** | PC에서만 **조건부** |
| 3 | Task Observer | `rebelytics/one-skill-to-rule-them-all` (v3.14.0, CC BY 4.0) | 반복 업무를 눈치채고 자동화 스킬을 만들어 줌 | 작업 중 지적·반복 작업을 "관찰 기록"으로 남기고, 주간 리뷰에서 스킬 수정안·신규 스킬 후보를 **승인받은 뒤에만** 반영 | **추천** (PC) |

## 2. 도구별 설명

### ① OmniRoute — 쓰지 않는다

무엇인가: Claude Code 같은 도구가 `http://localhost:20128/v1` 한 주소로 요청을 보내면, 연결해 둔 업체들(구독 → 유료 키 → 저가 → 무료 순) 중 한도가 남은 곳으로 돌려 보내는 게이트웨이(중계기).

릴스와 다른 점:

| 항목 | 릴스 | 실제 |
|---|---|---|
| 무료 토큰 | 매달 16억 | README: 단순 합산 약 118억, 공유 한도를 한 번씩만 세면 **월 약 1.16억**. 각 업체에 직접 가입·키 발급 필요 |
| 무엇이 무료인가 | "클로드 무제한" | 무료로 붙는 건 대부분 **Claude가 아닌 다른 모델**. 화면만 Claude Code이고 답하는 모델은 바뀐다 |

쓰지 않는 이유:
1. **정보 유출**: 코드·문서가 가입한 무료 업체들로 나간다. 무료 요금제는 입력 데이터를 학습에 쓰는 약관이 흔하다. 미공개 시험 데이터·고객 정보가 섞이는 우리 업무에는 맞지 않는다.
2. **약관 위험**: README가 직접 "TLS stealth(접속 위장)", "AI 차단 우회 3단계 프록시", 약관상 피해야 할 업체(`tos: avoid`) 목록을 언급한다. 우회 기능이 핵심 기능에 들어 있다는 뜻이다.
3. **품질 변동**: 요청마다 모델이 바뀌면 같은 작업의 결과 품질이 일정하지 않다.

### ② Claude Mem — PC에서만, 설정을 골라서

무엇인가: 훅(hook, 특정 시점에 자동 실행되는 스크립트)으로 세션 중 도구 사용을 수집 → 백그라운드 워커가 요약 → 다음 세션 시작 때 "지난 작업 색인"을 자동 주입. 필요하면 검색으로 상세를 꺼낸다.

알고 써야 할 것:

| 항목 | 내용 |
|---|---|
| 비용 | 요약 모델을 고른다: 본인 Anthropic 요금제 사용량 소모 / OpenRouter·Gemini 키 / 유료 CMEM Pro(30일 체험 후 월 12달러) |
| 개인정보 | 기본은 내 PC 저장. 단 익명 사용 통계가 **기본 켜짐**, 설치 중 이메일 입력·클라우드 동기화 권유가 나온다 |
| 비밀 정보 | 프롬프트에서 `<private>...</private>`로 감싼 부분은 저장 전 제거된다 |
| 클라우드 세션 | 이 저장소의 클라우드 세션은 끝나면 홈 폴더가 지워져 기억이 남지 않는다. **설치 의미 없음** |
| 중복 | Claude Code 자체 자동 메모리 + 이 저장소의 `CLAUDE.md`가 이미 "매번 같은 설명" 문제를 상당 부분 해결한다. 추가 가치는 지난 세션 내용을 검색하는 기능 |

PC 설치(가입·유료 체험 없이 내 요금제로):

```bash
CLAUDE_MEM_ONLINE_OPTIN=false npx claude-mem install --provider claude
npx claude-mem telemetry disable      # 사용 통계 끄기
npx claude-mem doctor                 # 설치 점검
```

- 요약 모델은 설치 중 Haiku를 고르면 사용량 부담이 가장 작다.
- `npm install -g claude-mem`은 라이브러리만 깔고 훅을 등록하지 않는다. 위 명령을 쓴다.
- 비공식 복제 저장소(예: 토큰 거래 링크가 붙은 미러)가 검색에 걸린다. `thedotmack/claude-mem`만 쓴다.

### ③ Task Observer — 추천 (PC)

무엇인가: 작업하면서 생기는 ① 내가 고쳐 준 것 ② 반복되는 작업 ③ 판단 기준을 관찰 파일로 하나씩 남긴다. 주간 리뷰 때 근거와 이유가 붙은 스킬 수정안·신규 스킬 후보를 내고, **내가 승인해야만** 스킬이 바뀐다.

우리 쪽 연결:
- 이 저장소의 `delegation-loop` 스킬(3번 반복한 일을 플레이북으로)과 역할이 겹친다. 차이는 **발견을 자동으로 하느냐**다. Task Observer가 후보를 찾아 주고, 플레이북은 `delegation-loop`로 만드는 조합이 맞다.
- 예: 쇼츠 제작 때 매번 같은 수치 확인·이메일 교체를 지적한다면, 그게 관찰로 쌓여 `fawoo-video` 스킬 수정안으로 올라온다.

알고 써야 할 것:

| 항목 | 내용 |
|---|---|
| 비용 | 매 세션 본문 약 600줄, 약 1만 토큰(저장소 README 추정치) + 활성화 블록 |
| 저장 위치 | 관찰 기록은 고정된 개인 폴더에 둬야 한다. **이 공개 저장소 안에 두면 안 된다**(작업 지적 내용이 공개됨). 클라우드 세션도 홈 폴더가 지워지므로 PC 전용 |
| 실행 환경 | 보조 스크립트가 bash다. Windows는 Git Bash가 있어야 한다 |
| 활성화 | 설치만으로는 잘 안 켜진다. 개인 `~/.claude/CLAUDE.md`에 활성화 블록을 넣고, 가능하면 SessionStart 훅까지 건다 |
| 네트워크 | 평소엔 외부 접속 없음(로컬 파일만 읽고 씀) |

PC 설치(Claude Code 안에서):

```
/plugin marketplace add rebelytics/one-skill-to-rule-them-all
/plugin install task-observer@one-skill-to-rule-them-all
/reload-plugins
```

그다음 Claude Code에 이렇게 시키면 된다:

> task-observer의 references/environments.md "Recommended activation setup"과 "A session-start hook" 절을 읽고, 관찰 폴더를 `D:\FAWOO_ARCHIVE` 밖의 개인 폴더(예: `C:\Users\<나>\claude-observer`)로 고정해서 활성화 블록을 내 개인 `~/.claude/CLAUDE.md`에 넣어 줘. 저장소 CLAUDE.md는 건드리지 마.

설치 후 **새 세션**을 열어 `skill-observations/session-starts.log`에 줄이 찍히는지 확인한다(설치한 세션에서는 확인되지 않는다).

## 3. 이 저장소에 직접 넣지 않은 이유

| 도구 | 저장소 `.claude/skills/`에 넣지 않은 이유 |
|---|---|
| OmniRoute | 쓰지 않음 |
| Claude Mem | 플러그인+상주 워커 구조라 스킬 폴더로 옮길 수 없고, 클라우드 세션에선 기억이 남지 않음 |
| Task Observer | 저장소에 넣으면 이 저장소의 모든 세션에서 먼저 실행된다(세션당 약 1만 토큰). 관찰 기록을 둘 영구·비공개 폴더가 클라우드 세션에 없다 |

## 출처

- OmniRoute README (v3.8.56, 2026-12-09 기준 main): github.com/diegosouzapw/OmniRoute
- claude-mem README, docs/public/installation.mdx (v17.3.1): github.com/thedotmack/claude-mem
- task-observer README, SKILL.md (v3.14.0): github.com/rebelytics/one-skill-to-rule-them-all
