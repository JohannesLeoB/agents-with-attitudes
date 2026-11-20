import bisect
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCUMENTS = ("README.md", "AGENTS.md", "CLAUDE.md", "awa_kern.md", "GLOSSARY.md")
SPEC_FOLDER = "specs"
MODULES = {"Core", "Design", "Shell", "Storage", "Hub", "Assistant", "Mail", "Estimate", "Chrome", "Stash", "Project", "Draws"}
CONNECTORS = {"Airtable", "ClickUp", "Sevdesk", "Clockodo", "Shipping", "Google", "Microsoft"}
FOLDERS = {"Model", "Logic", "Port", "Adapter", "State", "Store", "Tool"}
MODULE_FOLDERS = {"Chrome": {"Components", "Design"}}
COMPONENT_FOLDER = os.path.join("Sources", "Chrome", "Components")
CHROME_FOLDER = os.path.join("Sources", "Chrome") + os.sep
PRIVATE_CONSTANT = re.compile(r"^\s*(?:private|fileprivate)\s+static\s+let\s+\w+\s*=")
FORBIDDEN = {"Manager", "Helper", "Helpers", "Util", "Utils", "Utility", "Utilities", "Service", "Services", "Handler",
             "Impl", "Base", "Common", "Misc", "New", "Old"}
FOLDER_SUFFIX = {"Port": ("Port",), "Tool": ("Tool", "Registry"), "Store": ("Store",), "State": ("State",)}
SOURCE_SUFFIX_FOLDERS = {"Client": ("Adapter",), "Engine": ("Logic",), "Failure": ("Model",), "Parser": ("Logic", "Adapter")}
VIEW_SUFFIXES = ("Row", "List", "Detail", "Card", "Lane", "Button", "Editor", "ButtonStyle", "ToggleStyle", "Layout")
VIEW_CONFORMANCE = re.compile(r":[^{]*\b(?:View|ViewModifier|ButtonStyle|ToggleStyle|Layout)\b")
APP_FORBIDDEN_SUFFIXES = ("Client", "Store", "Engine", "Router", "Parser", "Registry", "Tool", "Port", "Failure")
BANNED_TEXT = re.compile("m" + "yk", re.IGNORECASE)
DECLARATION = re.compile(
    r"^(?:@[\w.]+(?:\([^)]*\))?\s+)*((?:(?:public|internal|private|fileprivate|open|package|final|indirect|nonisolated)\s+)*)"
    r"(struct|class|enum|protocol|actor|extension|typealias)\s+([A-Za-z_]\w*)")
ANY_TYPE = re.compile(r"\b(?:struct|class|enum|protocol|actor|typealias)\s+([A-Za-z_]\w*)")
WORDS = re.compile(r"[A-Z][a-z]+\d*|[A-Z]+\d*(?![a-z])|[a-z]+\d*|\d+")
NUMBER = re.compile(r"(?<![\w.$])(0[xX][0-9a-fA-F_]+|\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d+)?)")
COLOR = re.compile(r"#colorLiteral|\b(?:Color|NSColor|UIColor)\s*\([^)]*\b(?:red|white|hue|green|blue)\s*:\s*[\d.]")
AVAILABLE = re.compile(r"[#@]available\([^)]*\)")
TICKS = re.compile(r"`([^`\s]+)`")
LINK = re.compile(r"\]\(([^)\s]+)\)")
HEADING = re.compile(r"^#{1,6}\s+(.*?)\s*$", re.MULTILINE)
PATH_ROOTS = {"Sources", "App", "Tests", "Resources", "utils", ".github"}
FILE_TOKEN = re.compile(r"^[\w.\-]+\.(swift|py|sh|json|yml|md|plist|xcstrings|entitlements)$")
SKIPPED_DIRECTORIES = {".build", ".git", "tmp", "dist", "__pycache__", ".claude"}

PROPER = {"Base64"}
findings = []


