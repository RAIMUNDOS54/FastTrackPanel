# AGENTS.md

## Trello: always (owner rule, 2026-12-07)

Every agent working in this repository, Kiro or not, on any machine, works with the Hipnoticus Trello board, the
master list of the owner's requests, the work on them and the plans. The full rules are in the "Trello" section of
`AGENTS.md` in the Hipnoticus microservices repo (github.com/Hipnoticus/Microservices; on the main machine
`H:\Hipnoticus\Web\Applications\public_application\microservices`). Read them before the first report. In short:

- Tool: `pwsh -NoProfile -File <microservices>/tools/trello/trello.ps1 ensure|open|note|report|inbox|show`.
- Start of every chat, without being asked: `trello.ps1 ensure` (timeout 360 s; clone or pull the microservices repo
  first). It signs the machine in (a browser opens: tell the owner to click Accept), finds the board and sends queued
  messages. Making it work is the agent's job, never the owner's.
- Every chat has a card and every owner message goes on it, conversation codes (BTY, YR, CWEEA, ...) included; read
  codes with the meanings in that `AGENTS.md` ("Owner shorthand"). Kiro hooks do this in the microservices
  workspace; elsewhere `open -Title "<request>" -Project "FastTrackPanel"` at the start and `note -Card <id>` for each
  later message.
- Every turn ends with `report -Card <id> -State progress|waiting|done -Project "FastTrackPanel" -Comment "<one line>"`.
- **TRON** ("Trello ON"): put a chat that started before this rule on the board, with a summary of what it has
  done and what is still open.
- If Trello fails, carry on with the task and say so in one line.

Project label for this repository: `FastTrackPanel`.