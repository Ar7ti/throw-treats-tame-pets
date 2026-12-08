<div align="center">

# ❄️ Throw Treats, Tame Pets!

**A winter throw-and-collect game for Roblox.**<br>
Spin a treat over your head, let it fly down a 12-zone valley, and tame the pet that lands.

![Roblox](https://img.shields.io/badge/Roblox-Luau-00A2FF?logo=roblox&logoColor=white)
![Rojo](https://img.shields.io/badge/Rojo-7.7-E13835)
![React](https://img.shields.io/badge/UI-React--Lua-61DAFB?logo=react&logoColor=black)
![Tests](https://img.shields.io/badge/tests-407%20passing-2f9a6e)
![Lines](https://img.shields.io/badge/Luau-~79k%20lines-1f6feb)
![CI](https://github.com/Ar7ti/throw-treats-tame-pets/actions/workflows/ci.yml/badge.svg)

### ▶ [Play on Roblox](https://www.roblox.com/games/121769827072573)

<img src="docs/screens/legendary-reveal.jpg" alt="A Legendary pet rises out of a gift box after a throw" width="860">

</div>

## The game

You stand at the top of a long snowy valley with a treat in your hand. **Hold** to spin it over your head and **let go** at the right moment: the spark on the ring tells you whether it was GREAT, PERFECT or the tiny SUPER PERFECT window. The treat flies past Snowy Meadow, Frozen Lake, Santa's Village… all the way to Frost Giant Ruins. You steer it in the air to catch golden snowflakes and gifts. Where it lands, a gift box shakes, glows in its rarity colour and pops open, and that's your new pet.

Then the loop starts:

| | |
|---|---|
| <img src="docs/screens/plot-pets.jpg" width="420"> | **Your plot.** Pets walk around your fenced yard, follow you when you come home and earn cash every second, even while you're offline. Each pet has a floating name tag with its rarity and `$/s`. |
| <img src="docs/screens/training-levelup.jpg" width="420"> | **Training.** Lift dumbbells (24 tiers, from Wood to Infinity) to level up your Throw Power and reach farther zones. It works AFK. Tap the x2 bubbles when they pop up. |
| <img src="docs/screens/flight-zones.jpg" width="420"> | **12 zones.** The farther the treat flies, the better the luck. Each zone has its own biome, lighting, and 8 pets ranked from common to ultra-rare. |
| <img src="docs/screens/premium-egg.jpg" width="420"> | **Eggs and the shop.** Two eggs with every pet's real chance shown on the card, a case-opening reel when they hatch, a server-wide luck ladder and game passes. |

### Feature list

- **Spin throw**: hold, spin, release. Timing windows are checked against the **server's clock**, and the client only sends "I let go".
- **Gift reveal**: fade to black, 2 to 4 shakes by rarity, a light from the seams, confetti, then the pet's name typed out letter by letter with its "1 in N". Tap to skip.
- **100+ pets** with mutations (Golden, Frost, Aurora, Crystal, Rainbow, and Shiny from fusion), each with its own income multiplier and look.
- **In-flight bonuses**: golden snowflakes (x2 luck), aurora sky rings (+20% distance), and gifts with coins, food money or a luck potion.
- **32 foods** bought in any order. A better food flies farther and adds luck, and some pets have a favourite.
- **Server-wide events** on a shared clock: Snowfall, Blizzard, Aurora Night, Wind, Golden Hour and Gift Snowfall. Also a daily Lucky Hour and a purchasable Server Luck ladder (x2 … x128).
- **Pet Index** with per-pet and whole-zone rewards, **Zone mastery** milestones, a **7-day login streak** and an **Advent calendar**.
- **Frosty the Pet Wizard**: an NPC who fuses 5 identical pets into the next mutation and levels pets up.
- **A first-time tutorial** guided by in-world beams and glowing buttons (no arrows).
- **Mobile first**: about 80% of players are on phones, so every HUD rect is tested on 667×330 up to desktop, and every button is at least 44 px.

<p align="center"><img src="docs/screens/gift-landing.jpg" alt="The gift box lands in a snow burst" width="760"></p>

## Engineering

The game was built and released in a week, then tuned on live data. The code is organised so a small team can move fast without breaking saves or the economy.

### Rules every system follows

1. **The server is authoritative.** The client only asks ("I released at t", "place pet x here"). The server validates the type, ownership, price, distance and cooldowns, and decides every outcome: landing point, zone, snowflakes passed, pet roll, mutation and cash. Cash is spent before the effect, with no yield in between.
2. **Saved data is sacred.** [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) with session locks. New fields are additive with defaults, and versioned **migrations** (`DataService/Migrations`, unit-tested) bring old saves forward. Studio playtests run on mock profiles that are never saved.
3. **All numbers live in `src/shared/Config/`**, one module per feature: zones, pets, odds, prices, incomes and timings. Gameplay code never hard-codes balance.
4. **Pure logic is separate from Roblox.** `src/shared/Logic/` has no `game` access and is covered by [Lune](https://lune-org.github.io/docs) tests: throw maths, odds, offline income, HUD layout, reveal timing, the reel strip and more.
5. **Honest monetization.** Every paid random item shows its real odds, timers are real, and players in regions that restrict paid random items get a non-random offer (`PolicyService`). The whole game can be finished without Robux.
6. **Bounded.** Per-player rate limits on every remote, capped inventories, pooled effects, pets far from the camera don't animate, and the effect budget was measured with a perf probe.

### Architecture

```mermaid
flowchart LR
  subgraph Client
    C[Controllers<br/>throw camera, pets, weather, VFX]
    UI[React-Lua UI<br/>Screens + Common kit]
  end
  subgraph Shared
    CFG[Config<br/>all numbers]
    L[Logic<br/>pure, Lune-tested]
    N[Net<br/>rate-limited remotes]
  end
  subgraph Server
    S[Services<br/>Throw, PetInventory, Income,<br/>Training, Shop, Events…]
    G[PetGrant<br/>the only writer of new pets]
    D[(ProfileStore<br/>+ migrations)]
  end
  C & UI --> N --> S
  S --> G --> D
  S --> D
  C & UI & S --> L --> CFG
```

- **Auto-loaded services.** `Main.server` loads every module under `Services/` and sorts them by `Priority`. It runs all `Init()`, then all `Start()`, each in its own thread inside a `pcall`. To add a system, add a file; there is no central list to edit. Controllers on the client work the same way.
- **One HUD layout engine.** `Logic/HudLayout` computes every slot (menu, stats, hotbar, event tray, banners) for the screen size and input type, and `tests/HudLayout.spec` checks it on phones, tablets and desktops so nothing overlaps the Roblox thumbstick or jump button.
- **Data replication.** `Data.server[player].Cash(v)` writes and replicates, and the UI reads it with `useDataValue({ "Cash" })`.
- **Economy simulation.** `tests/pacing/` plays the game with the real Config and Logic across seeded profiles (24/7 AFK, 2.5 h a day, every Robux boost). `Pacing.spec` keeps the pacing promises, for example that no free player finishes in under 72 h and that treats stay 3 to 10 minutes of income apart.

```bash
lune run tests/pacing/report     # full pacing table per zone
lune run tests/pacing/rarity     # odds a player sees in each zone
```

### Project layout

```
src/
  game/server/      Main.server + Services/ (auto-loaded) + Lib/PetGrant
  game/client/      Main.client + Controllers/ (auto-loaded)
  shared/
    Config/         every number in the game (one module per feature)
    Logic/          pure rules: ThrowMath, Mutation, EggRoll, HudLayout, PetEconomy…
    Net/            remotes with per-player rate limits
    Source/Features/App/   React-Lua UI: RootUI, Screens/, Common/ kit
    Features/Services/     DataService (ProfileStore), Notify, SoundController, Juice
tests/              56 Lune spec files + the pacing simulator
tools/build/        reproducible Studio build scripts (map contract, plots, training models…)
assets/             UI icons and art, committed animation clips
```

The 3D world (map, biomes, pet meshes, food models) lives in the Roblox place. Gameplay finds it only by name and attribute through a small **map contract** (`ThrowOrigin`, `Zones/Zone<i>`, `Plots/Plot<N>`…), so the map can be rebuilt without touching code.

## Run it

Tools are pinned with [Rokit](https://github.com/rojo-rbx/rokit) (Rojo, Lune, selene, StyLua, Wally).

```bash
rokit install
wally install
sh tools/check.sh          # selene + stylua + rojo build + all Lune tests
rojo serve                 # then connect from Roblox Studio with the Rojo plugin
```

CI runs the same `tools/check.sh` on every push and pull request.

## Credits

Game design, code and direction by **Kirill Jegosin** ([@Ar7ti](https://github.com/Ar7ti)).

Built with a lot of help from AI tools: code with Claude Code, icons and concept art with ChatGPT image generation, and pet meshes with Rodin (Hyper3D). Every piece was then reviewed, tested in Studio and tuned by hand.

Open-source packages: [React-Lua](https://github.com/jsdotlua/react-lua), [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) (via DataServiceTyped), [Promise](https://github.com/evaera/roblox-lua-promise), Networker and [TopbarPlus](https://github.com/1ForeverHD/TopbarPlus) (MPL-2.0).

The code is MIT licensed. The game's name, art and models belong to the author.
