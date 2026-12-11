# AGENTS.md

## bOOOds: always (owner rule, 2026-12-07)

Every agent working in this repository, Kiro or not, on any machine, works with the Hipnoticus bOOOds board (https://booods.hipnoticus.com.br; Trello is read-only since 2026-12-09), the
master list of the owner's requests, the work on them and the plans. The full rules are in the "bOOOds" section of
`AGENTS.md` in the Hipnoticus microservices repo (github.com/Hipnoticus/Microservices; on the main machine
`H:\Hipnoticus\Web\Applications\public_application\microservices`). Read them before the first report. In short:

- Tool: `pwsh -NoProfile -File <microservices>/tools/booods/booods.ps1 ensure|open|note|report|inbox|show`.
- Start of every chat, without being asked: `booods.ps1 ensure` (timeout 360 s; clone or pull the microservices repo
  first). It signs the machine in (a browser opens: tell the owner to click Accept), finds the board and sends queued
  messages. Making it work is the agent's job, never the owner's.
- Every chat has a card and every owner message goes on it, conversation codes (BTY, YR, CWEEA, ...) included; read
  codes with the meanings in that `AGENTS.md` ("Owner shorthand"). Kiro hooks do this in the microservices
  workspace; elsewhere `open -Title "<request>" -Project "FastTrackPanel"` at the start and `note -Card <id>` for each
  later message.
- Every turn ends with `report -Card <id> -State progress|waiting|done -Project "FastTrackPanel" -Comment "<one line>"`.
- **TRON** ("Trello ON"): put a chat that started before this rule on the board, with a summary of what it has
  done and what is still open.
- If bOOOds fails, carry on with the task and say so in one line.

Project label for this repository: `FastTrackPanel`.

## Git tab clean after every task (owner rule, 2026-12-08)

When a task ends, the editor's Git tab shows nothing for this repo and the parents that hold its pointer (Windows
git's view): own work committed and pushed, pointers of clean pushed submodules committed, symlinks marked
`git update-index --skip-worktree`, a submodule kept on another branch set to `ignore = all` locally, detached HEADs
fixed (`tools\reattach-detached.ps1` in the microservices repo). Another chat's unfinished work is left alone and named
in one line. Full rule: "Git" section of the microservices `AGENTS.md` and `.kiro/steering/clean-git-tab.md` there.

## Short answers (owner rule, 2026-12-08)

Answer like Claude Opus 4.8: at most 5 lines by default, results and what the owner must do or decide only. No
narration, causes, file lists, paths, hashes or counts unless he asks. Full rule: `.kiro/steering/concise-answers.md` of
the microservices repo.

## Architecture overview always current (owner rule, 2026-12-09)

After every major change (a service, app, site or project added, removed or renamed; a new stack or database; a
CI/CD, deploy, security, observability or infrastructure change), update the default architecture overview in the
Hipnoticus microservices repo: `.docs/architecture/index.html`, then `.docs/architecture/build.ps1` and
`tools/publish-architecture.ps1`. Full rule: "Architecture overview" section of the microservices `AGENTS.md` and
`.kiro/steering/architecture-doc-current.md` there.

## Secrets: .SEGREDOS first, always (owner rule, 2026-12-11)

Every password, token, key, certificate, login and private list is in `.SEGREDOS` (folder at the root of the
Hipnoticus microservices repo, a link to OneDrive; `$env:HIPNOTICUS_SEGREDOS` overrides) and the OCI Vault. Look there
before asking the owner or saying something is missing; save every new secret there and in the vault in the same task;
never in this repo (not even a gitignored local file), docs, cards or logs. Full rule: `.kiro/steering/segredos-first.md`
of the microservices repo (= `~/.kiro/steering/segredos-first.md`).
