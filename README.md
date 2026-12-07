# R'lyeh UI — Lovecraftian Modular UI Suite for WoW: Forever (Interface 16001)

A zero-external-dependency World of Warcraft: Forever UI replacement and quality-of-life suite built around **Cthulhu & the Lovecraftian Mythos**, inspired by **EllesmereUI**, **ForeverUI**, **Ultimate Forever UI**, **ElvUI**, and **Leatrix Plus**.

## Installation

1. Extract `RlyehUI/` into your WoW Forever AddOns directory:
   `World of Warcraft\_forever_\Interface\AddOns\RlyehUI\`
   *(Verify that `RlyehUI.toc` sits directly inside `Interface\AddOns\RlyehUI\` — not nested in an extra folder.)*
2. Completely restart the WoW Forever client if it was running when you added the folder.
3. Enable **R'lyeh UI** on the Character Select AddOns menu.

## Slash Commands

| Command | Action |
| --- | --- |
| `/rlyeh` (or `/cthulhu`, `/cui`, `/rui`) | Open the 11-tab **Eldritch Grimoire** customization studio |
| `/rlyeh move` | Toggle **Astral Unlock Mode** (drag, snap grid, arrow-nudge, parent anchor) |
| `/rlyeh hub` | Open the **Necronomicon Information Hub** (Stats, Account Gold, Forever Dungeon Atlas, Waymarks, Notes) |
| `/rlyeh keys` | Toggle **Quick Hover-Bind** mode on action buttons |
| `/rlyeh theme <name>` | Instant theme swap (`rlyeh`, `carcosa`, `nyarlathotep`, `innsmouth`, `azathoth`) |
| `/rlyeh probe` | Print WoW Forever build, project ID, and secret-value API diagnostics |
| `/rlyeh errors` | Print internal guarded-module error log |
| `/rlyeh reset confirm` | Reset active profile to defaults |

## Core Features

- **5 Lovecraftian Mythos Themes + Full RGBA Overrides**: Sunken R'lyeh (Abyssal Teal), Yellow Sign of Carcosa (Imperial Gold), Crawling Chaos (Nyarlathotep Crimson), Deep Innsmouth (Seafoam Fog), Dreamlands of Azathoth (Astral Violet). Switch border styles, custom TGA status bar textures, fonts, and Tentacle Corner ornaments live without `/reload`.
- **Astral Unlock Mode (`/rlyeh move`)**: Fullscreen snap grid (`16`/`32`/`64`px), magnetic edge snapping, X/Y precision inputs, Scale slider, parent-child anchoring, arrow-key nudging, and right-click reset.
- **Secret-Safe Unit & Cast Bars**: Built from the ground up for WoW: Forever's 12.1.5 secret-value rules (`StatusBar:SetMinMaxValues`/`SetValue` + guarded `SetFormattedText` without illegal Lua arithmetic on secrets). Includes 3D portraits, class resource pips, threat glow, combat eye, and a toggleable **Sanity Vignette**.
- **Top & Bottom Info DataBars (15 Information Runes)**: Freely assign Zone, Coordinates (1-click map pin), Account-wide Gold, Bag Space + Junk Value, Armor Durability, XP/Rep, FPS/Latency, Clock, Combat Stats, Session XP/hr, Social, Professions, Mail, Forever Ruleset, and Info Hub to 3–9 slots on either strip.
- **Necronomicon Information Hub (`/rlyeh hub`)**: 5-tab command panel featuring full character stats & resistances, account gold ledger, searchable 33-entry WoW Forever Dungeon & Raid Atlas (including Hall of Thanes, Ruins of Lordaeron, The Drowned City, Blackmaw Hold, Barrow Deeps, Hyjal Summit), persistent Eldritch Waymarks, and character/account Field Notes.
- **16+ Toggleable QoL Tools**: Auto-Sell Gray Junk, Auto-Repair (personal/guild), Fast Auto-Loot, Auto-Quest (Shift pauses), Skip Cinematics, Auto-Fill DELETE, Class Trainer Train All, Quiet UI Errors, Item Level PaperDoll overlays, Flight Path Timer & Recorder, OOC Pet Reminder, and more.
- **Portable `RLYEH1:` Profile Strings**: Share complete configurations cleanly between characters, guildmates, and the `rlyeh_ui_studio.html` interactive designer.
# RylehUi
