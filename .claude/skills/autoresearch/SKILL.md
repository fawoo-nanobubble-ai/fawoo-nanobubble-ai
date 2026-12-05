---
name: autoresearch
description: 카파시(karpathy/autoresearch)의 「AI 에이전트 자율 실험 루프」. 파일 하나를 고치고 → 고정 시간 동안 돌리고 → 숫자 지표 하나로 채점해 → 좋아졌으면 남기고 아니면 git 으로 되돌리는 일을 사람이 자는 동안 수십~수백 번 반복한다. 원본(GPU 에서 작은 LLM 학습)과, 채점 가능한 아무 프로젝트에나 거는 범용 모드를 함께 쓴다. "autoresearch", "오토리서치", "자율 실험", "밤새 돌려서 최적화", "실험 루프", "하이퍼파라미터 자동 탐색", "백테스트 파라미터 자동 개선", "카파시 실험" 같은 말이 나오면 쓴다.
---

# autoresearch — 지표 하나를 밤새 자동으로 개선하는 실험 루프

원본: Andrej Karpathy, github.com/karpathy/autoresearch (커밋 228791f, 2026-03-25, MIT). 원본 지시문은 `upstream/program.md`에 그대로 두었다. 이 SKILL.md와 `scripts/`, `examples/`는 이 저장소용으로 새로 쓴 것이다.

## 1. 원본이 하는 일

| 파일 | 역할 | 누가 고치나 |
|---|---|---|
| `prepare.py` | 데이터·토크나이저·평가 함수(`evaluate_bpb`). 채점 기준 | 아무도 안 고침 |
| `train.py` | GPT 모델·옵티마이저(Muon+AdamW)·학습 루프 | **에이전트** |
| `program.md` | 에이전트 행동 규칙(가벼운 "스킬") | **사람** |

- 실험 1회 = 학습 **5분 고정**(`TIME_BUDGET = 300`). 시간당 약 12회, 하룻밤 약 100회.
- 지표 = `val_bpb`(validation bits per byte, 검증 데이터 1바이트당 비트 수). 낮을수록 좋고 어휘 크기와 무관해 구조를 바꿔도 공정하게 비교된다.
- 판정 = 좋아지면 커밋 유지, 같거나 나빠지면 `git reset`. 모든 시도는 `results.tsv`에 남긴다.
- 사람은 파이썬이 아니라 `program.md`(연구 조직의 규칙)를 고친다. 이게 원본의 핵심 주장이다.
- 요구 사양: NVIDIA GPU 1장(H100에서 시험), Python 3.10+, uv. Mac·Windows·AMD는 원본 README의 포크 목록을 본다.

## 2. 이 스킬의 두 모드

| 모드 | 언제 | 준비 |
|---|---|---|
| **A. 원본 LLM 실험** | GPU 머신에서 원본 그대로 돌려 보고 싶을 때(학습·감 익히기용) | `bash scripts/setup_llm.sh` |
| **B. 범용 루프** | 우리 일(백테스트, 공정 데이터 모델 등)에 같은 방식을 걸 때 | `scripts/ar.py init` |

두 모드 모두 `scripts/ar.py`가 커밋·실행·채점·되돌림·기록을 맡는다. 에이전트가 손으로 `git reset`을 치다 실수하는 일을 막고, 채점 파일 변조와 범위 밖 수정을 실행 전에 거부한다.

## 3. 걸기 전에 판정 — 네 개 모두 "예"여야 쓴다

1. **숫자 하나로 자동 채점되나?** 사람 눈, LLM 채점은 안 된다(쉽게 속는다).
2. **1회 실행이 짧고 일정한가?** 몇 초~10분. 시간 예산을 고정해야 시도끼리 비교된다.
3. **채점기와 데이터를 에이전트가 못 건드리게 분리할 수 있나?** 원본의 `prepare.py` 역할. `--protect`로 잠근다.
4. **고칠 범위를 파일 1~2개로 묶을 수 있나?** `--target`으로 지정한다. 범위 밖이 바뀌면 실행 거부.

하나라도 "아니오"면 이 스킬 대신 `grilling`이나 일반 작업으로 간다.

## 4. 화우나노텍 적용 후보

| 후보 | 지표(예) | 판정 | 이유·주의 |
|---|---|---|---|
| 자동매매 전략 파라미터 탐색 | 워크포워드(walk-forward, 구간을 밀어가며 검증) 검증구간 샤프지수, MDD 패널티 포함 | **조건부 적합** | 100번 시도하면 우연히 좋은 조합이 반드시 나온다(다중검정 과최적화). 최종 홀드아웃 구간은 `--protect` 데이터로 잠그고 루프 종료 후 **1회만** 본다. 전략 코드·결과는 이 공개 저장소에 두지 않는다 |
| 공정 데이터 예측 모델(CO₂ 주입량·유량 → pH 등) | 미사용 시험 회차에 대한 MAE(평균절대오차) | **적합(데이터가 있으면)** | 회차 단위로 검증셋을 나눠야 누수가 없다. 원자료는 미공개 시험 데이터이므로 사내 비공개 저장소에서만 돈다 |
| 원본 LLM 실험 | `val_bpb` | 학습용 | GPU 필요. 사업 매출과 직접 연결은 없음. 에이전트 연구 방식 체득용 |
| GEO 문구·페이지 최적화 | 자동 지표 없음 | **부적합** | AI 인용 여부는 며칠~몇 주 뒤에 드러나고 잡음이 크다. LLM 채점으로 대신하면 채점기만 속이는 글이 나온다 |

## 5. 절차 (범용 모드)

