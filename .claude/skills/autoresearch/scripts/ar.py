#!/usr/bin/env python3
"""autoresearch 실험 루프 하네스 (표준 라이브러리만 사용).

karpathy/autoresearch 의 program.md 루프를 아무 프로젝트에나 걸 수 있게 일반화했다.
  수정 → 커밋 → 고정 시간 실행 → 지표 1개 추출 → 개선이면 유지, 아니면 git 되돌림 → results.tsv 기록

에이전트가 손으로 하던 git reset·기록·시간 초과 처리를 이 스크립트가 맡는다.
채점 파일(protect)이 바뀌었거나, 대상 파일(target) 밖을 고쳤으면 실행을 거부한다.

사용:
  ar.py init --tag dec05 --target train.py --protect prepare.py \
             --cmd "uv run train.py" --metric val_bpb --direction min \
             [--extra peak_vram_mb] [--timeout 600] [--min-delta 0]
  ar.py run --desc "LR 0.04 -> 0.06"
  ar.py status
"""
import argparse
import hashlib
import json
import math
import os
import re
import signal
import subprocess
import sys
import time

CONFIG = ".autoresearch.json"
RESULTS = "results.tsv"
RUNLOG = "run.log"
EXCLUDES = [CONFIG, RESULTS, RUNLOG]
GIT_EXCLUDES = EXCLUDES + ["__pycache__/", "*.pyc"]  # 실행 부산물이 '대상 밖 변경'으로 잡히지 않게


def die(msg, code=2):
    print(f"[ar] 중단: {msg}", file=sys.stderr)
    sys.exit(code)


def git(*args, check=True):
    p = subprocess.run(["git", *args], capture_output=True, text=True)
    if check and p.returncode != 0:
        die(f"git {' '.join(args)} 실패: {p.stderr.strip()}")
    return p.stdout.strip()


def repo_root():
    p = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True)
    if p.returncode != 0:
        die("git 저장소 안에서 실행해야 한다.")
    return p.stdout.strip()


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_cfg():
    if not os.path.exists(CONFIG):
        die(f"{CONFIG} 없음. 먼저 'ar.py init' 을 실행한다.")
    with open(CONFIG, encoding="utf-8") as f:
        return json.load(f)


def changed_paths():
    """작업 트리에서 바뀐(추적·미추적 포함) 경로. 제외 목록은 git 이 이미 걸러낸다."""
    p = subprocess.run(["git", "status", "--porcelain=v1", "-z", "--untracked-files=all"],
                       capture_output=True, text=True)
    if p.returncode != 0:
        die(f"git status 실패: {p.stderr.strip()}")
    parts = p.stdout.split("\0")
    paths, i = [], 0
    while i < len(parts):
        entry = parts[i]
        i += 1
        if len(entry) < 4:
            continue
        code, path = entry[:2], entry[3:]
        paths.append(path)
        if code[0] in "RC":  # 이름 바꾸기·복사: 다음 칸이 원래 경로
            paths.append(parts[i])
            i += 1
    return paths


def read_rows():
    if not os.path.exists(RESULTS):
        return [], []
    with open(RESULTS, encoding="utf-8") as f:
        lines = [l.rstrip("\n") for l in f if l.strip()]
    header = lines[0].split("\t")
    return header, [dict(zip(header, l.split("\t"))) for l in lines[1:]]


def best_keep(cfg, rows):
    vals = [float(r[cfg["metric"]]) for r in rows if r["status"] == "keep"]
    if not vals:
        return None
    return min(vals) if cfg["direction"] == "min" else max(vals)


def extract(name, text):
    pat = re.compile(rf"^\s*{re.escape(name)}\s*[:=]\s*([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?|[-+]?(?:nan|inf))\s*$", re.M | re.I)
    found = pat.findall(text)
    return float(found[-1]) if found else None