FILE_LIMIT = 800


SYSTEM_ENTRIES = {".DS_Store", ".claude"}

def report(path, line, message):
    where = path if line is None else "%s:%d" % (path, line)
    findings.append("%s: %s" % (where, message))


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
        return handle.read()


def strip(text):
    out = []
    comments = []
    size = len(text)
    state = {"line": 1}

    def emit(chunk):
        out.append(chunk)
        state["line"] += chunk.count("\n")

    def string(i, hashes, multi):
        close = ('"""' if multi else '"') + "#" * hashes
        escape = "\\" + "#" * hashes
        while i < size:
            if text.startswith(escape + "(", i):
                i = code(i + len(escape) + 1, True)
                continue
            if text.startswith(escape, i):
                i += len(escape) + 1
                continue
            if text.startswith(close, i):
                return i + len(close)
            if text[i] == "\n":
                emit("\n")
            i += 1
        return i

    def block(i):
        depth = 0
        while i < size:
            if text.startswith("/*", i):
                depth += 1
                i += 2
            elif text.startswith("*/", i):
                depth -= 1
                i += 2
                if depth == 0:
                    return i
            else:
                if text[i] == "\n":
                    emit("\n")
                i += 1
        return i

    def code(i, nested):
        depth = 0
        while i < size:
            c = text[i]
            if nested:
                if c == "(":
                    depth += 1
                elif c == ")":
                    if depth == 0:
                        return i + 1
                    depth -= 1
            if text.startswith("//", i):
                comments.append(state["line"])
                while i < size and text[i] != "\n":
                    i += 1
                continue
            if text.startswith("/*", i):
                comments.append(state["line"])
                i = block(i)
                continue
            if c in '#"':
                match = re.match(r'(#*)("""|")', text[i:i + 8])
                if match:
                    emit('""')
                    i = string(i + len(match.group(0)), len(match.group(1)), match.group(2) == '"""')
                    continue
            emit(c)
            i += 1
        return i

    code(0, False)
    return "".join(out), comments


def words(name):
    return WORDS.findall(name)


def name_problems(name):
    found = []
    parts = words(name)
    for part in parts:
        if part in FORBIDDEN or re.fullmatch(r"V\d+", part):
            found.append("forbidden word %s in %s" % (part, name))
    if parts and re.search(r"\d$", parts[-1]) and parts[-1] not in PROPER:
        found.append("number suffix in %s" % name)
    return found


def swift_files(top):
    base = os.path.join(ROOT, top)
    for folder, directories, files in os.walk(base):
        directories[:] = sorted(d for d in directories if d not in SKIPPED_DIRECTORIES)
        for name in sorted(files):
            if name.endswith(".swift"):
                yield os.path.relpath(os.path.join(folder, name), ROOT)


