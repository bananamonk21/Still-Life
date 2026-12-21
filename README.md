# Still Life

**[Play on Roblox](https://www.roblox.com/games/94532746720517/Still-Life)** · Desktop · Solo / two-player co-op · Luau |
[Explore the gameplay dashboard](https://bananamonk21.github.io/Still-Life-Dashboard/) |
**[▶ Watch Gameplay Showcase](https://youtu.be/Zel82VDxQJY)**

[![Still Life. A marble statue leans over a player facing a portrait in a dimly lit gallery.](assets/gallery.png)](https://www.roblox.com/games/94532746720517/Still-Life)

You have three portraits left to catalogue. The statue moves whenever you look away. You can freeze it with a glance, but to send it back to its pedestal, you have to let it get close.

## How to play

Follow the marker and hold **E** to scan. Partial scans carry over when you turn away. Once the statue is within **10 studs**, hold its gaze for **1.5 seconds** to reset it. At **3 studs**, it catches you. Finish all three portraits and head to the exit.

| Control | Action |
| --- | --- |
| WASD | Walk |
| Mouse or touchpad | Aim at a portrait or watch a statue |
| Hold E | Scan the active portrait |
| M twice during play | Return to the menu |
| E or M on the end card | Retry or return to the menu |

For co-op, join the same server. The host chooses the difficulty, statue count and painting order setting. Both players must watch the same statue to freeze it, and both must reach the doors to escape.

## How the game works

- **Two timers create the risk.** The last scan takes 8.5 seconds. Looking back at the statue pauses scan progress, while breaking eye contact resets the stare timer. The two rules make the player choose when to turn around. See [Rules](src/ReplicatedStorage/Rules.luau).
- **The server decides the outcome.** The client reports camera direction and input. The [round controller](src/ServerScriptService/Director.server.luau) rejects stale aim, checks the viewing angle with a dot product and casts a ray to check for obstructions. It also validates co-op invitations, advances scans and resolves captures.
- **Retry restores the camera.** Moving the avatar back to spawn left the first-person camera facing the previous direction. The [client](src/StarterPlayer/StarterPlayerScripts/View.client.luau) now uses the server's round number to point the camera forward once, then returns control to the player.
- **The last portrait stays last.** The first two targets can swap. The [portrait renderer](src/ReplicatedStorage/Portraits.luau) layers offset samples of the avatar image to blur only the final portrait. The [ending controller](src/ReplicatedStorage/CutsceneController.luau) brings it into focus during the reveal.

## Personal bests and analytics

The server records each player's fastest escape in Roblox DataStoreService. Difficulty, statue count and solo or co-op play have separate records. Both painting orders share one best time.

The optional [TypeScript function and PostgreSQL queries](supabase/README.md) keep the actual painting order for balance analysis. A co-op escape counts as one completed round and two personal results. Analytics is disabled in this source snapshot.

## Run the rule checks

From the repository root with Lua 5.4 installed, run

```sh
lua tests/run.lua
```

The expected output is `Still Life | 58 rule checks passed`. The checks cover capture boundaries, scan interruptions, stare timing, movement at different update rates, menu selections and retry delays. Rendering, networking and persistent saves require separate Roblox playtests.

## Repository scope

This repository contains the scripts and analytics code. The museum scene and Roblox objects live in the [published experience](https://www.roblox.com/games/94532746720517/Still-Life). The `src` folders mirror their Roblox Studio locations. The rule checks run independently of the scene.

## Credits

Developed with Roblox Studio and Luau. ChatGPT assisted with code, debugging, tests and documentation. The cover is AI-generated promotional artwork. The gallery uses Roblox UI elements, built-in sounds and optional text-to-speech.
