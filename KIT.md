# The Kraken UI extension kit

Read this before any pack. It describes where a Kraken UI feature plugs in, so features built from
different packs, by different people, share one screen without fighting over it.

Kraken UI is a layer of Lua addons on XI on Anything's addon host. The host runs Ashita v4 and
Windower 4 addons unmodified, each in its own LuaJIT state, and draws their ImGui over the game
(upstream `docs/addons.md`). Kraken UI adds a small native surface for touch screens on top of that.
Everything below is either **upstream** (in XI on Anything today) or **Kraken UI** (in the Kraken UI
host build). Every pack must still load, and degrade to a plain ImGui window, on an upstream build
that lacks the Kraken UI calls.

## 1. Layers, from the bottom

| Layer | Owns | You touch it through |
|---|---|---|
| Game | the recompiled client | nothing directly |
| Addon host (upstream) | Lua states, events, ImGui overlay, input, packets, DAT resources | Ashita v4 API, `xi.*` natives in `host/addons/lua_xi.c`, `host/addons/lua/xi.lua` |
| Panel host (Kraken UI) | the area of the screen that is not the game picture: who draws there, haptics, safe areas, orientation | `xi.panel.*`, `xi.platform()`, `xi.haptic()` |
| Shared libraries (Kraken UI) | game reads, the action packet, skillchains, tiles, themes | `require('xi_<name>')` from `addons/libs` |
| Features | bands, pages, gear builder | one addon or one library each |

A feature talks only to the layer directly under it, plus the shared libraries. It never reaches into
another feature's state.

## 2. Host calls a feature may use

Always guard Kraken UI calls: `if xi and xi.panel and xi.panel.page then ... end`.

**Upstream (always there)**

- Ashita events: `d3d_present` (draw), `packet_in` / `packet_out`, `command`, `load` / `unload`.
- ImGui through Ashita's `imgui` module; draw lists for custom drawing.
- `xi.ui.screen()`, `xi.ui.wants()` (does ImGui want the pointer or keyboard), textures from files.
- `xi.input.pad()`, `xi.input.pad_row(...)` and friends: the controller as the game sees it.
- The headless addon harness: `host64 --addon-harness <script>`. Every pack's tests start here.
- `/addon prof`: per-addon frame cost. A feature that costs more than 1 ms a frame is a bug.

**Kraken UI (guard these)**

| Call | What it does |
|---|---|
| `xi.panel.page(name, draw_fn, priority) -> ok` | Offer a page for the panel area. The host shows one page at a time; the player swipes between offered pages. `draw_fn(dl, x, y, w, h)` is called with the rectangle you own this frame. |
| `xi.panel.remove(name)` | Withdraw your page (job change, unload). |
| `xi.panel.current() -> name` | The page the player is looking at. Only that page may take controller input. |
| `xi.panel.landscape() -> bool` | Landscape layout: the panel is a short strip over the game's foot instead of a block under it. |
| `xi.platform() -> 'ios' \| 'mac' \| ...` | For the few rules that differ by device (a touch phone has no triggers). |
| `xi.haptic('tick' \| 'buzz' \| 'thud')` | Light feedback. `buzz` means refused. Never haptic on every frame. |

If a pack needs a host call that is not on this list, it must say so in its **Hooks** section, give
the call's exact contract, and give the fallback when the host lacks it.

## 3. Rules every feature follows

1. **Own only your rectangle.** Draw inside what `draw_fn` gives you. Never make a touch zone that
   overlaps another feature's; ImGui gives the first-made zone the tap, players expect the topmost.
2. **Refuse visibly.** An action that cannot go now (on recast, mid-cast, wrong job, out of range)
   buzzes and says why in one or two words. It never silently does nothing, and it never queues forever.
3. **One send per tap.** A tap sends at most one command. Anything that retries does so at most a fixed
   small number of times, only on an explicit refusal from the server, and never after the moment
   has passed. No loops, no timers that send.
4. **Read the game, do not guess.** State comes from the game's memory (Ashita's memory manager) and
   its packets. A value you cannot read is shown as unknown, not invented.
5. **No packet building in UI code.** UI features act by issuing the same commands a player could type
   (`/ja`, `/ma`, `/ws`, `/item`, `/equip`). Packet *reading* is fine.
6. **Per job, per character, on disk.** Anything the player customises is saved under
   `config/addons/<feature>/<character>/`, never in the addon's own folder, so updates do not wipe it.
7. **Off means off.** With the feature unloaded, the game and every other feature draw exactly as
   before. Write a test for this.
8. **Cheap per frame.** Scan memory at most five times a second; cache everything else. No allocation
   in the draw path that you can avoid.
9. **Plain look.** Flat surfaces, the platform's own materials and type sizes, a 44 pt minimum touch
   target, contrast of at least 4.5:1. No home-made gradients. Icons over text where the icon is clear.

## 4. Shared libraries

Packs reuse these instead of writing their own. Each is one file in `addons/libs`, returns a table, and
has no global state. A pack that needs one which does not exist yet builds it first, as its own step,
with its own tests, so the next pack finds it.

| Library | Purpose | Built by |
|---|---|---|
| `xi_util` | Game reads: me, target, party, buffs, pet, equipment, known spells and abilities, recasts. Chat output, haptics, command send. | bands |
| `xi_actions` | Parse the action packet (0x028) fully: every target, every action. Your own cast and animation lock from it. | bands |
| `xi_skillchains` | Every weapon skill, chain-capable spell, monster and pet move by action id with its skillchain properties; the chain rules table; burst elements per skillchain. | bands |
| `xi_chain` | Skillchain state per monster from parsed actions: open, closable, closed, burst window. | bands |
| `xi_skin` / `xi_theme` | Colours, fonts, element colours, the tile drawing primitives, light and dark themes. | bands |
| `xi_icons` | Name to icon lookup for spells, abilities, weapon skills, items, with a letters fallback. | bands |
| `xi_band` | The tile and page layer for action strips. | bands |
| `xi_ui_page` | The frame for full-screen native pages: title, back, tabs, actions, empty and loading states. | everyday-pages |

## 5. Testing contract

Every pack ships checks in three tiers:

1. **Unit**: pure Lua, run with plain LuaJIT. Data tables, rules, parsers.
2. **Headless**: the addon harness with a fake game (scripted memory and packets). Draws to an
   offscreen surface; taps are injected; output is a log and a PNG.
3. **Live**: a short list of things a person checks in the game, written so that a player can tick
   them without reading code.

A pack is done when tiers 1 and 2 pass with no errors and tier 3 has been walked once.

## 6. Making it game-agnostic

The kit is written for XI on Anything, but the shape travels: a panel host that hands out
rectangles, shared read-only game state, features that act only through player-typable commands. If
you port a pack to another game, keep sections 2 and 3, and replace the libraries in section 4 with
that game's equivalents.