def check_layout():
    sources = os.path.join(ROOT, "Sources")
    modules = []
    for name in sorted(os.listdir(sources)):
        full = os.path.join(sources, name)
        if name in SYSTEM_ENTRIES:
            continue
        if not os.path.isdir(full):
            report("Sources/" + name, None, "file outside a module")
        elif name == "Connectors":
            for inner in sorted(os.listdir(full)):
                if inner in SYSTEM_ENTRIES:
                    continue
                if inner not in CONNECTORS or not os.path.isdir(os.path.join(full, inner)):
                    report("Sources/Connectors/" + inner, None, "not an allowed connector")
                else:
                    modules.append(("Sources/Connectors/" + inner, inner))
        elif name in MODULES:
            modules.append(("Sources/" + name, name))
        else:
            report("Sources/" + name, None, "not an allowed module")
    for relative, module in modules:
        full = os.path.join(ROOT, relative)
        for name in sorted(os.listdir(full)):
            if name in SYSTEM_ENTRIES:
                continue
            inner = os.path.join(full, name)
            if not os.path.isdir(inner):
                report(relative + "/" + name, None, "file directly in a module")
            elif name not in FOLDERS | MODULE_FOLDERS.get(module, set()):
                report(relative + "/" + name, None, "not an allowed module folder")
            elif name == "Tool" and module != "Assistant":
                report(relative + "/" + name, None, "Tool folder only in Assistant")
            else:
                for entry in sorted(os.listdir(inner)):
                    if entry in SYSTEM_ENTRIES:
                        continue
                    if not entry.endswith(".swift") or os.path.isdir(os.path.join(inner, entry)):
                        report(relative + "/" + name + "/" + entry, None, "only Swift files directly in a module folder")
    known = {module for _, module in modules}
    tests = os.path.join(ROOT, "Tests")
    for name in sorted(os.listdir(tests)):
        if name in SYSTEM_ENTRIES:
            continue
        full = os.path.join(tests, name)
        if not os.path.isdir(full) or not name.endswith("Tests") or name[:-5] not in known:
            report("Tests/" + name, None, "not a <Module>Tests folder of an existing module")
            continue
        entries = [e for e in os.listdir(full) if e not in SYSTEM_ENTRIES]
        if entries != [name + ".swift"]:
            report("Tests/" + name, None, "must contain exactly %s.swift" % name)
    app = os.path.join(ROOT, "App")
    for name in sorted(os.listdir(app)):
        if name in SYSTEM_ENTRIES:
            continue
        full = os.path.join(app, name)
        if not os.path.isdir(full) or not re.fullmatch(r"[A-Z][A-Za-z]*", name):
            report("App/" + name, None, "App holds feature folders only")
            continue
        for entry in sorted(os.listdir(full)):
            if entry in SYSTEM_ENTRIES:
                continue
            if not entry.endswith(".swift") or os.path.isdir(os.path.join(full, entry)):
                report("App/%s/%s" % (name, entry), None, "only Swift files directly in a feature folder")
        for problem in name_problems(name):
            report("App/" + name, None, problem)


def declarations(code):
    found = []
    for number, line in enumerate(code.split("\n"), 1):
        if not line or line[0] in " \t":
            continue
        match = DECLARATION.match(line)
        if match:
            private = "private" in match.group(1)
            found.append((match.group(2), match.group(3), private, number))
    return found


def check_names(path, code, top):
    stem = os.path.basename(path)[:-6]
    parent = os.path.basename(os.path.dirname(path))
    base, plus, aspect = stem.partition("+")
    top_level = declarations(code)
    if code.count("\n") > FILE_LIMIT:
        report(path, None, "file has %d lines, limit %d" % (code.count("\n"), FILE_LIMIT))
    if plus:
        if not any(kind == "extension" and name == base for kind, name, _, _ in top_level):
            report(path, None, "file %s has no top-level extension of %s" % (stem, base))
        if not re.fullmatch(r"[A-Z][A-Za-z]*", aspect):
            report(path, None, "aspect name %s is not CamelCase" % aspect)
        if top == "Sources" and aspect == "":
            report(path, None, "empty aspect")
    elif not any(kind != "extension" and name == stem and not private for kind, name, private, _ in top_level):
        report(path, None, "no top-level type named like the file (%s)" % stem)
    if not re.fullmatch(r"[A-Z][A-Za-z0-9]*(\+[A-Z][A-Za-z0-9]*)?", stem):
        report(path, None, "file name %s is not CamelCase" % stem)
    for problem in name_problems(base) + name_problems(aspect or "X"):
        report(path, None, problem)
    for match in ANY_TYPE.finditer(code):
        for problem in name_problems(match.group(1)):
            report(path, code.count("\n", 0, match.start()) + 1, problem)
    lines = code.split("\n")
    types = [] if plus else [(stem, True, "")]
    types += [(name, False, lines[number - 1]) for kind, name, _, number in top_level
              if kind != "extension" and name != stem]
    for name, main, line in types:
        check_suffix(path, name, parent, top, main, line)