def cmd_init(a):
    root = repo_root()
    os.chdir(root)
    if os.path.exists(CONFIG):
        die(f"{CONFIG} 가 이미 있다. 새 실험이면 지우고 다시 init 한다.")
    for p in a.target + a.protect:
        if not os.path.isfile(p):
            die(f"파일 없음: {p}")
    dirty = [p for p in changed_paths() if p not in EXCLUDES]
    if dirty:
        die(f"작업 트리가 깨끗하지 않다(먼저 커밋/정리): {dirty}")
    branch = f"autoresearch/{a.tag}"
    if git("branch", "--list", branch):
        die(f"브랜치 {branch} 가 이미 있다. 다른 tag 를 쓴다.")

    # 실험 산출물은 커밋되지 않게 .git/info/exclude 에 넣는다(추적 파일은 건드리지 않음).
    excl = os.path.join(git("rev-parse", "--git-dir"), "info", "exclude")
    os.makedirs(os.path.dirname(excl), exist_ok=True)
    existing = open(excl, encoding="utf-8").read().splitlines() if os.path.exists(excl) else []
    with open(excl, "a", encoding="utf-8") as f:
        for e in GIT_EXCLUDES:
            if e not in existing:
                f.write(e + "\n")

    git("checkout", "-b", branch)
    cfg = {
        "tag": a.tag,
        "branch": branch,
        "targets": a.target,
        "protect": {p: sha256(p) for p in a.protect},
        "cmd": a.cmd,
        "metric": a.metric,
        "direction": a.direction,
        "extra": a.extra,
        "timeout": a.timeout,
        "min_delta": a.min_delta,
        "created": time.strftime("%Y-%m-%d %H:%M:%S"),
    }
    with open(CONFIG, "w", encoding="utf-8") as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)
    with open(RESULTS, "w", encoding="utf-8") as f:
        f.write("\t".join(["commit", a.metric, *a.extra, "seconds", "status", "description"]) + "\n")
    print(f"[ar] init 완료: 브랜치 {branch}, 지표 {a.metric}({a.direction}), 대상 {a.target}, 보호 {a.protect}")
    print("[ar] 다음: 아무것도 고치지 말고 'ar.py run --desc baseline' 으로 기준값을 잡는다.")


