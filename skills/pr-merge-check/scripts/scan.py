#!/usr/bin/env python3
import json
import subprocess
import sys


def gh(*args):
    r = subprocess.run(["gh", *args], check=False, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip())
    return r.stdout

THREADS = """query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){
reviewThreads(first:100){nodes{isResolved isOutdated comments(first:1){nodes{author{login} path}}}}}}}"""

def unresolved_threads(owner, repo, number):
    out = gh("api", "graphql", "-f", f"query={THREADS}", "-F", f"o={owner}", "-F", f"r={repo}", "-F", f"n={number}")
    nodes = json.loads(out)["data"]["repository"]["pullRequest"]["reviewThreads"]["nodes"]
    return sum(1 for t in nodes if not t["isResolved"])

def classify_checks(rollup):
    failed, pending = [], []
    for c in rollup or []:
        name = c.get("name") or c.get("context")
        state = c.get("conclusion") or c.get("state") or c.get("status")
        if state in ("FAILURE", "TIMED_OUT", "CANCELLED", "ERROR", "ACTION_REQUIRED", "STARTUP_FAILURE"):
            failed.append(name)
        elif state in ("IN_PROGRESS", "QUEUED", "PENDING", "WAITING", "EXPECTED", None, ""):
            pending.append(name)
    return failed, pending

def scan():
    prs = json.loads(gh("search", "prs", "--author", "@me", "--state", "open", "--limit", "100",
                        "--json", "number,repository"))
    report = []
    for p in prs:
        full = p["repository"]["nameWithOwner"]
        owner, repo = full.split("/")
        d = json.loads(gh("pr", "view", str(p["number"]), "-R", full, "--json",
            "number,title,url,isDraft,headRefName,baseRefName,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,comments"))
        failed, pending = classify_checks(d.get("statusCheckRollup"))
        blockers = []
        if d["isDraft"]: blockers.append("draft")
        if d["mergeable"] == "CONFLICTING" or d["mergeStateStatus"] == "DIRTY": blockers.append("conflict")
        if d["mergeStateStatus"] == "BEHIND": blockers.append("behind")
        if failed: blockers.append("ci_failed")
        if d["reviewDecision"] == "CHANGES_REQUESTED": blockers.append("changes_requested")
        threads = unresolved_threads(owner, repo, d["number"])
        if threads: blockers.append("unresolved_comments")
        report.append({
            "repo": full, "number": d["number"], "title": d["title"], "url": d["url"],
            "branch": d["headRefName"], "base": d["baseRefName"],
            "mergeable": d["mergeable"], "merge_state": d["mergeStateStatus"],
            "review_decision": d["reviewDecision"], "unresolved_threads": threads,
            "failed_checks": failed, "pending_checks": pending, "blockers": blockers,
            "awaiting_review": d["reviewDecision"] in (None, "", "REVIEW_REQUIRED") and not blockers,
        })
    return report

if __name__ == "__main__":
    json.dump(scan(), sys.stdout, ensure_ascii=False, indent=2)