def check_suffix(path, name, parent, top, main, line):
    parts = words(name)
    last = parts[-1] if parts else name
    tail2 = "".join(parts[-2:])
    label = "type %s: " % name
    component = os.path.dirname(path) == COMPONENT_FOLDER
    if top == "Sources":
        wanted = FOLDER_SUFFIX.get(parent)
        if wanted and last not in wanted and main:
            report(path, None, label + "%s folder needs a name ending in %s" % (parent, " or ".join(wanted)))
        for suffix in ("Port", "Tool", "Store", "State"):
            if component and suffix in ("Tool", "State"):
                continue
            if last == suffix and parent != suffix and not (suffix == "State" and parent == "Model"):
                report(path, None, label + "suffix %s belongs in the %s folder" % (suffix, suffix))
        folders = SOURCE_SUFFIX_FOLDERS.get(last)
        if folders and parent not in folders:
            report(path, None, label + "suffix %s belongs in %s" % (last, "/".join(folders)))
    if top == "Sources" and not component:
        if (last in VIEW_SUFFIXES or tail2 in VIEW_SUFFIXES) and (main or VIEW_CONFORMANCE.search(line)):
            report(path, None, label + "view suffix %s outside App" % last)
    elif top == "App":
        if last in APP_FORBIDDEN_SUFFIXES:
            report(path, None, label + "non-view suffix %s in App" % last)


def check_code(path, text, top):
    code, comments = strip(text)
    for line in comments:
        report(path, line, "comment")
    for number, line in enumerate(code.split("\n"), 1):
        if any(ord(c) > 127 for c in line):
            report(path, number, "non-ASCII character outside a string")
    if top != "Tests":
        check_names(path, code, top)
    if top == "App" or path.startswith(CHROME_FOLDER):
        for number, line in enumerate(code.split("\n"), 1):
            line = AVAILABLE.sub("", line)
            if PRIVATE_CONSTANT.match(line):
                continue
            if COLOR.search(line):
                report(path, number, "literal colour")
            for match in NUMBER.finditer(line):
                token = match.group(1)
                if token.lower().startswith("0x"):
                    report(path, number, "literal colour or number " + token)
                    continue
                if float(token.replace("_", "")) not in (0.0, 1.0, 2.0):
                    report(path, number, "literal number " + token)


def check_sources():
    for top in ("Sources", "App", "Tests"):
        for path in swift_files(top):
            text = read(path)
            if BANNED_TEXT.search(text):
                report(path, None, "banned word")
            check_code(path, text, top)
    for folder, directories, files in os.walk(os.path.join(ROOT, "utils")):
        directories[:] = [d for d in directories if d != "__pycache__"]
        for name in files:
            path = os.path.relpath(os.path.join(folder, name), ROOT)
            if name.endswith((".py", ".sh", ".plist")) and BANNED_TEXT.search(read(path)):
                report(path, None, "banned word")


def slug(heading):
    text = re.sub(r"[`*_]", "", heading).lower()
    text = re.sub(r"[^\w\- ]", "", text)
    return text.replace(" ", "-")


def repository_files():
    names = {}
    for folder, directories, files in os.walk(ROOT):
        directories[:] = [d for d in directories if d not in SKIPPED_DIRECTORIES]
        for name in files:
            names.setdefault(name, []).append(os.path.relpath(os.path.join(folder, name), ROOT))
    return names


TOP_LEVEL = {"App", "Sources", "Tests", "Resources", "utils", "README.md", "AGENTS.md", "CLAUDE.md", "awa_kern.md",
             "GLOSSARY.md", SPEC_FOLDER,
             "Package.swift", "Package.resolved", "project.yml", ".github", ".gitignore", ".git",
             "alfa_os.xcodeproj", "dist", "abnahmen", ".build", ".swiftpm", ".claude", ".md-linker", ".DS_Store"}


