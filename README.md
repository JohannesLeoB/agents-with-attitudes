![agents with attitudes – tiny agents. big opinions.](.github/header_agents@2x.png)

# awa – agents with attitudes

alfa_os is a macOS app for companies that work with mail, tables, projects and drafts.
Claude sessions with fixed roles build it; the owner approves.

## Build

```
bash utils/build_app.sh     numbered build into dist/; first add its entry to Resources/release_notes.json
bash utils/release_dmg.sh   signed DMG
```

## Install

Quit the running alfa_os (`pkill -f` on the path of the .app), then copy the build:
`ditto "dist/alfa_os <number>.app" /Applications/alfa_os.app`

## Check

Once per clone: `git config core.hooksPath utils/hooks`. Then every push to `main` builds the pushed commit in its own worktree and plays the acceptance scenarios; a red result stops the push.

```
python3 -I utils/check.py         code rules
python3 -I utils/team.py --check  docs, limits, dead paths, issues
bash utils/abnahme.sh [app]       acceptance scenarios from abnahmen/ in the real app
bash utils/bauteilbogen.sh [app]  component sheet from the latest build
```

After editing `Resources/tokens.json` run `python3 -I utils/generate_tokens.py`; after adding texts to `Resources/*.localizable.json` run `python3 -I utils/merge_strings.py`.

## Docs

-(AGENTS.md): how sessions work, principles, names
-(GLOSSARY.md): owner words, code names, UI words
- [specs/](specs/): build goals per area
- [awa_kern.md](awa_kern.md): what alfa_os is and where it comes from
- `.claude/skills`: how each role works; `bauherr` for how the owner decides
- `.build/festgestellt.md` and `.build/ansagen.md` in the main folder, not in git: settled facts and pending decisions
- Material from outside: `~/alfa_earth/Eingang/`; handovers: `~/alfa_earth/Ausgang/`; predecessors: branch `alfa_anything`. Ask the owner where something lives.
