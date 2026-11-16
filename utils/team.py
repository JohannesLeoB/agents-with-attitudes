import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILLS = os.path.join(".claude", "skills")
SHARED_SKILL = "awa-navi"
OUTSIDE = ("README.md", "CLAUDE.md", "AGENTS.md", "GLOSSARY.md", "BAUWEISE.md")
WATCHED = ("README.md", "CLAUDE.md", "AGENTS.md", "GLOSSARY.md", "BAUWEISE.md", "specs", ".claude", "utils")
CHANGED_ROOTS = ("README.md", "CLAUDE.md", ".claude", "Sources", "App")
LIMITS = {"CLAUDE.md": 20, "README.md": 200}
ISSUE_LIMIT = 60
RECENT = "7 days ago"
RECENT_SHOWN = 15
PATH_ROOTS = {"Sources", "App", "Tests", "Resources", "utils", ".githooks", ".github", ".claude"}
TICKS = re.compile(r"`([^`\s]+)`")
ISSUE = re.compile(r"(?<![\w/&])#(\d+)\b")
ROLE = re.compile(r"\bawa_[a-z]+\b")
AREA = re.compile(r"^## (alfa_\w+)\s*$")
CODE_LINE = re.compile(r"^Code:\s*(.*)$")
NO_GH = "Kein gh in dieser Sitzung: Issues über die GitHub-Werkzeuge lesen."


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
        return handle.read()