def check_top_level():
    for name in sorted(os.listdir(ROOT)):
        if name not in TOP_LEVEL:
            report(name, None, "not an allowed top-level entry, see README.md")


def check_distribution():
    folder = os.path.join(ROOT, "dist")
    if not os.path.isdir(folder):
        return
    for name in sorted(os.listdir(folder)):
        if name == ".DS_Store" or name.endswith(".app") or name.endswith(".dmg"):
            continue
        report("dist/" + name, None, "dist holds only .app and .dmg files")


def check_documents():
    names = repository_files()
    found = sorted(path for paths in names.values() for path in paths if path.endswith(".md"))
    extra = [path for path in found if path not in DOCUMENTS and os.path.dirname(path) != SPEC_FOLDER]
    if extra:
        report("Markdown", None, "only %s may exist, found %s" % (", ".join(sorted(DOCUMENTS)), ", ".join(extra)))
    for document in DOCUMENTS:
        if not os.path.exists(os.path.join(ROOT, document)):
            continue
        text = read(document)
        for number, line in enumerate(text.split("\n"), 1):
            for target in LINK.findall(line):
                if re.match(r"[a-z]+:", target):
                    continue
                file_part, _, anchor = target.partition("#")
                resolved = os.path.normpath(os.path.join(ROOT, os.path.dirname(document), file_part)) if file_part else os.path.join(ROOT, document)
                if not os.path.exists(resolved):
                    report(document, number, "link target missing: " + target)
                elif anchor and resolved.endswith(".md"):
                    with open(resolved, encoding="utf-8") as handle:
                        slugs = {slug(h) for h in HEADING.findall(handle.read())}
                    if anchor not in slugs:
                        report(document, number, "anchor missing: " + target)
            for token in TICKS.findall(line):
                if any(c in token for c in "<>*…{}$~") or token.startswith(("http", "-")):
                    continue
                if "/" in token and token.split("/")[0] in PATH_ROOTS:
                    if not os.path.exists(os.path.join(ROOT, token.rstrip("/"))):
                        report(document, number, "path missing: " + token)
                elif "/" not in token and FILE_TOKEN.match(token):
                    if token not in names:
                        report(document, number, "file missing: " + token)


def run_script(arguments):
    result = subprocess.run([sys.executable, "-I"] + arguments, cwd=ROOT, capture_output=True, text=True)
    return result.returncode, [line for line in (result.stdout + result.stderr).split("\n") if line.strip()]


def check_generated():
    code, lines = run_script([os.path.join("utils", "generate_tokens.py"), "--check"])
    for line in lines:
        report("Sources/Design/Model", None, "tokens: " + line)
    if code and not lines:
        report("Sources/Design/Model", None, "tokens: generator failed")
    code, lines = run_script([os.path.join("utils", "merge_strings.py"), "--check"])
    for line in lines:
        report("Resources/Localizable.xcstrings", None, "strings: " + line)
    if code and not lines:
        report("Resources/Localizable.xcstrings", None, "strings: merge failed")


USAGE = """usage: python3 -I utils/check.py
Prüft das Repo ohne Argumente: Ordner und Module, Namen je Typ, Kommentare, freie Zahlen und Farben,
Markdown-Links und -Pfade, Top-Level, dist/, erzeugte Tokens und Strings.
Ausgabe: je Befund eine Zeile „Pfad[:Zeile]: Meldung“, dann „check: N findings“ (Ausgang 1) oder „check: ok“ (Ausgang 0)."""


def main():
    if "--help" in sys.argv[1:] or "-h" in sys.argv[1:]:
        print(USAGE)
        return 0
    check_layout()
    check_sources()
    check_documents()
    check_top_level()
    check_distribution()
    check_generated()
    for line in findings:
        print(line)
    if findings:
        print("check: %d findings" % len(findings))
        return 1
    print("check: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
