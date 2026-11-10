#!/usr/bin/env python3
"""Repository checks for agents-with-attitudes. See .github/CHECKS.md.

Usage:
  python3 scripts/repo_lint.py check            run all checks
  python3 scripts/repo_lint.py hash FILE        print the approval hash of FILE
  python3 scripts/repo_lint.py approve FILE     write today's approval line into FILE
  python3 scripts/repo_lint.py stale [DAYS]     list Markdown files approved more than DAYS ago (default 90)
"""
import datetime
import hashlib
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ALLOWED_TOP = {"README.md", "AGENTS.md", "CLAUDE.md", ".github", "scripts", ".gitignore", "asks"}
EXEMPT_PARTS = {"reports"}
APPROVED_RE = re.compile(r"^Approved:\s*(.+)$", re.M)
APPROVED_OK_RE = re.compile(r"^(\d{4}-\d{2}-\d{2}) · sha256:([0-9a-f]{12})$")
UPDATED_RE = re.compile(r"^Updated:\s*\d{4}-\d{2}-\d{2}", re.M)
BROAD_WORDS = re.compile(
    r"\b(always|never|only|must|every|nothing|immer|nie|niemals|nur|alle|muss|keine|ausschließlich|grundsätzlich)\b",
    re.I,
)


def tracked_files():
    out = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return [ROOT / p for p in out.splitlines() if p]


def markdown_files():
    return [p for p in tracked_files() if p.suffix == ".md"]


def is_exempt(p):
    return bool(EXEMPT_PARTS & set(p.relative_to(ROOT).parts))


def body_hash(text):
    body = "\n".join(l for l in text.splitlines() if not l.startswith("Approved:")).strip()
    return hashlib.sha256(body.encode("utf-8")).hexdigest()[:12]


def check_rule_files(errors):
    for name in ("AGENTS.md", "CLAUDE.md"):
        found = [p.relative_to(ROOT) for p in tracked_files() if p.name == name]
        if found != [pathlib.Path(name)]:
            errors.append(f"L1 {name}: expected exactly one at the root, found {[str(f) for f in found]}")
    claude = ROOT / "CLAUDE.md"
    if claude.exists():
        text = claude.read_text(encoding="utf-8")
        if "@AGENTS.md" not in text:
            errors.append("L1 CLAUDE.md: should point to AGENTS.md via @AGENTS.md")
        extra = [l for l in text.splitlines() if l.strip() and not l.startswith(("#", "Updated:", "Approved:", "@AGENTS.md"))]
        if len(extra) > 1:
            errors.append("L1 CLAUDE.md: contains more than the pointer; shared notes belong in AGENTS.md")


def check_approvals(errors):
    for p in markdown_files():
        rel = p.relative_to(ROOT)
        text = p.read_text(encoding="utf-8")
        if not UPDATED_RE.search(text):
            errors.append(f"L2 {rel}: missing 'Updated: YYYY-MM-DD'")
        if is_exempt(p):
            continue
        if len(APPROVED_RE.findall(text)) > 1:
            errors.append(f"L2 {rel}: more than one 'Approved:' line")
            continue
        m = APPROVED_RE.search(text)
        if not m:
            errors.append(f"L2 {rel}: missing 'Approved:' line")
            continue
        value = m.group(1).strip()
        ok = APPROVED_OK_RE.match(value)
        if not ok:
            errors.append(f"L2 {rel}: awaiting owner approval (Approved: {value})")
        elif ok.group(2) != body_hash(text):
            errors.append(f"L2 {rel}: content changed after approval on {ok.group(1)}; needs new approval")


def check_layout(errors):
    tops = {p.relative_to(ROOT).parts[0] for p in tracked_files()}
    for t in sorted(tops - ALLOWED_TOP):
        errors.append(f"L3 '{t}': not in the allowed top-level list (scripts/repo_lint.py ALLOWED_TOP)")


def check_branch_table(errors):
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    listed = set(re.findall(r"^\|\s*`([^`]+)`\s*\|", readme, re.M))
    res = subprocess.run(["git", "ls-remote", "--heads", "origin"], cwd=ROOT, capture_output=True, text=True)
    if res.returncode != 0:
        print("note: L4 skipped, remote branches not readable")
        return
    remote = {line.split("refs/heads/")[1] for line in res.stdout.splitlines() if "refs/heads/" in line}
    for b in sorted(remote - listed):
        errors.append(f"L4 README: branch '{b}' exists but is not in the branch table")
    for b in sorted(listed - remote):
        errors.append(f"L4 README: branch '{b}' is listed but does not exist on the remote")


def warn_wording():
    for p in markdown_files():
        if is_exempt(p):
            continue
        for n, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            for w in BROAD_WORDS.findall(re.sub(r"`[^`]*`", "", line)):
                print(f"warning W1 {p.relative_to(ROOT)}:{n}: broad word '{w}', check whether the statement needs approval")


def stale(days):
    limit = datetime.date.today() - datetime.timedelta(days=days)
    for p in markdown_files():
        if is_exempt(p):
            continue
        m = APPROVED_RE.search(p.read_text(encoding="utf-8"))
        ok = APPROVED_OK_RE.match(m.group(1).strip()) if m else None
        if ok and datetime.date.fromisoformat(ok.group(1)) < limit:
            print(f"{p.relative_to(ROOT)} {ok.group(1)}")


def approve(path):
    p = pathlib.Path(path)
    text = p.read_text(encoding="utf-8")
    line = f"Approved: {datetime.date.today().isoformat()} · sha256:{body_hash(text)}"
    if APPROVED_RE.search(text):
        text = APPROVED_RE.sub(line, text, count=1)
    else:
        text = text.rstrip("\n") + "\n\n" + line + "\n"
    p.write_text(text, encoding="utf-8")
    print(line)


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "check"
    if cmd == "hash":
        print(body_hash(pathlib.Path(argv[2]).read_text(encoding="utf-8")))
        return 0
    if cmd == "approve":
        approve(argv[2])
        return 0
    if cmd == "stale":
        stale(int(argv[2]) if len(argv) > 2 else 90)
        return 0
    errors = []
    check_rule_files(errors)
    check_approvals(errors)
    check_layout(errors)
    check_branch_table(errors)
    warn_wording()
    for e in errors:
        print(f"error {e}")
    print(f"{len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
