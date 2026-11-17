#!/bin/sh
# Hook for the awa-draws note. start: print the note into context. commit: remind before git commit.
z="$(dirname "$0")/SKILL.md"
case "$1" in
  start)
    awk 'c>=2{print} /^---$/{c++}' "$z"
    ;;
  commit)
    jq -e -r '.tool_input.command // ""' 2>/dev/null | grep -q 'git commit' || exit 0
    jq -n '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:"Zettel awa-draws: neuen Fundort oder Papercut in .claude/skills/awa-draws/SKILL.md eintragen, Erledigtes streichen, mitcommitten."}}'
    ;;
esac
