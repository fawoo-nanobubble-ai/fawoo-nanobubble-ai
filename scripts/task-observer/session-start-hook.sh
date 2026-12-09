#!/bin/bash
# task-observer SessionStart hook (Claude Code).
# 원본: rebelytics/one-skill-to-rule-them-all, skills/task-observer/references/environments.md
#       "A session-start hook" (CC BY 4.0, Eoghan Henn and contributors). 아래 두 군데를 바꿨다.
#   1) OBS_WORKSPACE / OBS_SKILL_DIR 을 install.sh 가 이 파일에 직접 적어 넣는다.
#   2) 플러그인 업데이트로 스킬 폴더(버전별 캐시 경로)가 바뀌어도 찾아가도록 대체 탐색을 넣었다.
OBS_WORKSPACE_PIN=__OBS_WORKSPACE_Q__
OBS_SKILL_DIR_PIN=__OBS_SKILL_DIR_Q__
OBS_WORKSPACE="${OBS_WORKSPACE:-$OBS_WORKSPACE_PIN}"
OBS_SKILL_DIR="${OBS_SKILL_DIR:-$OBS_SKILL_DIR_PIN}"
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

if [ ! -f "$OBS_SKILL_DIR/SKILL.md" ]; then
  if [ -f "$CLAUDE_HOME/skills/task-observer/SKILL.md" ]; then
    OBS_SKILL_DIR="$CLAUDE_HOME/skills/task-observer"
  else   # 가장 최근에 받은 플러그인 사본 (GNU find, 안 되면 첫 번째)
    c=$(find "$CLAUDE_HOME/plugins" -path '*/skills/task-observer/SKILL.md' -printf '%T@ %h\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-)
    [ -n "$c" ] || c=$(find "$CLAUDE_HOME/plugins" -path '*/skills/task-observer/SKILL.md' 2>/dev/null | head -n 1 | sed 's#/SKILL.md$##')
    [ -n "$c" ] && OBS_SKILL_DIR="$c"
  fi
fi

d="$OBS_WORKSPACE/skill-observations"      # the pinned absolute path
s="$OBS_SKILL_DIR"                          # the installed task-observer directory
if [ ! -f "$s/SKILL.md" ] || [ ! -f "$s/scripts/new-observation.sh" ]; then   # the payload, not the workspace
  msg="task-observer is NOT INSTALLED at $s (SKILL.md or scripts/ missing): tell the user in your first reply and offer to install it from the repository. Do not invoke it and do not offer a review."
  msg=$(printf '%s' "$msg" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr -d '\000-\037')
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$msg"; exit 0
fi
open=$(find "$d/observation-log" -maxdepth 1 -name '*.md' ! -empty -exec awk '
  function out() { print (st ~ /^(actioned|declined|superseded|parked)$/ ? "x" : "o") }
  FNR==1 { if (NR>1) out(); st=""; fm=0; sub(/^\357\273\277/, "") }
  { sub(/\r$/, "") }
  /^---[[:space:]]*$/ { fm++; next }
  fm==1 && /^status:/ { st=$2; gsub(/["\047]/, "", st) }
  END { if (NR>0) out() }' {} + 2>/dev/null | grep -c o)   # the review's open set: statusless counted, CRLF read; never a status grep
last=$(tr -d '\r' 2>/dev/null < "$d/last-review-date.txt"); last=${last:-never}   # a CRLF file must not carry \r into the JSON
msg="Make the first tool call of this session one batched call that lists the task-observer workspace ($OBS_WORKSPACE), invokes the task-observer skill and runs bash \"$s/scripts/skill-load.sh\" \"$OBS_WORKSPACE\" task-observer; then run its Session Start Protocol. Observation files are created only by scripts/new-observation.sh in the skill directory, never by copying a header."
msg="$msg $open open observations in $d; last review: $last."   # always, zero included: a mispinned path reads 0 too
if [ "$open" -gt 0 ]; then
  cutoff=$(date -d '7 days ago' +%F 2>/dev/null || date -v-7d +%F)   # GNU, then BSD/macOS
  case "$last" in
    (never) msg="$msg Offer the review." ;;
    (*) [ "$(printf '%s\n%s\n' "$last" "$cutoff" | sort | head -1)" = "$last" ] && msg="$msg Offer the review." ;;
  esac
fi
msg=$(printf '%s' "$msg" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr -d '\000-\037')   # JSON string: escape \ and ", drop control characters
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$msg"
