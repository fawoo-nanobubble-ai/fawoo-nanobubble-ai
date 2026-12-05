#!/usr/bin/env bash
# 원본 autoresearch(LLM 사전학습 실험)를 NVIDIA GPU 머신에 설치한다.
# 사용: bash setup_llm.sh [설치 폴더, 기본 ~/autoresearch-llm]
# 필요: NVIDIA GPU 1장(원본은 H100에서 시험), Python 3.10+, uv, git, 인터넷(HuggingFace 데이터 다운로드)
set -euo pipefail

PIN=228791fb499afffb54b46200aca536f79142f117   # SOURCE.txt 와 같은 커밋
DIR="${1:-$HOME/autoresearch-llm}"

if ! command -v nvidia-smi >/dev/null 2>&1; then
  echo "[setup] NVIDIA GPU 가 없다(nvidia-smi 없음). 원본은 GPU 전용이다."
  echo "[setup] Mac/Windows/AMD 는 원본 README 'Notable forks' 의 포크를 쓰거나, 범용 모드(ar.py)만 쓴다."
  exit 1
fi
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader

if ! command -v uv >/dev/null 2>&1; then
  echo "[setup] uv 가 없다. 설치: curl -LsSf https://astral.sh/uv/install.sh | sh  (설치 후 셸을 다시 연다)"
  exit 1
fi

if [ ! -d "$DIR/.git" ]; then
  git clone https://github.com/karpathy/autoresearch.git "$DIR"
fi
cd "$DIR"
git checkout -q "$PIN"
git checkout -q -B master   # program.md 가 'master 에서 브랜치'를 전제로 한다

uv sync                      # torch 2.9.1 (CUDA 12.8) 포함
uv run prepare.py            # 데이터 샤드 다운로드 + BPE 토크나이저 학습 (~/.cache/autoresearch)

AR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ar.py"
cat <<NEXT

[setup] 설치 끝: $DIR
다음 단계
  1) 손으로 1회 확인(약 5분):  cd $DIR && uv run train.py
  2) 실험 브랜치 시작:
     python3 $AR init --tag \$(date +%b%d | tr A-Z a-z) --target train.py --protect prepare.py \\
       --cmd "uv run train.py" --metric val_bpb --direction min --extra peak_vram_mb --timeout 600
  3) Claude Code 를 $DIR 에서 열고: "autoresearch 스킬로 루프 시작해"
NEXT