def run_cmd(cmd, timeout):
    t0 = time.time()
    with open(RUNLOG, "w", encoding="utf-8") as log:
        proc = subprocess.Popen(cmd, shell=True, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            rc = proc.wait(timeout=timeout)
            timed_out = False
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()
            rc, timed_out = -9, True
    return rc, timed_out, time.time() - t0


def cmd_run(a):
    os.chdir(repo_root())
    cfg = load_cfg()
    if git("rev-parse", "--abbrev-ref", "HEAD") != cfg["branch"]:
        die(f"현재 브랜치가 {cfg['branch']} 가 아니다.")

    # 1) 채점기 보호: 보호 파일이 한 바이트라도 바뀌면 거부
    for p, h in cfg["protect"].items():
        if not os.path.isfile(p) or sha256(p) != h:
            die(f"보호 파일 {p} 가 바뀌었다. 채점 기준을 건드린 실험은 무효다. 'git checkout -- {p}' 로 되돌린다.")

    # 2) 수정 범위: 대상 파일 밖의 변경은 거부
    changed = changed_paths()
    outside = [p for p in changed if p not in cfg["targets"]]
    if outside:
        die(f"대상 파일 밖이 바뀌었다: {outside}. 대상: {cfg['targets']}")

    header, rows = read_rows()
    prev = git("rev-parse", "HEAD")
    committed = False
    if changed:
        git("add", "--", *changed)
        git("commit", "-q", "-m", f"autoresearch: {a.desc}")
        committed = True
    elif rows:
        die("바뀐 것이 없다. 같은 코드를 다시 돌리지 않는다(재현성 확인이 목적이면 --desc 에 rerun 을 쓰고 대상 파일을 고쳐서 돌린다).")
    commit = git("rev-parse", "--short=7", "HEAD")

    # 3) 실행
    rc, timed_out, secs = run_cmd(cfg["cmd"], cfg["timeout"])
    text = open(RUNLOG, encoding="utf-8", errors="replace").read()
    val = extract(cfg["metric"], text)
    extras = [extract(e, text) for e in cfg["extra"]]

    # 4) 판정
    best = best_keep(cfg, rows)
    if timed_out or rc != 0 or val is None or not math.isfinite(val):
        status = "crash"
        why = ("시간 초과" if timed_out else f"종료코드 {rc}" if rc != 0
               else "지표 없음" if val is None else f"지표 비정상({val})")
    elif best is None:
        status, why = "keep", "기준값"
    else:
        d = cfg["min_delta"]
        better = val < best - d if cfg["direction"] == "min" else val > best + d
        status = "keep" if better else "discard"
        why = f"최고 {best:.6f} 대비 {val - best:+.6f}"

    if status != "keep" and committed:
        git("reset", "-q", "--hard", prev)  # 실패한 시도는 브랜치에서 지운다(results.tsv 에는 남김)

    fmt = lambda x: "0.000000" if x is None or not math.isfinite(x) else f"{x:.6f}"
    fmtx = lambda x: "0" if x is None or not math.isfinite(x) else f"{x:g}"
    desc = a.desc.replace("\t", " ").replace("\n", " ")
    with open(RESULTS, "a", encoding="utf-8") as f:
        f.write("\t".join([commit, fmt(val), *[fmtx(x) for x in extras], f"{secs:.1f}", status, desc]) + "\n")

    print(f"[ar] {status.upper()} {commit} {cfg['metric']}={fmt(val)} ({why}, {secs:.0f}s) — {desc}")
    if status == "crash":
        print(f"[ar] 로그 끝부분 확인: tail -n 50 {RUNLOG}")


def cmd_status(a):
    os.chdir(repo_root())
    cfg = load_cfg()
    header, rows = read_rows()
    counts = {s: sum(r["status"] == s for r in rows) for s in ("keep", "discard", "crash")}
    best = best_keep(cfg, rows)
    base = next((float(r[cfg["metric"]]) for r in rows if r["status"] == "keep"), None)
    print(f"[ar] {cfg['branch']} | 실험 {len(rows)}건 keep {counts['keep']} / discard {counts['discard']} / crash {counts['crash']}")
    if best is not None:
        print(f"[ar] 기준 {base:.6f} → 최고 {best:.6f} ({cfg['metric']}, {cfg['direction']})")
    for r in rows[-(a.last or len(rows)):]:
        print("  " + "\t".join(r[h] for h in header))


def main():
    ap = argparse.ArgumentParser(description="autoresearch 실험 루프 하네스")
    sub = ap.add_subparsers(dest="cmd", required=True)
    i = sub.add_parser("init")
    i.add_argument("--tag", required=True)
    i.add_argument("--target", action="append", required=True, help="에이전트가 고쳐도 되는 파일(여러 번 지정 가능)")
    i.add_argument("--protect", action="append", default=[], help="절대 바뀌면 안 되는 채점·데이터 파일")
    i.add_argument("--cmd", required=True, help="실험 1회 실행 명령")
    i.add_argument("--metric", required=True, help="로그에서 'name: 값' 으로 찾을 지표 이름")
    i.add_argument("--direction", choices=["min", "max"], required=True)
    i.add_argument("--extra", action="append", default=[], help="함께 기록할 보조 지표")
    i.add_argument("--timeout", type=int, default=600, help="초. 넘으면 강제 종료 후 crash")
    i.add_argument("--min-delta", type=float, default=0.0, help="이만큼 넘게 좋아져야 keep")
    i.set_defaults(fn=cmd_init)
    r = sub.add_parser("run")
    r.add_argument("--desc", required=True, help="이번 시도 한 줄 설명")
    r.set_defaults(fn=cmd_run)
    s = sub.add_parser("status")
    s.add_argument("--last", type=int, default=0)
    s.set_defaults(fn=cmd_status)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
