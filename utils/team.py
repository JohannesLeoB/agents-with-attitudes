import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILLS = os.path.join(".claude", "skills")
SHARED_SKILL = "awa-navi"
SHARED_SKILLS = (SHARED_SKILL, "awa-papercuts", "bauherr")
OUTSIDE = ("README.md", "CLAUDE.md", "AGENTS.md", "GLOSSARY.md")
SPECS = "specs"
WATCHED = ("README.md", "CLAUDE.md", "AGENTS.md", "GLOSSARY.md", "specs", ".claude", "utils")
CHANGED_ROOTS = ("README.md", "CLAUDE.md", ".claude", "Sources", "App")
LIMITS = {"CLAUDE.md": 20, "README.md": 200}
ISSUE_LIMIT = 60
RECENT = "7 days ago"
RECENT_SHOWN = 15
PATH_ROOTS = {"Sources", "App", "Tests", "Resources", "utils", ".github", ".claude"}
TICKS = re.compile(r"`([^`\s]+)`")
ISSUE = re.compile(r"(?<![\w/&])#(\d+)\b")
ROLE = re.compile(r"\bawa_[a-z]+\b")
AREA = re.compile(r"^## (alfa_\w+)\s*$")
CODE_LINE = re.compile(r"^Code:\s*(.*)$")
WORD = re.compile(r"\w+")
PLANNED = re.compile(r"\((?:soll|planned)\b|, to become\b")
BUILT = re.compile(r"läuft|im Bau")
CODE_ROOTS = ("Sources", "App")
FILE_ENDINGS = (".swift", ".json", ".md", ".css", ".sh", ".py", ".yml")
LINKER_KEY = "stale-refs:"
FACTS = os.path.join(".build", "festgestellt.md")
FACTS_HEADING = "Festgestellt, nicht nochmal prüfen"
CALLS = os.path.join(".build", "ansagen.md")
CALLS_HEADING = "Ansagen der Oma"
PLUGIN_ROLE = re.compile(r"`?(awa_[a-z]+)`?\s*\((?:Skill aus Plugin|plugin skill)\)")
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
    marker = "## Roles" if "## Roles" in text else "## Zusammenspiel"
    section = text.split(marker, 1)[-1].split("\n## ", 1)[0]
    return sorted(set(ROLE.findall(section)))


def plugin_roles():
    return set(PLUGIN_ROLE.findall(read("AGENTS.md")))


def areas():
    text = read("GLOSSARY.md")
    section = text.split("## App und Bereiche", 1)[-1].split("\n## ", 1)[0]
    found = []
    for line in section.split("\n"):
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if len(cells) < 3 or not cells[0].startswith("alfa_"):
            continue
        code = ", ".join(TICKS.findall(cells[1])) or ", ".join(TICKS.findall(cells[2]))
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
    lines.append("Jede Sitzung lädt die Skills %s, bauherr und den Skill ihrer Rolle. Die Rolle nennt der Bauherr." % SHARED_SKILL)
    lines += ["", "Bereiche und ihr Code:"]
    lines += ["- %s: %s" % (name, code) for name, code in areas()]
    changes = recent_changes()
    lines += ["", "Geändert an README, Glossar, Agenten, Specs, .claude und utils seit 7 Tagen:"]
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
    found += sorted(os.path.join(SPECS, name) for name in os.listdir(os.path.join(ROOT, SPECS)) if name.endswith(".md"))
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


def missing_paths(document):
    found = []
    for number, line in enumerate(read(document).split("\n"), 1):
        for token in TICKS.findall(line):
            if is_path(token, document) and not path_exists(token, document):
                found.append((number, token))
    return found


def check(online):
    findings = []
    closed = closed_numbers() if online else set()
    for document in documents():
        for number, token in missing_paths(document):
            findings.append("%s:%d: Pfad fehlt: %s" % (document, number, token))
        for number, line in enumerate(read(document).split("\n"), 1):
            for issue in ISSUE.findall(line):
                if int(issue) in closed:
                    findings.append("%s:%d: Issue #%s ist geschlossen" % (document, number, issue))
    files = skill_files()
    named = roles()
    from_plugin = plugin_roles()
    for role in named:
        if role.replace("_", "-") not in files and role not in from_plugin:
            findings.append("%s: Rolle %s hat keinen Skill" % (SKILLS, role))
    for skill, paths in files.items():
        if skill not in SHARED_SKILLS and skill.replace("-", "_") not in named:
            findings.append("AGENTS.md: Skill %s hat keine Rolle im Abschnitt Roles" % skill)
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


def hook_input():
    if sys.stdin.isatty():
        return {}
    try:
        return json.load(sys.stdin)
    except ValueError:
        return {}


def notes(path, heading):
    common = run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"])
    main_root = os.path.dirname(common.strip()) if common else ROOT
    try:
        with open(os.path.join(main_root, path), encoding="utf-8") as handle:
            text = handle.read().strip()
    except OSError:
        return ""
    return "%s (%s):\n%s\n\n" % (heading, os.path.join(main_root, path), text) if text else ""


def commit_paths(base):
    output = run(["git", "diff", "--name-only", base, "HEAD"])
    if output is None:
        output = run(["git", "show", "--name-only", "--format=", "HEAD"]) or ""
    return [line for line in output.split("\n") if line.strip()]


def code_words():
    words = set()
    for root in CODE_ROOTS:
        for current, folders, names in os.walk(os.path.join(ROOT, root)):
            words.update(WORD.findall(" ".join(folders + names)))
            for name in names:
                try:
                    with open(os.path.join(current, name), encoding="utf-8") as handle:
                        words.update(WORD.findall(handle.read()))
                except (OSError, UnicodeDecodeError):
                    continue
    return words