def run(arguments):
    try:
        result = subprocess.run(arguments, cwd=ROOT, capture_output=True, text=True, timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return result.stdout if result.returncode == 0 else None


def gh_ready():
    return shutil.which("gh") is not None and run(["gh", "auth", "status"]) is not None


def skill_files():
    files = {}
    base = os.path.join(ROOT, SKILLS)
    if not os.path.isdir(base):
        return files
    for name in sorted(os.listdir(base)):
        folder = os.path.join(base, name)
        if not os.path.isdir(folder):
            continue
        found = []
        for current, _, names in os.walk(folder):
            for file in names:
                if file.endswith(".md"):
                    found.append(os.path.relpath(os.path.join(current, file), ROOT))
        files[name] = sorted(found)
    return files


def description(skill):
    path = os.path.join(SKILLS, skill, "SKILL.md")
    if not os.path.exists(os.path.join(ROOT, path)):
        return ""
    match = re.search(r"^description:\s*(.+)$", read(path), re.MULTILINE)
    return match.group(1).strip() if match else ""


def roles():
    text = read("AGENTS.md")
    section = text.split("## Zusammenspiel", 1)[-1].split("\n## ", 1)[0]
    return sorted(set(ROLE.findall(section)))


def areas():
    text = read("GLOSSARY.md")
    section = text.split("## App und Bereiche", 1)[-1].split("\n## ", 1)[0]
    found = []
    for line in section.split("\n"):
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if len(cells) < 4 or not cells[0].startswith("alfa_"):
            continue
        code = ", ".join(TICKS.findall(cells[3]))
        if code:
            found.append((cells[0], code))
    return found


def recent_changes():
    output = run(["git", "log", "--no-merges", "--since=" + RECENT, "--date=short", "--format=%ad %s", "--", *WATCHED]) or ""
    return [line for line in output.split("\n") if line.strip()]


def open_issues():
    output = run(["gh", "issue", "list", "--state", "open", "--limit", "200",
                  "--json", "number,title,issueType,labels,body"])
    return json.loads(output) if output else None


def closed_numbers():
    output = run(["gh", "issue", "list", "--state", "closed", "--limit", "1000", "--json", "number"])
    return {entry["number"] for entry in json.loads(output)} if output else set()


def issue_type(issue):
    kind = issue.get("issueType") or {}
    return kind.get("name") or "ohne Typ"


def is_alert(issue):
    return issue_type(issue) == "alert" or any(label["name"] == "alert" for label in issue.get("labels", []))


def card():
    lines = ["Karte von agents-with-attitudes, errechnet aus dem Repo (utils/team.py).", "", "Rollen und Skills:"]
    files = skill_files()
    for skill in files:
        lines.append("- %s: %s" % (skill, description(skill)))
    lines.append("Jede Sitzung lädt %s und den Skill ihrer Rolle. Die Rolle nennt der Bauherr." % SHARED_SKILL)
    lines += ["", "Bereiche und ihr Code:"]
    lines += ["- %s: %s" % (name, code) for name, code in areas()]
    changes = recent_changes()
    lines += ["", "Geändert an README, Glossar, Bauweise, Agenten, Specs, .claude und utils seit 7 Tagen:"]
    lines += ["- " + change for change in changes[:RECENT_SHOWN]] if changes else ["- nichts"]
    if len(changes) > RECENT_SHOWN:
        lines.append("- und %d ältere (git log)" % (len(changes) - RECENT_SHOWN))
    lines.append("")
    issues = open_issues() if gh_ready() else None
    if issues is None:
        lines.append(NO_GH)
    else:
        counts = {}
        for issue in issues:
            counts[issue_type(issue)] = counts.get(issue_type(issue), 0) + 1
        lines.append("Offene Issues je Typ: " + ", ".join("%s %d" % item for item in sorted(counts.items())))
        alerts = [issue for issue in issues if is_alert(issue)]
        lines += ["Alert: #%d %s" % (issue["number"], issue["title"]) for issue in alerts]
    return "\n".join(lines)


def documents():
    found = [path for path in OUTSIDE if os.path.exists(os.path.join(ROOT, path))]
    for paths in skill_files().values():
        found += paths
    return found


def path_exists(token, document):
    if token.split("/")[0] in PATH_ROOTS:
        return os.path.exists(os.path.join(ROOT, token.rstrip("/")))
    return os.path.exists(os.path.join(ROOT, os.path.dirname(document), token.rstrip("/")))


def is_path(token, document):
    if any(c in token for c in "<>*…{}$~") or token.startswith(("http", "-")) or "/" not in token:
        return False
    return token.split("/")[0] in PATH_ROOTS or document.startswith(SKILLS)


def check(online):
    findings = []
    closed = closed_numbers() if online else set()
    for document in documents():
        for number, line in enumerate(read(document).split("\n"), 1):
            for token in TICKS.findall(line):
                if is_path(token, document) and not path_exists(token, document):
                    findings.append("%s:%d: Pfad fehlt: %s" % (document, number, token))
            for issue in ISSUE.findall(line):
                if int(issue) in closed:
                    findings.append("%s:%d: Issue #%s ist geschlossen" % (document, number, issue))
    files = skill_files()
    named = roles()
    for role in named:
        if role.replace("_", "-") not in files:
            findings.append("%s: Rolle %s hat keinen Skill" % (SKILLS, role))
    for skill, paths in files.items():
        if skill != SHARED_SKILL and skill.replace("-", "_") not in named:
            findings.append("AGENTS.md: Skill %s hat keine Rolle im Abschnitt Zusammenspiel" % skill)
        entry = os.path.join(SKILLS, skill, "SKILL.md")
        if entry not in paths:
            findings.append("%s: Skill ohne SKILL.md" % os.path.join(SKILLS, skill))
            continue
        text = read(entry)
        for path in paths:
            if path != entry and os.path.relpath(path, os.path.dirname(entry)) not in text:
                findings.append("%s: Unterlage nicht im Einstieg genannt: %s" % (entry, path))
    if SHARED_SKILL not in files:
        findings.append("%s: gemeinsamer Skill %s fehlt" % (SKILLS, SHARED_SKILL))
    for path, limit in LIMITS.items():
        if os.path.exists(os.path.join(ROOT, path)):
            count = len(read(path).rstrip("\n").split("\n"))
            if count > limit:
                findings.append("%s: %d Zeilen, erlaubt %d" % (path, count, limit))
    if online:
        for issue in open_issues() or []:
            count = len((issue.get("body") or "").rstrip("\n").split("\n"))
            if count > ISSUE_LIMIT:
                findings.append("Issue #%d: %d Zeilen, erlaubt %d" % (issue["number"], count, ISSUE_LIMIT))
    return findings


def changed_paths():
    output = run(["git", "status", "--porcelain", "--", *CHANGED_ROOTS]) or ""
    paths = [line[3:].strip() for line in output.split("\n") if line.strip()]
    base = run(["git", "merge-base", "HEAD", "origin/main"])
    if base:
        committed = run(["git", "diff", "--name-only", base.strip(), "HEAD", "--", *CHANGED_ROOTS]) or ""
        paths += [line for line in committed.split("\n") if line.strip()]
    return sorted(set(paths))


def stop():
    try:
        event = json.load(sys.stdin)
    except ValueError:
        event = {}
    if event.get("stop_hook_active"):
        return 0
    changed = changed_paths()
    if not changed:
        return 0
    touched = [finding for finding in check(online=False)
               if any(finding.startswith(path) or path.startswith(finding.split(":")[0]) for path in changed)]
    if touched:
        reason = "utils/team.py --check meldet zu geänderten Dateien:\n" + "\n".join(touched) + "\nBitte aufräumen."
        print(json.dumps({"decision": "block", "reason": reason}, ensure_ascii=False))
    return 0


def main(arguments):
    if "--stop" in arguments:
        return stop()
    if "--check" in arguments:
        online = "--offline" not in arguments and gh_ready()
        findings = check(online)
        for finding in findings:
            print(finding)
        if not online:
            print(NO_GH if "--offline" not in arguments else "Ohne GitHub geprüft.")
        print("team: %d Befunde" % len(findings) if findings else "team: ok")
        return 1 if findings else 0
    print(card())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
