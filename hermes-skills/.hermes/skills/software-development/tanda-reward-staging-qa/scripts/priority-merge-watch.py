#!/usr/bin/env python3
"""Right of way for ONE develop PR (wrong-money / urgent fix):
  priority-merge-watch.py <pr> <card worktree> [window_min=90]

- Every #<pr> head that contains origin/develop gets its isolated DB job AT ONCE (beside Juno's review, not after),
  started through eng-loop's own bg() + job names, so eng-loop reads and posts the result as usual.
- DB job RED with typegen-fresh as the ONLY failed step, 'is not ready: unhealthy' in typegen-fresh.log and no
  migration ERROR in start.log = server, not PR: move the records to jobs/infra-evidence/ and rerun (max 2 per head).
- From Juno's SHIP at the head (eng-loop explain): a merge-only HERMES HOLD thread on every other open develop PR
  (skips HOLD:-titled PRs). Build/review/SHIP on them go on.
- Release every hold when <pr> is MERGED/CLOSED or the window after the SHIP ends; then exit.
Run: terminal background=true, notify=true, persist_on_release=true; pipe through `tee -a` a state log.
Prints only on a change. State: ~/.hermes/state/priority-<pr>.json
"""
import importlib.util, json, re, subprocess, sys, time
from pathlib import Path

PR, WS = int(sys.argv[1]), sys.argv[2]
WINDOW = int(sys.argv[3] if len(sys.argv) > 3 else 90) * 60
REPO = "omarahm3/tanda"
SCRIPTS = Path("/home/mrg/.hermes/scripts")
STATE = Path(f"/home/mrg/.hermes/state/priority-{PR}.json")
TAG = f"HERMES HOLD: merge order, #{PR} first."
spec = importlib.util.spec_from_file_location("el", SCRIPTS / "eng-loop.py")
el = importlib.util.module_from_spec(spec); spec.loader.exec_module(el)
J = el.JOBS


def log(m): print(time.strftime("%H:%M:%S"), m, flush=True)
def sh(*a): return subprocess.run(a, capture_output=True, text=True, cwd="/home/mrg/projects/tanda-develop")
def gh_json(*a):
    r = sh("gh", *a)
    if r.returncode: raise RuntimeError(r.stderr.strip()[:300])
    return json.loads(r.stdout)


def db_busy():
    return any(not (J / (o.stem + ".rc")).exists() for o in J.glob("db-*.out")) or \
        subprocess.run(["pgrep", "-f", "tanda-ci-db-isolated.sh /"], capture_output=True).returncode == 0


def start_db(head):  # same command string as eng-loop start_db_job()
    dj = f"db-{PR}-{head[:8]}"
    el.bg(dj, f"bash {SCRIPTS}/tanda-ci-db-isolated.sh {WS} {head} > {J}/{dj}.launch 2>&1; "
              f"F=$(grep -o 'full output: [^ ]*' {J}/{dj}.launch | cut -d' ' -f3); F=${{F:-{J}/{dj}.launch}}; "
              f"for i in $(seq 1 120); do grep -q 'DB JOB:' \"$F\" && break; sleep 20; done; tail -6 \"$F\"; "
              f"grep -q 'DB JOB: GREEN' \"$F\"")
    log(f"DB job started at {head[:8]}")


def infra_only(out):
    m = re.search(r"(/home/mrg/\.hermes/cache/scratch/ci-db\.\w+)", out)
    if re.findall(r"FAILED: (\S+)", out) != ["typegen-fresh"] or not m: return False
    d = Path(m.group(1)); tl, sl = d / "typegen-fresh.log", d / "start.log"
    return tl.exists() and "is not ready: unhealthy" in tl.read_text(errors="replace") and not (
        sl.exists() and re.search(r"^ERROR:", sl.read_text(errors="replace"), re.M))


