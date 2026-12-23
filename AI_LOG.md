# AI Usage Log

This file records how AI tools were used as learning and development aids during the SysPet project, in accordance with course guidelines.

| Date | Component | What Was Asked | What Was Kept | What Was Changed / Verified |
|---|---|---|---|---|
| 2026-12-17 | Senses | How to read `/proc/stat` and `/proc/meminfo` in Python without external packages | Idle/total delta formula for CPU usage and `MemAvailable` calculation | Adjusted interval to 5s and added error handling for missing `/proc` fields |
| 2026-12-19 | Face (`pet/`) | How to build a drop-in animated SVG mascot that hooks into `script.js` | `pet-loader.js`, `mood-bridge.js` wrapper around `changeMood()` | Verified fallback to ASCII cup when `pet-loader.js` is removed |
| 2026-12-20 | Brain, Guard Dog, Docker & Achievements | Completing the Brain predictor, Guard Dog security checks, hardened Docker Compose, and Achievements bonus | Moving-average + linear slope predictor, 4 Guard Dog checks, non-root `read_only` containers, 4 achievement cards | Configured shared `syspet_data` / `syspet_logs` volumes and `nginx.conf` so all services run read-only |
| 2026-12-22 | Start script, demo buttons, Git | Start everything without Docker, add Mood / Live buttons, and split the finished project into commits | `run.py`, `demo.js`, and the 22 Dec commits, which Claude's script made from finished files | `[Team: write what you checked yourselves]` |
| 2026-12-22 | Reports | A guide for changing moods in WSL and a report about how each sense works | Both PDF files | `[Team: write what you checked yourselves]` |
| 2026-12-23 | Senses, Brain, Guard Dog, Face | Compare the project with the assignment and fix the gaps | Claude wrote: Feverish from zombie processes, the fading 30-minute trend, worst day, alerts that end after 5 minutes, and the right-eye fix | Omar: ran collector.sh in a Codespace and checked that the zombie count is read (0). `[Each owner: write what you tested and changed]` |
| 2026-12-23 | Senses, Brain, Guard Dog, start script | Rewrite the Python parts in Bash and awk | Claude wrote `run.sh` and all the `.sh` and `.awk` files, and compared the Brain results with the old Python version on our recorded history | Fatima: checked brain.sh with bash -n and removed the duplicate Brain files. Omar: checked both Senses scripts with bash -n, ran collector.sh in a Codespace and compared memory with free and disk with df. Abdelrahman: checked guard_dog.sh with bash -n. Hamdy: checked run.sh with bash -n and moved the 11 dashboard files to the project root. |
