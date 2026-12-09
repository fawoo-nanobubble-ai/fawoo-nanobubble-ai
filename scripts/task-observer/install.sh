#!/bin/bash
# task-observer 활성화 설치 (내 PC 전용: Windows는 Git Bash, macOS/Linux는 터미널).
#
#   bash scripts/task-observer/install.sh [관찰 기록 폴더]
#
# 하는 일
#   1) 관찰 기록 폴더를 하나로 고정한다(기본: ~/claude-observer).
#   2) 활성화 블록(원문 그대로)을 개인 ~/.claude/CLAUDE.md 끝에 붙인다. 이미 있으면 건드리지 않는다.
#   3) SessionStart 훅을 ~/.claude/hooks/ 에 깔고 ~/.claude/settings.json 에 등록한다.
#   4) 훅을 한 번 돌려 JSON 출력이 맞는지 확인한다.
# 고친 파일은 먼저 *.bak-task-observer-<시각> 으로 백업한다. 저장소 CLAUDE.md 는 건드리지 않는다.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
stamp="$(date +%Y%m%d%H%M%S)"
say() { printf '%s\n' "$*"; }
die() { printf '중단: %s\n' "$*" >&2; exit 1; }

# Windows(Git Bash)에서는 C:/Users/... 형태로 고정해야 PowerShell·cmd·Git Bash가 모두 읽는다.
abs_path() {
  mkdir -p "$1"
  if command -v cygpath >/dev/null 2>&1; then cygpath -m "$(cd "$1" && pwd -P)"; else (cd "$1" && pwd -P); fi
}
native() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s' "$1"; fi; }
squote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# ---------- 1. 관찰 기록 폴더 ----------
ws_in="${1:-$HOME/claude-observer}"
case "$ws_in" in
  *"Google Drive"*|*GoogleDrive*|*OneDrive*|*Dropbox*|*FAWOO_ARCHIVE*)
    die "동기화 폴더($ws_in)는 안 됩니다. 관찰 폴더는 나만 쓸 수 있는 로컬 폴더여야 합니다(원문: 동기화 폴더는 쓰는 사람 모두를 신뢰하게 됨)." ;;
  *"/.claude"|*"/.claude/"*|*"/skills"|*"/skills/"*)
    die "~/.claude 나 skills 폴더 안은 안 됩니다($ws_in). 헤드리스 실행이 거부하거나 스킬로 오인됩니다." ;;
esac
probe="$ws_in"; while [ ! -d "$probe" ]; do probe="$(dirname "$probe")"; done   # 폴더를 만들기 전에 검사
if git -C "$probe" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  die "git 저장소 안입니다($ws_in). 공개 저장소에 관찰 기록이 올라갈 수 있습니다. 저장소 밖 폴더를 지정하세요."
fi
WS="$(abs_path "$ws_in")"
say "관찰 기록 폴더: $WS"

# ---------- 2. 스킬 위치 ----------
SKILL=""
if [ -f "$CLAUDE_HOME/skills/task-observer/SKILL.md" ]; then
  SKILL="$CLAUDE_HOME/skills/task-observer"