def db_step(head, s):
    dj = f"db-{PR}-{head[:8]}"; o, rc = J / f"{dj}.out", J / f"{dj}.rc"
    if not o.exists():
        if not db_busy(): start_db(head)
        return
    if not rc.exists(): return
    out = o.read_text(errors="replace")
    if rc.read_text().strip() == "0":
        if s.get("green") != head: s["green"] = head; log(f"DB job GREEN at {head[:8]}")
    elif infra_only(out) and s["infra"].get(head[:8], 0) < 2:
        n = s["infra"][head[:8]] = s["infra"].get(head[:8], 0) + 1
        ev = J / "infra-evidence"; ev.mkdir(exist_ok=True)
        for ext in ("launch", "out", "rc"):
            p = J / f"{dj}.{ext}"
            if p.exists(): p.rename(ev / f"{dj}.{ext}.{n}")
        log(f"DB job RED at {head[:8]} only on typegen-fresh unhealthy container = server; rerun {n}/2")
    elif s.get("red") != head:
        s["red"] = head; log(f"ALERT DB job RED at {head[:8]}: {out.strip()[-300:]}")


def shipped(head):
    t = sh("python3", str(SCRIPTS / "eng-loop.py"), "explain", str(PR)).stdout
    m = re.search(r"Juno SHIP zero findings: (.+)", t)
    return bool(m) and m.group(1).strip() not in ("None", "") and f"does NOT carry to {head[:8]}" not in t


def place_holds(s, until):
    for p in gh_json("pr", "list", "--repo", REPO, "--base", "develop", "--state", "open", "--json", "number,headRefOid,title"):
        n = str(p["number"])
        if p["number"] == PR or n in s["holds"] or p["title"].upper().startswith("HOLD:"): continue
        files = gh_json("pr", "view", n, "--repo", REPO, "--json", "files")["files"]
        if not files: continue
        body = (f"{TAG} Not a finding: review, build and SHIP go on; only the merge waits. "
                f"Hermes releases this when #{PR} merges, at the latest {until}.")
        r = sh("gh", "api", "-X", "POST", f"repos/{REPO}/pulls/{n}/comments", "-f", f"body={body}",
               "-f", f"commit_id={p['headRefOid']}", "-f", f"path={files[0]['path']}", "-f", "subject_type=file")
        if r.returncode == 0: s["holds"][n] = True; log(f"HOLD placed on #{n}")
        else: log(f"ALERT hold on #{n} failed: {r.stderr.strip()[:200]}")


def release(s, why):
    for n in list(s["holds"]):
        head = gh_json("pr", "view", n, "--repo", REPO, "--json", "headRefOid")["headRefOid"]
        for line in sh("python3", str(SCRIPTS / "squad-pr-resolve.py"), n, "list").stdout.splitlines():
            if TAG.split(".")[0] in line:
                r = sh("python3", str(SCRIPTS / "squad-pr-resolve.py"), n, "resolve", line.split()[0],
                       "--commit", head, "--note", why, "--release-hold")
                log(f"HOLD released on #{n} rc={r.returncode}")
        s["holds"].pop(n)


s = json.loads(STATE.read_text()) if STATE.exists() else {"holds": {}, "infra": {}}
last = None
while True:
    try:
        pv = gh_json("pr", "view", str(PR), "--repo", REPO, "--json", "state,headRefOid,mergeCommit")
        if pv["state"] in ("MERGED", "CLOSED"):
            log(f"{pv['state']} #{PR}" + (f" at {pv['mergeCommit']['oid']}" if pv.get("mergeCommit") else ""))
            release(s, f"#{PR} {pv['state'].lower()}"); STATE.write_text(json.dumps(s)); log("DONE"); break
        head = pv["headRefOid"]
        if head != last: last = head; log(f"#{PR} head {head[:8]}")
        sh("git", "fetch", "-q", "origin")
        if sh("git", "merge-base", "--is-ancestor", "origin/develop", head).returncode == 0: db_step(head, s)
        if "ship_at" not in s and shipped(head):
            s["ship_at"] = time.time(); log(f"Juno SHIP at {head[:8]}: merge hold on")
        if "ship_at" in s:
            if time.time() - s["ship_at"] >= WINDOW:
                release(s, f"window ended, #{PR} not merged"); STATE.write_text(json.dumps(s)); log("DONE window ended"); break
            place_holds(s, time.strftime("%H:%M", time.localtime(s["ship_at"] + WINDOW)))
        STATE.write_text(json.dumps(s))
    except Exception as e:
        log(f"ALERT watcher error: {type(e).__name__}: {e}")
    time.sleep(60)
