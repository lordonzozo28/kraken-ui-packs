# Pack: everyday pages

Native pages for the game's everyday windows, so a player on a phone can play a whole evening
without the game's own interface: status, equipment, items, magic and abilities, travel, progress
(missions, quests, key items), party and trusts, chat, shops and trade. The game's windows were made
for a mouse and a 4:3 monitor; these pages are made for a thumb.

Read [`KIT.md`](../../KIT.md) first. This pack builds `xi_ui_page`, the frame every full-screen page
in Kraken UI uses, and the **menu router** that decides, for each game window, whether a native page
takes it.

---

## 1. Goal

Every piece of information and every action in the everyday windows is reachable from a native page,
and when a window has no page yet the player is never stranded: they get the game's own window,
named in plain words, with a way back.

## 2. Design rules

**Parity, not replicas**
- Parity means all the information and all the actions are reachable. It does not mean one native
  window per game window. Combine where a player would: missions, quests, key items and currencies on
  one Progress page with tabs; magic and abilities by purpose, not by the game's categories.
- Organise by the player's journey: talk and commands (instant, with the system keyboard and
  dictation); check my stuff; where am I in the game; **travel** (the most important); fight; town.

**Native first**
- If the platform already has a component (keyboard and text fields, menus, search fields, lists,
  sheets, alerts, symbols, materials, haptics, larger text, reduced motion) and it can sit over the
  game view, use it. Draw in ImGui only what the platform has no equivalent for: the HUD over the 3D
  picture (target plate, party rows, buff chips, chat, recast and TP rings).
- Every native piece has a switch that falls back to its drawn version.

**Look**
- One set of design tokens for colour, type, spacing (4 pt grid), corner radii, elevation, motion
  (springs) and haptics. No surface picks its own.
- Flat surfaces, platform materials, no home-made gradients. Rare and Exclusive as icons, not words.
- Minimum touch target 44 pt (40 on a very narrow cover screen). Contrast 4.5:1 in every theme.
- Self-target spells (cures) must be easy: one tap casts on yourself, never through the game's
  target cursor. Cures near the top.

**The page frame** (every page)
- A title, Back, optional tabs, optional action buttons, a loading state and an empty state with a
  sentence saying why it is empty.
- The page draws only inside the rectangle the frame gives it.

**The never-leak rule**
- A game window the router cannot read with real row text goes to the game's own window, shown as
  it is with a Back pill, and logged. Never invent row names ("Choice 3").
- A window with no page yet: a sheet names it in friendly words (a table of names, never the
  internal one), says "This screen still uses the original menus", and offers Open / Always open /
  Close.

**Safety**
- Every page draws under a guard. An error is logged once; after three, the page is off for the
  session and a designed fallback takes its place. Never an error on screen.
- If the whole layer fails three frames running, go to a safe mode (fewer pictures, no motion) and
  say so in a banner.
- Off is off: with the layer turned off, the game draws exactly as before.

## 3. Hooks

Native pages act on the game in two ways only: **the commands a player can type** (`/ma`, `/ja`,
`/equip`, `/item`, `/attack`, `/lockstyleset`, ...), and **driving the game's own windows** the way a
player would (open a menu, move to a row, press confirm). Neither builds a packet.