else
  SKILL=$(find "$CLAUDE_HOME/plugins" -path '*/skills/task-observer/SKILL.md' -printf '%T@ %h\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2- || true)
  [ -n "$SKILL" ] || SKILL=$(find "$CLAUDE_HOME/plugins" -path '*/skills/task-observer/SKILL.md' 2>/dev/null | head -n 1 | sed 's#/SKILL.md$##' || true)
fi
[ -n "$SKILL" ] && [ -f "$SKILL/scripts/new-observation.sh" ] || die "task-observer 스킬을 못 찾았습니다. Claude Code에서 먼저 실행하세요:
  /plugin marketplace add rebelytics/one-skill-to-rule-them-all
  /plugin install task-observer@one-skill-to-rule-them-all"
SKILL="$(native "$SKILL")"
say "스킬 위치:       $SKILL ($(grep -m1 'version:' "$SKILL/SKILL.md" | tr -d ' "' ))"

# ---------- 3. 활성화 블록 → ~/.claude/CLAUDE.md ----------
mkdir -p "$CLAUDE_HOME"
CMD_MD="$CLAUDE_HOME/CLAUDE.md"
if [ -f "$CMD_MD" ] && grep -q '(task-observer activation block' "$CMD_MD"; then
  have=$(grep -A1 'The task-observer workspace for this project is:' "$CMD_MD" | tail -n 1 | sed 's/^ *//' | tr -d '\r')
  say "활성화 블록:     이미 있음 (고정 경로: $have) → 건드리지 않음"
  [ "$have" = "$WS" ] || say "  주의: 블록의 경로와 이번 폴더가 다릅니다. 하나로 맞추지 않으면 기록이 둘로 갈라집니다."
else
  [ -f "$CMD_MD" ] && cp "$CMD_MD" "$CMD_MD.bak-task-observer-$stamp"
  { [ -s "$CMD_MD" ] && printf '\n'
    WS="$WS" awk '{ i = index($0, "[ABSOLUTE PATH]"); if (i) $0 = substr($0, 1, i-1) ENVIRON["WS"] substr($0, i+15); print }' "$here/activation-block.txt"
  } >> "$CMD_MD"
  say "활성화 블록:     $(native "$CMD_MD") 끝에 추가"
fi

# ---------- 4. SessionStart 훅 ----------
mkdir -p "$CLAUDE_HOME/hooks"
HOOK="$CLAUDE_HOME/hooks/task-observer-session-start.sh"
WSQ="$(squote "$WS")" SKQ="$(squote "$SKILL")" awk '
  { i = index($0, "__OBS_WORKSPACE_Q__"); if (i) $0 = substr($0, 1, i-1) ENVIRON["WSQ"] substr($0, i+19)
    i = index($0, "__OBS_SKILL_DIR_Q__"); if (i) $0 = substr($0, 1, i-1) ENVIRON["SKQ"] substr($0, i+19)
    print }' "$here/session-start-hook.sh" > "$HOOK"
BASH_BIN="$(native "$(command -v bash)")"       # 전체 경로: Windows에서 WSL bash로 새는 것을 막는다
HOOK_CMD="\"$BASH_BIN\" \"$(native "$HOOK")\""   # 실행 권한이 날아가도 돌도록 인터프리터로 등록
say "훅 스크립트:     $(native "$HOOK")"

SETTINGS="$CLAUDE_HOME/settings.json"
[ -f "$SETTINGS" ] && cp "$SETTINGS" "$SETTINGS.bak-task-observer-$stamp"
MERGE_JS='
const fs=require("fs"),[p,cmd]=process.argv.slice(-2);
let s={};try{const t=fs.readFileSync(p,"utf8").replace(/^\uFEFF/,"");if(t.trim())s=JSON.parse(t)}catch(e){if(e.code!=="ENOENT")throw e}
s.hooks=s.hooks||{};const a=(s.hooks.SessionStart||[]).filter(g=>!(g.hooks||[]).some(h=>String(h.command||"").includes("task-observer-session-start")));
a.push({hooks:[{type:"command",command:cmd}]});s.hooks.SessionStart=a;fs.writeFileSync(p,JSON.stringify(s,null,2)+"\n");'
MERGE_PY='
import json,sys,io
p,cmd=sys.argv[-2:]
try: s=json.loads(io.open(p,encoding="utf-8-sig").read() or "{}")
except FileNotFoundError: s={}
a=[g for g in s.setdefault("hooks",{}).get("SessionStart",[]) if not any("task-observer-session-start" in str(h.get("command","")) for h in g.get("hooks",[]))]
a.append({"hooks":[{"type":"command","command":cmd}]}); s["hooks"]["SessionStart"]=a
io.open(p,"w",encoding="utf-8").write(json.dumps(s,indent=2,ensure_ascii=False)+"\n")'
JSRUN=""
if command -v node >/dev/null 2>&1; then JSRUN=node
else for py in python3 python py; do p=$(command -v $py 2>/dev/null || true)
  if [ -n "$p" ] && [[ "$p" != *WindowsApps* ]] && "$p" -c 'import json' >/dev/null 2>&1; then JSRUN="$p"; break; fi; done
fi
case "$JSRUN" in
  node) node -e "$MERGE_JS" "$(native "$SETTINGS")" "$HOOK_CMD" ;;
  "")   say "settings.json:   node·python이 없어 자동 등록 못 함. 아래를 ~/.claude/settings.json 의 hooks 에 직접 넣으세요:"
        say "  \"SessionStart\": [ { \"hooks\": [ { \"type\": \"command\", \"command\": $(printf '%s' "$HOOK_CMD" | sed 's/\\/\\\\/g; s/"/\\"/g; s/^/"/; s/$/"/') } ] } ]" ;;
  *)    "$JSRUN" -c "$MERGE_PY" "$(native "$SETTINGS")" "$HOOK_CMD" ;;
esac
[ -n "$JSRUN" ] && say "settings.json:   SessionStart 훅 등록 ($HOOK_CMD)"

# ---------- 5. 훅 자가 점검 ----------
out="$("$BASH_BIN" "$HOOK")"
if [ -n "$JSRUN" ]; then
  if [ "$JSRUN" = node ]; then chk=$(printf '%s' "$out" | node -e 'let d="";process.stdin.on("data",c=>d+=c).on("end",()=>console.log(JSON.parse(d).hookSpecificOutput.additionalContext))')
  else chk=$(printf '%s' "$out" | "$JSRUN" -c 'import json,sys;print(json.load(sys.stdin)["hookSpecificOutput"]["additionalContext"])'); fi
  say "훅 출력 점검:    JSON 정상"
  say "  → ${chk:0:220}..."
  case "$chk" in *"NOT INSTALLED"*) die "훅이 스킬을 못 찾습니다. 위 메시지를 확인하세요." ;; esac
else
  say "훅 출력:         $out"
fi

cat <<EOF

설치 끝. 아직 "활성화 미검증" 상태입니다(설치한 세션은 활성화를 증명하지 못함).
  1) Claude Code를 완전히 끄고 새로 연다.
  2) 스킬 이름을 말하지 말고 평범한 작업으로 시작한다(예: "이 폴더 파일 목록 보여줘").
  3) 아래 파일에 오늘 날짜의 session-start 줄이 생겼는지 본다.
     $WS/skill-observations/session-starts.log
     $WS/skill-observations/checkpoints.log
되돌리기: 백업 파일(*.bak-task-observer-$stamp)을 원래 이름으로 복사하고 hooks/task-observer-session-start.sh 를 지운다.
claude -p 스크립트나 예약 작업이 있으면, 그 실행도 이 블록을 읽고 승인 대기에 멈출 수 있다(README 참고).
EOF