### 5-1. 준비 — 사람과 함께 (한 번)

1. 실험용 git 저장소 확인. **이 공개 저장소 안에서 돌리지 않는다**(결과·데이터 커밋 위험). 사내 비공개 저장소나 별도 폴더를 쓴다.
2. 채점기 파일을 만든다: 데이터 로드 + 평가 함수 + 시간 예산 상수. 마지막에 `지표이름: 값` 한 줄을 찍게 한다.
3. 대상 파일(에이전트가 고칠 곳)을 만든다. 연습은 `examples/toy/`를 복사해서 시작한다.
4. 둘 다 커밋한 뒤 init:

```bash
python3 <스킬경로>/scripts/ar.py init --tag dec05 \
  --target train.py --protect prepare.py \
  --cmd "python3 train.py" --metric val_mse --direction min \
  [--extra epochs] [--timeout 600] [--min-delta 0]
```

`autoresearch/dec05` 브랜치가 생기고 `results.tsv`, `run.log`, `.autoresearch.json`은 `.git/info/exclude`로 커밋에서 빠진다.

5. 아무것도 고치지 않고 기준값부터: `python3 ar.py run --desc baseline`
6. 사람에게 기준값과 설정을 보여주고 시작 승인을 받는다.

### 5-2. 루프 — 승인 뒤에는 멈추지 않는다

```
반복:
  1. results.tsv 와 현재 대상 파일을 읽고 가설 하나를 정한다
  2. 대상 파일만 고친다 (직접 git commit 하지 않는다 — ar.py 가 한다)
  3. python3 ar.py run --desc "<무엇을 왜 바꿨나, 한 줄>"
  4. KEEP 이면 그 위에서 다음 시도. DISCARD/CRASH 면 이미 되돌려져 있다
  5. CRASH 가 오타·import 같은 단순 실수면 고쳐서 다시, 아이디어 자체가 틀렸으면 넘어간다
```

- 출력은 `[ar] KEEP/DISCARD/CRASH ...` 한 줄뿐이다. 학습 로그를 대화에 쏟지 않는다. 실패 원인만 `tail -n 50 run.log`로 본다.
- 원본 규칙을 따른다: 한 번 시작하면 "계속할까요?"라고 묻지 않는다. 사람이 멈출 때까지 간다. 아이디어가 떨어지면 코드에 인용된 논문을 다시 읽고, 아깝게 진 시도들을 조합하고, 더 과감한 구조 변경을 시도한다.
- **단순함 기준**(원본 그대로): 0.001 개선에 지저분한 코드 20줄이면 버린다. 코드를 지웠는데 같거나 좋으면 무조건 남긴다.
- 진행 확인: `python3 ar.py status --last 10`

### 5-3. 끝낸 뒤 — 사람에게 보고

- 기준값 → 최고값, keep/discard/crash 개수, 효과가 컸던 변경 3개(커밋 해시와 함께).
- 과최적화 점검: 루프 동안 한 번도 안 본 홀드아웃에서 최종 1회 평가. 이 값이 루프 최고값보다 크게 나쁘면 그대로 보고한다.

## 6. 원본 모드 (GPU)

```bash
bash <스킬경로>/scripts/setup_llm.sh ~/autoresearch-llm   # GPU 확인 → 고정 커밋 clone → uv sync → prepare.py
cd ~/autoresearch-llm && uv run train.py                   # 손으로 1회(약 5분) 확인
python3 <스킬경로>/scripts/ar.py init --tag dec05 --target train.py --protect prepare.py \
  --cmd "uv run train.py" --metric val_bpb --direction min --extra peak_vram_mb --timeout 600
```

그다음 그 폴더에서 Claude Code를 열고 `upstream/program.md`의 실험 규칙 + 위 5-2 루프로 진행한다. 원본 `program.md`가 손으로 하던 커밋·되돌림·기록은 `ar.py`가 대신하므로 둘이 겹치면 `ar.py`를 따른다. 작은 GPU에서는 원본 README의 권장대로 `DEPTH`↓, `WINDOW_PATTERN="L"`, `TOTAL_BATCH_SIZE`↓를 먼저 맞춘다(단 `prepare.py` 값을 바꾸면 init 전에 커밋한다).

## 7. 운영 주의

- **클라우드 세션에는 GPU가 없다.** 원본 모드는 사내 GPU PC나 GPU 클라우드에서 돌린다. Windows PC는 WSL2(윈도우용 리눅스)나 원본 README의 Windows 포크를 쓴다.
- 밤새 돌리려면 권한 확인 창이 루프를 막지 않게 해야 한다. 원본은 "권한 전부 끄기"를 권하지만, 그건 격리된 실험 폴더·머신에서만 한다.
- 비용: 루프 1회마다 에이전트 토큰이 든다. 100회면 100번의 코드 수정·판단이다. 처음엔 `--timeout`과 회차를 작게 잡고 1시간 돌려 본 뒤 늘린다.
- 이 저장소는 공개다. `results.tsv`, 실험 데이터, 전략 코드, 미공개 시험 수치는 커밋하지 않는다(CLAUDE.md 1절).

## 8. 파일

| 경로 | 내용 |
|---|---|
| `scripts/ar.py` | 하네스: `init` / `run` / `status`. 표준 라이브러리만 사용 |
| `scripts/setup_llm.sh` | 원본 GPU 설치(고정 커밋) |
| `examples/toy/` | CPU 5초짜리 연습 문제(합성 데이터, 실제 측정값 아님). 루프 동작 확인용 |
| `upstream/program.md` | 원본 지시문 원문 |