| Need | Kraken UI host call (guard each) | Fallback on plain upstream |
|---|---|---|
| Which game window is in front, and its rows | a menu model: window name (the game's short internal name) plus rows with their text and state | Read Ashita's memory for the open menu name; no rows: show the game's window |
| Press a row, open a menu by name, hold the game's window hidden while driving it | menu driver calls (press, open, hold) | The game's own window |
| Claim a window (draw ours instead) | `claim(name)`: the game window stays logically open but is not drawn | Not available: pages are opened from the hub only |
| Keyboard, dictation, search fields | native text input bridged to the chat line | ImGui text input |
| Full-screen page area | `xi.panel` drawer / float page | An ImGui window |
| Data the game does not keep in memory (quest names, zone names) | the player's own DAT files through the resource manager | Show ids |

If you add a host call, write its contract into this table: inputs, outputs, what happens when the
game is in a state it does not expect, and the fallback.

## 4. Data

| Data | From |
|---|---|
| Inventory, equipment, bags, key items, currencies | Ashita memory manager (inventory, player) |
| Spells and abilities known, recasts | memory manager plus resource manager for names and icons |
| Missions and quests | the game's memory where readable; names from the player's own DAT files; a table you build from a public reference for what cannot be read, with source and date |
| Travel destinations (home points, survival guides, teleports) | the game's own warp windows, read through the menu model |
| Window names | a table: internal 8-letter name -> friendly name -> page (or none). Grow it as you meet windows. |

## 5. Architecture

```
addons/libs/
  xi_ui_tokens.lua     colours, type, spacing, radii, elevation, motion, haptics
  xi_ui_page.lua       THE frame: spec(ctx) -> { title, back, tabs, tab, actions, state, empty },
                       draw(ctx, dl, rect), handle(ctx, rect) -> nil | 'menu' | 'close'
  xi_ui_router.lua     model (host's menu model) -> classify by structure (list, yes/no, number,
                       shop, warp list...) -> route (override page | archetype page | original) ->
                       log every decision
  xi_ui_<page>.lua     one file per page; each registers with the hub under a pcall
addons/fullui/fullui.lua   the hub: page registry, the menu, the guard, safe mode
tools/preview/
  run.lua              headless runner: fake game, scenarios, taps, records
  gallery.sh           every page × 4 screen shapes, a tap on every control, a contact sheet
```

**Archetypes before hand-built pages.** Most game windows are one of a few shapes: a list to pick
from, yes/no, a number, a list with prices, a list of places. Build one page per archetype that any
window of that shape can use, then add hand-built pages only where a player would want more (Items,
Equipment, Travel).

## 6. Steps

1. **Tokens and frame.** *Check:* a sample page renders in the headless runner at four shapes
   (narrow and wide, portrait and landscape) with title, tabs, empty state; every control is at
   least the minimum size.
2. **Hub and guard.** *Check:* a page that throws is left out after three errors, the others keep
   working, the log has one line.
3. **Router with the never-leak rule.** *Check:* scripted windows of each archetype route to the
   right page; a window with no row text goes to the original with a Back pill; every decision is
   logged.
4. **Archetype pages**: list, yes/no, number, priced list, places. *Check:* tap tests on each.
5. **Journey pages**, one at a time, each with scenarios: Status, Equipment, Items (drop, sort,
   move by driving the game's own window), Magic and Abilities by purpose (with a one-tap self cast),
   Travel, Progress, Party and Trusts, Chat with the system keyboard.
6. **The off test.** *Check:* with the layer off, the frame the game draws is identical to a build
   without it.
7. **Acceptance run** (below).

## 7. Done when

**Headless:** the gallery renders every page at four shapes with zero errors, and a tap on every
control lands on that control (no zone over another).

**Live: the zero-fallback evening.** Log every moment the player was left with the game's own
interface (a window shown raw, rows lifted without a page, or an open that failed). A run passes
only with **zero** such moments. Typing a slash command by hand or turning the layer off does not
count as a pass.

- [ ] Sign in, arrive in a zone, read and answer a tell by typing and by dictation.
- [ ] Open Status, Equipment, Magic, Abilities, Items, Map, Progress, Config: all native.
- [ ] Talk to an NPC with a choice menu; warp by home point; buy and sell at a shop.
- [ ] Drop an item and sort the inventory: nothing of the game's window flashes up.
- [ ] Trade a player; check a bazaar; use the delivery box.
- [ ] Change job, set a lockstyle and an equipment set.
- [ ] Join a party, fight, cure a party member in one tap, lot and pass on treasure, leave.

The log's report lists every fallback by window, where it came from and how long the player was in
it. The top of that list is the next work.

## 8. Things to leave out

- No packets. Not even for convenience (auction searches, warps): drive the game's window instead.
- Do not replicate a window pixel for pixel. Do not show internal window names to the player.
- Do not block the game's own window when your page fails; fall back to it.