def glossary_code_rows():
    rows = []
    columns = None
    for number, line in enumerate(read("GLOSSARY.md").split("\n"), 1):
        if not line.startswith("|"):
            columns = None
            continue
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if columns is None:
            columns = cells
            continue
        header = next((name for name in columns if name.endswith("im Code") or name == "Code name"), None)
        if header is None or set(line) <= set("|-: "):
            continue
        index = columns.index(header)
        stand = cells[columns.index("Stand")] if "Stand" in columns and columns.index("Stand") < len(cells) else None
        if index >= len(cells) or (stand is not None and not BUILT.search(stand)):
            continue
        cell = cells[index]
        current = cell.split("(heute", 1)[1] if "(heute" in cell else PLANNED.split(cell)[0]
        rows.append((number, cells[0], TICKS.findall(current)))
    return rows


def code_token_exists(token, words):
    if token.split("/")[0] in PATH_ROOTS or token.endswith(FILE_ENDINGS):
        return os.path.exists(os.path.join(ROOT, token.rstrip("/")))
    return all(part in words for part in WORD.findall(token))


def is_code_token(token):
    if any(c in token for c in "<>*…{}$~ ") or token.startswith("alfa_"):
        return False
    return "/" not in token or token.split("/")[0] in PATH_ROOTS


def has_linker_head(path):
    head = run(["git", "show", "HEAD:" + path])
    if not head or not head.startswith("---"):
        return False
    return LINKER_KEY in head.split("\n---", 1)[0]


def nachziehen(base, hook):
    command = (hook_input().get("tool_input") or {}).get("command", "") if hook else ""
    if command and "git commit" not in command:
        return 0
    changed = commit_paths(base)
    if not changed:
        return 0
    lines = []
    code = [path for path in changed if path.split("/")[0] in CODE_ROOTS]
    folders = {"/".join(path.split("/")[:2]) for path in code}
    patch = run(["git", "diff", "-U0", base, "HEAD", "--", *CODE_ROOTS]) or ""
    diff = set(WORD.findall("\n".join(line[1:] for line in patch.split("\n")
                                      if line[:1] in "+-" and line[:3] not in ("+++", "---"))))
    every_row = "GLOSSARY.md" in changed or not code
    words = code_words()
    for number, word, tokens in glossary_code_rows():
        tokens = [token for token in tokens if is_code_token(token)]
        touched = any(token.rstrip("/") in folders or set(WORD.findall(token)) & diff for token in tokens)
        if not (every_row or touched):
            continue
        gone = [token for token in tokens if not code_token_exists(token, words)]
        if gone:
            lines.append("GLOSSARY.md:%d %s: im Code nicht gefunden: %s" % (number, word, ", ".join(gone)))
    tracked = run(["git", "ls-files", "*.md"]) or ""
    for path in tracked.split("\n"):
        if path.strip() and has_linker_head(path.strip()):
            lines.append("%s: Kopf des md-linker im Commit. Entfernen." % path.strip())
    for document in documents():
        for number, token in missing_paths(document):
            if document in changed or any(path.startswith(token.rstrip("/")) for path in changed):
                lines.append("%s:%d: Pfad fehlt: %s" % (document, number, token))
    glossary = read("GLOSSARY.md")
    for folder in sorted(folders):
        if os.path.isdir(os.path.join(ROOT, folder)) and run(["git", "cat-file", "-e", base + ":" + folder]) is None:
            name = folder.split("/")[1]
            if "`%s`" % folder not in glossary and "`%s`" % name not in glossary:
                lines.append("%s: neuer Ordner, keine Glossar-Zeile nennt ihn." % folder)
    if lines:
        since = "Nach dem letzten Commit" if base == "HEAD^" else "Seit " + base
        text = since + " passen Doku und Code hier nicht zusammen (utils/team.py --nachziehen):\n" + "\n".join(lines)
        if command:
            print(json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": text}},
                             ensure_ascii=False))
        else:
            print(text)
    return 0


USAGE = """usage: python3 -I utils/team.py [--check [--offline] | --nachziehen [--seit REV] | --stop]
  (ohne)        Startkarte: festgestellte Tatsachen, Aufrufe, Rollen und Skills, jüngste Änderungen, offene Issues
  --check       prüft Rollen, Skills und Unterlagen; je Befund eine Zeile, dann „team: ok“ oder „team: N Befunde“ (Ausgang 1)
  --offline     mit --check: ohne GitHub prüfen
  --nachziehen  nennt Unterlagen, die zum letzten Commit nicht mehr passen (liest das Ereignis als JSON von stdin)
  --seit REV    mit --nachziehen: ab REV statt HEAD^, ohne Eingabe von stdin
  --stop        beim Anhalten der Sitzung: gibt JSON zum Blockieren aus, wenn geänderte Dateien Befunde haben"""


def main(arguments):
    if "--help" in arguments or "-h" in arguments:
        print(USAGE)
        return 0
    if "--stop" in arguments:
        return stop()
    if "--nachziehen" in arguments:
        rest = arguments[arguments.index("--seit") + 1:] if "--seit" in arguments else []
        return nachziehen(rest[0] if rest else "HEAD^", "--seit" not in arguments)
    if "--check" in arguments:
        online = "--offline" not in arguments and gh_ready()
        findings = check(online)
        for finding in findings:
            print(finding)
        if not online:
            print(NO_GH if "--offline" not in arguments else "Ohne GitHub geprüft.")
        print("team: %d Befunde" % len(findings) if findings else "team: ok")
        return 1 if findings else 0
    hook_input()
    print(notes(FACTS, FACTS_HEADING) + notes(CALLS, CALLS_HEADING) + card())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
