import json, re, shutil, sys, glob, os

source = sys.argv[1]
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
design = os.path.join(here, "src", "design")
shutil.copy(os.path.join(source, "Resources", "tokens.css"), design)
shutil.copy(os.path.join(source, "Resources", "Fonts", "Geist-VariableFont_wght.ttf"), design)
code = open(os.path.join(source, "Sources", "Shell", "Model", "Icon.swift"), encoding="utf-8").read()
icons = dict(re.findall(r'case \.(\w+): "([^"]+)"', code))
open(os.path.join(design, "icons.ts"), "w").write("export const ICONS = " + json.dumps(icons, indent=1) + " as const;\nexport type Icon = keyof typeof ICONS;\n")
strings = {}
for path in sorted(glob.glob(os.path.join(source, "Resources", "*.localizable.json"))):
    for key, value in json.load(open(path, encoding="utf-8"))["keys"].items():
        if key.split(".")[0] in ("mail", "settings", "shell", "area", "projects", "stash", "common", "card", "chrome", "lane", "offer", "hub"):
            strings[key] = value.get("de")
open(os.path.join(design, "strings.json"), "w").write(json.dumps(strings, ensure_ascii=False, indent=1))
for svg in glob.glob(os.path.join(source, "Resources", "Assets.xcassets", "*.imageset", "*.[sp][vn]g")):
    shutil.copy(svg, os.path.join(design, "logos"))
shutil.copy(os.path.join(source, "Resources", "project_form.json"), os.path.join(here, "src", "settings"))
for name in glob.glob(os.path.join(design, "logos", "claude.svg")):
    svg = open(name, encoding="utf-8").read()
    open(name, "w", encoding="utf-8").write(re.sub(r"<metadata>.*?</metadata>", "", svg, flags=re.S))
shutil.copy(os.path.join(source, "acceptance", "world", "workshop.json"), os.path.join(here, "src", "shell", "world.json"))
print(len(icons), "icons", len(strings), "strings", os.listdir(os.path.join(design, "logos")))
