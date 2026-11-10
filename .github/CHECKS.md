# Checks

Updated: 2026-11-10
Approved: pending

Map of the automated checks in this repository: what fires, when, why, and how to clear it.

## Where they run

| Part | Role |
|---|---|
| `scripts/repo_lint.py` | Python 3, standard library. |
| `.github/workflows/repo-lint.yml` | Runs `check` on push to any branch. |
| `.github/workflows/stale-check.yml` | Runs monthly and on demand; opens one issue listing Markdown files approved more than 90 days ago. |
| `.github/CODEOWNERS` | Names the owner as reviewer for all files. |
| `.github/ISSUE_TEMPLATE/` | Issue form with the fields Context, Goal, Parts, Done when, Reference. |

Locally: `python3 scripts/repo_lint.py check`.

## Checks

| ID | Fires when | Why | Clear it by |
|---|---|---|---|
| L1 rule files | More than one `AGENTS.md` or `CLAUDE.md`, one outside the root, or `CLAUDE.md` with more than the pointer `@AGENTS.md` and one line of text. | Shared notes live in one place; scattered rule files get read out of context. | Removing or merging the extra file. |
| L2 approval | A Markdown file has no `Updated:` or `Approved:` line, is still `Approved: pending`, has more than one `Approved:` line, or its text no longer matches the hash. Any edit counts, including the date line and whitespace. | Text stays as approved; changed text needs a new approval. | Owner approves in chat, then `python3 scripts/repo_lint.py approve FILE`. |
| L3 layout | A top-level file or folder is not in `ALLOWED_TOP` in the script. | Keeps stray files and forgotten archives out. | Moving it, or extending `ALLOWED_TOP` after owner approval. |
| L4 branch table | The branch table in `README.md` and the branches on `origin` differ. Skipped with a note if `origin` is not reachable. | The README is the index of the repo. | Updating the table, which then needs a new approval. |
| W1 wording | Markdown contains a word from `BROAD_WORDS` in the script, for example `always`, `never`, `only`, `immer`, `nur`. Text in backticks is skipped. | Hint for review. Broad statements need approval. | Rephrasing, or leaving it if approved. Warning only, does not fail. |
| S1 stale | An approval is older than 90 days. | Old text may no longer apply. | Owner re-approves (`approve FILE`) or the file is removed; then the issue is closed. |

## Approval line

Format: `Approved: YYYY-MM-DD · sha256:<12 hex>`, written by `approve`. The hash covers the file without that line. The approval itself is the owner's word in chat; the line records it.

## Exempt

Markdown under any `reports/` folder is exempt from L2 approval and W1: session reports are dated raw material, not instructions. The date line is still required.

Locally the checks also see untracked files that are not ignored by `.gitignore`.

## Limits

- Agents work through the owner's GitHub account, so GitHub cannot tell their commits from the owner's. The approval line can be written by anyone with access. The checks make unapproved or changed text visible; they do not stop it.
- A failing check does not block a push to `main` unless branch protection requires it (see Issue #6).
- W1 matches words, not meaning; rephrasing passes it.
