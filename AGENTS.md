# Nix-Alpine contributor policy

Before any composition, Makefile, runtime, cache, or qualification change, read [COMPOSITION-ROADMAP.md](COMPOSITION-ROADMAP.md). Follow its ownership and ordered acceptance gates; update the work log and checklist with exact commits and observed Huram evidence. Never mark a gate passed merely because code is committed. All CI/CD qualification runs through Huram Abi Master on Blacksmith ARM using this Makefile. No CoreOS boot in the current phase.

Remote binary-cache transport and production IAM are optional and off the critical path. Ordinary execution requires no cloud cache credentials. Prioritize immutable builder inputs and Q09–Q13; reuse existing nix.xd lifecycle primitives.
