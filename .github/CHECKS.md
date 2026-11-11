# Checks

Updated: 2026-11-11
Approved: pending

Locally: `python3 scripts/repo_lint.py check`. Runs on every push; S1 runs monthly.

| ID | Fires when | Clear by |
|---|---|---|
| L1 | More than one `AGENTS.md` or `CLAUDE.md`, or `CLAUDE.md` holds more than the pointer | merge or remove |
| L2 | Markdown without `Updated:` or `Approved:` line, still pending, or changed after approval | Johannes approves in chat, then `repo_lint.py approve FILE` |
| L3 | Top-level entry not in `ALLOWED_TOP` | move it, or extend the list after approval |
| L4 | README branch table differs from the branches on GitHub | update the table |
| W1 | Broad word such as `always` or `nur`; warning, does not fail | rephrase or keep |
| S1 | Approval older than 90 days | re-approve or remove |

`reports/` is exempt from L2 and W1. The checks show unapproved text; they do not block it.
