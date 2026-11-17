#!/bin/sh
# Hooks for the alfa_tries_drawing branch.
# start: put the repo rules, the team card and the awa-draws note into context.
# bash:  remind at git commit and at gh issue create/comment.
# docs:  remind when README, GLOSSARY, BAUWEISE, AGENTS or specs are edited.
dir="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$dir/../../.." && pwd)"
main="$HOME/Developer/awa"
say() { jq -n --arg e "$1" --arg t "$2" '{hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'; }
case "$1" in
  start)
    echo "# Startkarte (utils/team.py, Hauptordner $main)"
    (cd "$main" && python3 -I utils/team.py </dev/null 2>&1)
    for f in AGENTS.md BAUWEISE.md .claude/skills/awa-navi/SKILL.md; do
      echo; echo "# $f"; cat "$repo/$f"
    done
    echo; echo "# Zettel awa-draws"
    awk 'c>=2{print} /^---$/{c++}' "$dir/SKILL.md"
    ;;
  bash)
    cmd="$(jq -r '.tool_input.command // ""' 2>/dev/null)"
    case "$cmd" in
      *"gh issue create"*|*"gh issue comment"*|*"gh pr create"*)
        say PreToolUse "Vor Issue oder Kommentar: Gibt es schon ein Issue oder eine Spec dafür (gh issue list --search; Namen = #40)? Issues nur für das, was keinen Ort hat; offene Enden in die Spec unter Offen oder ins Glossar unter Doppelt oder strittig. Befund nur mit Datei und Fundstelle. Kommentar beginnt mit awa_x → awa_y. Namen entscheidet der Bauherr." ;;
      *"git commit"*)
        say PreToolUse "Zettel awa-draws: neuen Fundort oder Papercut in .claude/skills/awa-draws/SKILL.md eintragen, Erledigtes streichen, mitcommitten." ;;
    esac
    ;;
  docs)
    path="$(jq -r '.tool_input.file_path // ""' 2>/dev/null)"
    case "$path" in
      */README.md|*/GLOSSARY.md|*/BAUWEISE.md|*/AGENTS.md|*/CLAUDE.md|*/specs/*)
        say PreToolUse "README, Glossar, Bauweise, Agenten und Specs werden auf main geändert, nicht im Zweig. Namen und Bedeutungen entscheidet der Bauherr; eine offene Frage geht ins Glossar unter Doppelt oder strittig oder in die Ansagen. Eine Sache steht einmal; wer dazuschreibt, streicht." ;;
    esac
    ;;
esac
exit 0
