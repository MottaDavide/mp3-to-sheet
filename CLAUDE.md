# CLAUDE.md

Instructions for the whole repository (backend, frontend, sub-agents included). For the backend, see also [backend/CLAUDE.md](backend/CLAUDE.md).

## Git

- **Sole author: the user.** Never add `Co-Authored-By` or any other line that attributes work to AI in commit messages.
- Same for pull request descriptions: no "Generated with Claude Code" footer.
- Do not commit or push unless the user explicitly asks.
- If you are on `main`, create a branch first.
- Do not include changes you did not make in commits (e.g. files already modified in the working tree): stage files one by one.

## Parallel work

- When several features are in progress at once, each sub-agent works in its **own git worktree**, never in the same working tree:
  `git worktree add ../mp3-to-sheet-<feature> -b feature/<feature>`
- A sub-agent must not modify the main working tree or another sub-agent's worktree.
- When the work is done (merged or abandoned), remove the worktree: `git worktree remove ../mp3-to-sheet-<feature>`.
