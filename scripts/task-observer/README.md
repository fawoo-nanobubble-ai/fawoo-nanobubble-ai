# Task Observer 활성화 키트

내 PC에서 명령 두 줄이면 끝난다: 플러그인 설치 → `install.sh` 실행. 블록 붙이기, 훅 등록, 경로 고정은 스크립트가 한다.

| 파일 | 역할 |
|---|---|
| `activation-block.txt` | 활성화 블록 원문(template v3.13.0, 31줄). `[ABSOLUTE PATH]`만 설치 때 채운다 |
| `session-start-hook.sh` | 세션 시작마다 "스킬 켜라 + 열린 관찰 N건 + 마지막 리뷰일"을 주입하는 훅 |
| `install.sh` | 위 둘을 개인 `~/.claude/`에 설치하고 자가 점검 |
| `SOURCE.txt`, `LICENSE` | 원본 출처(CC BY 4.0)와 바꾼 부분 |

## 1. 설치 (PC, 한 번만)

**① Claude Code 안에서 플러그인 설치**

```
/plugin marketplace add rebelytics/one-skill-to-rule-them-all
/plugin install task-observer@one-skill-to-rule-them-all
```

**② 터미널에서 설치 스크립트 실행** (Windows는 Git Bash, 이 저장소 폴더에서)

```bash
bash scripts/task-observer/install.sh
```

- 관찰 기록 폴더 기본값은 `~/claude-observer` (Windows면 `C:/Users/<사용자명>/claude-observer`). 다른 곳을 쓰려면 경로를 인자로 준다: `bash scripts/task-observer/install.sh "C:/Users/<사용자명>/obs"`
- 스크립트가 거부하는 위치: Google Drive·OneDrive·Dropbox·`FAWOO_ARCHIVE` 같은 동기화 폴더, `~/.claude`나 skills 폴더 안, git 저장소 안(이 공개 저장소 포함).

**③ 확인 (설치한 세션으로는 확인이 안 된다)**

1. Claude Code를 완전히 끄고 다시 연다.
2. 스킬 이름을 꺼내지 말고 평범한 일로 시작한다. 예: "이 폴더 파일 목록 보여줘"
3. `~/claude-observer/skill-observations/session-starts.log`에 오늘 날짜 줄이 생기면 활성화 완료다.

며칠 써도 `skill-observations/observation-log/` 폴더가 안 생기거나 `checkpoints.log` 마지막 날짜가 멈춰 있으면 활성화가 안 된 것이다. 훅부터 확인한다.

## 2. 설치하면 바뀌는 것

| 위치 | 변경 | 되돌리기 |
|---|---|---|
| `~/.claude/CLAUDE.md` | 끝에 활성화 블록 31줄 추가. 이미 있으면 손대지 않음 | `CLAUDE.md.bak-task-observer-<시각>` 복원 |
| `~/.claude/hooks/task-observer-session-start.sh` | 새 파일 | 삭제 |
| `~/.claude/settings.json` | `hooks.SessionStart`에 한 줄 추가(기존 훅 유지, 다시 돌려도 중복 안 됨) | `settings.json.bak-task-observer-<시각>` 복원 |
| 관찰 기록 폴더 | 빈 폴더 생성. 내용은 첫 세션에서 스킬이 만든다 | 삭제 |

이 저장소의 `CLAUDE.md`는 건드리지 않는다. 블록을 저장소에 넣으면 클라우드 세션까지 매번 켜지는데, 클라우드는 기록이 남지 않고 저장소는 공개라서다.

## 3. 활성화 블록 뜻풀이

블록은 **영어 원문 그대로** 둔다. 스킬이 업그레이드 때 첫 줄 표시(`template of v3.13.0`)와 문단을 원문과 비교해서 낡은 블록을 찾아내기 때문에, 번역하면 그 점검이 깨진다.

| 문단 | 뜻 |
|---|---|
| 첫 줄 | 템플릿 버전 표시. 업그레이드 점검용이라 지우지 않는다 |
| 1문단 | 세션의 첫 도구 호출 전, 컨텍스트 압축(compaction, 긴 대화를 요약해 줄이는 것) 뒤 첫 턴, 계획을 쓰기 전에 스킬을 불러 "세션 시작 절차"를 돌린다. 첫 호출은 ① 관찰 폴더 `ls` ② 스킬 로드 ③ 스킬별 조회를 한 번에 묶는다. 스킬을 못 찾으면 첫 답변에서 바로 말한다 |
| 2문단 | 작업 하나가 끝날 때마다 이번 세션의 관찰 기록을 보고 `checkpoints.log`에 한 줄 요약을 남긴다. "기록 없음"이면 내가 고쳐 준 것마다 왜 관찰감이 아닌지 한 줄씩 적는다. 스킬이 실제로 돌았는지 확인하는 장치다 |
| 3문단 | 관찰 기록 폴더(설치 때 고정한 절대경로). 모든 경로는 여기서만 파생하고 현재 작업 폴더에서 계산하지 않는다. 서브에이전트(하위 작업용 Claude)는 절차를 돌리지 않고 결과만 보고한다 |

## 4. 비용과 주의

- 세션마다 스킬 본문 약 1만 토큰 + 블록 + 시작 점검 출력이 든다(원저자 README 추정). 열린 관찰이 쌓이면 점검 출력이 길어지므로 주간 리뷰로 정리한다.
- `claude -p`로 돌리는 스크립트나 예약 작업이 있으면 그 실행도 이 블록을 읽는다. 파일 쓰기 권한이 없거나 승인할 사람이 없으면 첫 단계에서 멈춘다. 그런 작업이 있으면 블록을 `~/.claude/CLAUDE.md` 대신 작업 폴더 상위의 `CLAUDE.md`로 옮긴다(원문 environments.md "Before writing a user-scope block").
- 선택 설정 줄(`[PROJECTS ROOT]` 등 4개)은 넣지 않았다. 필요하면 원문 environments.md "Configuration lines beside the block"을 보고 블록 바로 뒤에 추가한다.
- 훅은 `bash` 전체 경로로 등록한다. Windows에서 그냥 `bash`라고 쓰면 WSL이나 Microsoft Store 쪽으로 잘못 잡혀 훅이 조용히 죽는다.
- 플러그인을 업데이트해서 스킬 폴더 경로(버전 번호 포함)가 바뀌어도 훅이 새 위치를 찾아간다.

## 5. 검증 기록 (2026-12-09, Linux 컨테이너, 가짜 홈 폴더)

| 점검 | 결과 |
|---|---|
| 기존 CLAUDE.md·settings.json(다른 훅 있음)에 설치 | 블록 추가, 기존 훅 유지, 훅 JSON 정상 |
| 두 번 실행 | 블록 1개, 훅 1개 그대로 |
| node 없이(python으로) 등록 | 정상 |
| 공백 든 경로(`my obs`) | 블록·훅·JSON 모두 정상 |
| 플러그인 버전 폴더 변경(3.14.0→3.15.0) | 훅이 새 경로를 찾음 |
| 열린 관찰 1건·처리 1건 | "1 open observations ... Offer the review" |
| 스킬 없음 | "NOT INSTALLED" 안내 |
| git 저장소 안, Google Drive 경로 | 폴더를 만들기 전에 거부 |
| 설치된 블록 vs 원문 | 경로 줄 외 동일 |

Windows Git Bash에서는 아직 돌려 보지 않았다. 첫 실행 결과가 이상하면 출력 전체를 붙여 달라.
