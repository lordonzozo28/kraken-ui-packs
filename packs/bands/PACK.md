# Pack: bands

Per-job button strips for a touch screen. A **band** is a few pages of action tiles for one job:
tap a tile and it uses the ability, casts the spell, or fires the weapon skill. The tiles know the
game's state, so a player sees at a glance what is ready, what is on recast, which weapon skill
closes the skillchain open on the target, and what can magic burst right now.

Read [`KIT.md`](../../KIT.md) first. This pack builds the first shared libraries in it.

![A band's FIGHT page in the headless test host](shots/portrait-fight-page-headless.png)

*The FIGHT page of a ninja band, rendered by the headless harness on a fake game: weapon skill tiles
filling with TP (the pips are 1000 / 2000 / 3000), spell tiles with tool counts and recasts, the
header with page dots and the TP bar with its bonus stripe, a Status box and worn-gear block at the right.*

---

## 1. Goal

A player on a phone can fight a whole battle from the band without opening a game menu or typing,
on any job the band covers, and always knows why a tile did not fire.

## 2. Design rules

These are the rules a player notices. Keep them unless you have a reason.

**Layout**
- A page is a grid of tiles, three rows. Portrait: four or five across. Landscape: a short strip at
  the foot of the game, as many across as fit (about eight on a phone).
- A header row above the grid: the page name, page dots, the TP bar, and one line of status (the
  chain on the target, or nothing).
- Swipe sideways to change page. Pages are ordered by how often they are used in a fight: the first
  page is the one used most while engaged.
- A page that has more tiles than fit flows its extra tiles onto a page of its own right after it
  ("FIGHT 2"). A tile is never dropped.
- Tiles are at least 44 pt. Thumbs must not touch two tiles at once.

**A tile**
- Shows an icon, a short label (two lines at most, shortened from the right, never mid-word if
  avoidable), and in its corners what matters for it: a recast countdown, a count (tools,
  ammunition, charges), a badge.
- States, all visible at arm's length:
  - *ready*: normal.
  - *on recast*: darkened, with the seconds left. Tap buzzes and says "recast 12s".
  - *dim*: not learned, wrong weapon, no pet, not enough of the item. Tap buzzes with the reason.
  - *lit*: the effect it gives is on you now (buff icon present).
  - *armed*: a dangerous tile (a two-hour ability) after its first tap: label reads "Sure?" and pulses
    for four seconds. The second tap within four seconds fires it.
  - *toggle on*: a gear-mode toggle that is on.
- A refused tap always buzzes (`xi.haptic('buzz')`) and prints a reason of one or two words.

**Weapon skill tiles**
- Fill from the bottom with TP (0 to 1000). At 1000 a bright rim. Three pips for 1000 / 2000 / 3000,
  counting the TP bonus of the weapons in hand.
- A weapon skill the weapon in hand cannot use stays in place but dims. It does not disappear: the
  grid must not reshuffle when the player swaps weapons.
- **Closer highlight**: when a skillchain is open on your target and this weapon skill would continue
  it, the tile glows in the result's colour, shows the result's short name as a badge, and draws a
  countdown bar along its foot. The bar is amber while the window is not yet open (the first few
  seconds after the hit), the result colour while it is, red in its last two seconds.

**The chain line**
- While a skillchain is open on your target the header's status reads, for example,
  "Fragmentation 5.0s" (window open, seconds left) or "Fragmentation in 1.4s" (not open yet).

**Magic burst nodules**
- When a skillchain lands on a monster and your main or support job can burst it, half circles rise
  out of the top edge of the band (the foot of the game picture), one per spell you could cast now,
  coloured by element, with the spell tier big ("V", "San") and its name small. They sink when the
  burst window closes.
- At most five at full size; more shrink to fit. Count only what you can cast: the best tier of each
  element's nuke you know and have the level for, plus job specials (helixes, elemental ninjutsu,
  the summoned avatar's magical pacts). Never offer a spell you cannot cast.
- A nodule on recast darkens and shows its seconds; a tap on it is refused.
- A tap **queues** the cast: it is sent once your own weapon skill's animation lock has passed,
  confirmed by the server's "casting starts", re-sent at most three times in total and only when the
  server refused it for a reason that can pass (still busy), never after the window closed. The
  nodule shows its step in place of its name: queued (gold ring), casting (blue), landed (green),
  burst (gold glow), refused (red, with the reason). See the kit's rule 3.

**Readiness, everywhere**
- Every action refuses (buzz, no send) while: its recast runs; a spell is being cast; the animation
  lock after your own ability or weapon skill runs; a status stops it (sleep, stun, petrify, silence
  for spells, amnesia for abilities).
- Your own cast and lock come from the action packet, not timers you guess: category 8 is a cast
  starting or interrupted, category 4 a spell finishing (then a lock of about 2.5 s), categories
  3 / 6 / 14 / 15 an ability or weapon skill (about 1.2 s), 2 a ranged attack (about 1 s), 9 / 12 an
  item or ranged attack starting (about 3.5 s). Measure and adjust these on your own build.

**Pages a band usually has** (per job, as fits)
- FIGHT: weapon skills, the job's damage abilities, the spells used most in combat.
- BUFFS: self and party buffs, with their lit state.
- HEAL or SUPPORT: cures, removals, raises. Self-target spells target yourself without a cursor.
- MAGIC: nukes by element, when the job has them.
- PET: pet commands, the pet's own moves and their timers, when the job has a pet.
- GEAR: toggles and modes of the player's gear profile (see section 5).

## 3. Hooks (where it plugs in)

| Need | Upstream | Kraken UI | Fallback without Kraken UI |
|---|---|---|---|
| Draw the band | ImGui draw list in `d3d_present` | `xi.panel.page(name, draw_fn, 5)`, `xi.panel.remove(name)` | An ImGui window docked to the bottom of the screen, resizable |
| Is my page shown | n/a | `xi.panel.current()` | Always yes |
| Orientation | `xi.ui.screen()` | `xi.panel.landscape()` | Width greater than height |
| Feedback | n/a | `xi.haptic('tick'/'buzz')` | Nothing; the printed reason is enough |
| Act | `/ja`, `/ma`, `/ws`, `/pet`, `/ra`, `/item` through Ashita's command queue | same | same |
| Know what happened | `packet_in` 0x028 (action), 0x029 (action message) | same | same |
| Game state | Ashita memory manager: party (HP/MP/TP), player buffs, entity status, recast timers, inventory and equipment, abilities and spells known | same | same |
| Names to ids | DAT resources through Ashita's resource manager | same | same |

Register the band's page only while the player is one of the band's jobs, and withdraw it on job
change, so two bands never stack.

Controller (optional, Mac and tablets): hold left trigger to put the first row on the controller's
buttons, right trigger for the second, both for the third; D-pad left, up, down, right then face
west, north, south, east, left to right. Shoulder buttons with a trigger turn the page. Only the page
that `xi.panel.current()` returns takes the controller, and only while a trigger is held, so the
game keeps its own controls otherwise. Not on a touch-only phone.

## 4. Data it needs

Build these as data files, one table each, with their source and the date you took them in a comment
at the top. Do not copy another project's tables without checking its licence.

| Table | Shape | Where it comes from |
|---|---|---|
| Weapon skill properties | `['Name'] = { 'Prop1', 'Prop2', ... }`, plus action id | A public game reference (the community wikis list each weapon skill's skillchain properties). Ids from the game's own resource DATs in the player's install. |
| Chain rules | open property + close property -> result and level | Same public references; the rules are short and well documented. Light / Darkness are level 3, the two-element results level 2, Radiance / Umbra level 4. |
| Burst elements | result -> elements that burst it | Same. |
| Chain-capable spells, pet moves, monster moves | action id -> properties | Same, plus the player's resource DATs for ids. |
| TP bonus | weapon name -> bonus | Public references. Keep it short; it is only for the TP bar's stripe and the pips. |
| Job pages | per job: pages of tile specs (below) | Written by the player or their assistant. Ship sensible defaults. |
| Icons | name -> image | The player's own icon set, or generated art. Fallback: two letters from the name (`Blade: Chi` -> `BC`). Do not ship the game's own icons. |

**Tile spec** (what a job page is made of):

```lua
{ t = 'ja',  n = 'Berserk' }                    -- job ability
{ t = 'ja',  n = 'Mighty Strikes', sp = true }  -- two-press
{ t = 'ma',  n = 'Cure IV', tgt = '<me>' }      -- spell, explicit target
{ t = 'ws',  n = 'Savage Blade' }               -- weapon skill, fixed
{ t = 'top', list = function(st) ... end }      -- the best weapon skill now (wide tile)
{ t = 'pet', n = 'Fight', needs_pet = true }    -- pet command
{ t = 'item', n = 'Echo Drops', tgt = '<me>' }  -- item, shows the count
{ t = 'ra' }                                    -- ranged attack, shows ammo left
{ t = 'lac', cmd = 'toggle Tank', label = 'Tank', on = function(st) ... end }  -- gear profile toggle
{ t = 'fn',  label = 'Custom', fn = function(st) ... end }                  -- anything else
-- any field may be a function of the frame state `st`; any tile may have `span = 2`
```

The **frame state** `st` is built once a frame (scanned at most five times a second) and passed to
every tile: `now, tp, mpp, buffs, target, engaged, pet, sub, main_w, sub_w, range_w, tp_bonus,
chain, items`.

## 5. Gear profile toggles (optional)

If the player uses a gear-swap addon that takes commands (LuAshitacast's `/lac fwd <words>` or
GearSwap's `//gs c <words>`), the GEAR page holds that profile's toggles and modes. The band cannot
read the profile's state, so it mirrors what it sent: explicit on and off commands where the profile
has them, saved per job, sent again after the profile reloads on job change. A toggle tile is lit
while the band believes it is on. Never edit the player's profile files.

## 6. Architecture

Build it as shared libraries plus thin per-job bands. The libraries are the kit's section 4.

```
addons/libs/
  xi_util.lua         game reads, send, haptic, chat
  xi_actions.lua      0x028 parser; own cast/lock tracker
  xi_skillchains.lua  data + rules (big table; generated or hand-built)
  xi_chain.lua        chain state per monster
  xi_wsready.lua      TP fill, closer bars, chain line text
  xi_mb.lua           what you can burst now, for a landed skillchain
  xi_burst.lua        the nodules: draw + tap
  xi_burstq.lua       the burst queue (send after lock, confirm, bounded retry)
  xi_skin.lua         tile drawing, colours, elements
  xi_icons.lua        name -> icon, letters fallback
  xi_band.lua         frame state, readiness, tiles, pages, header, swipe
addons/<band>/<band>.lua   one per job family: its pages as tile specs, nothing else
```

`xi_band` is loaded once per band (each band has its own Lua state in this host), so it keeps its
state on its own table, not in globals.

**Skillchain tracking**, the heart of the closer highlight and the nodules:

- Feed every parsed 0x028 to the tracker. A weapon skill or chain-capable move that hits a monster
  opens a chain on that monster with its properties. A skillchain message on a target records the
  result, its level and the step.
- The window opens a few seconds after the hit (about 3) and lasts several seconds, one second shorter
  for each further step (about 3 to 10 s after an opener). Measure on your build; keep the numbers in
  one place.
- A chain closes at level 4, or after the sixth step, and cannot be continued.
- Anyone's actions count: party members', trusts', pets'. The monster's own TP moves do not open a
  chain for the player.
- Clear a monster's chain on its death, all chains on zoning.

## 7. Steps

Each step ends with a check you can run. Do not start the next step until it passes.

1. **Harness and fake game.** Get the upstream addon harness running a trivial addon. Write a fake
   game: scripted party values, buffs, recasts, equipment, and a way to inject 0x028 and 0x029
   packets from a table. *Check:* a test addon prints the fake TP and receives an injected packet.
2. **`xi_actions`.** Parse 0x028 fully (every target, every action). Track your own cast and lock.
   *Check:* unit tests on recorded packets: a multi-target spell, a multi-hit weapon skill, a cast
   interrupted, a ranged attack. Lock values match the table in section 2.
3. **Skillchain data and rules.** Build the tables of section 4 with their sources. *Check:* every
   pair in the rules table gives the documented result; ten well-known two-step and three-step
   chains give the right result and level; a level 4 result reports closed.
4. **`xi_chain`.** *Check:* inject an opener on monster A and a closer 4 s later: one skillchain,
   right result, burst elements right; a closer at 1 s is too early; at 15 s too late; a chain on
   monster B does not show on A; zoning clears all.
5. **`xi_util` and `xi_band` core**: frame state, readiness, `ja/ma/ws/pet/item/ra` senders that
   refuse with a reason. *Check:* with the fake game: each refusal case in section 2 refuses with the
   right word and sends nothing; a ready action sends exactly one command.
6. **Tiles and pages**: drawing, states, the header, swipe, overflow to "FIGHT 2". *Check:* headless
   render of one page in each state matches the rules (compare to the shot above for density); a
   page of 17 tiles becomes two pages with nothing lost; every tile is at least 44 pt on a 466 pt
   wide screen.
7. **Weapon skill tiles**: TP fill, pips with bonus, dim when the weapon lacks it, closer glow,
   countdown bar colours. *Check:* scripted chain on the target: the right tiles glow, the bar is
   amber, then the result colour, then red in the last 2 s, then gone.
8. **Two-press** for dangerous tiles. *Check:* one tap arms ("Sure?"), a second within 4 s fires
   once; a second after 4 s re-arms and does not fire.
9. **Burst**: `xi_mb`, `xi_burst`, `xi_burstq`. *Check:* a landed Fusion offers fire and light
   spells the fake job knows, at the best tier its level allows, nothing else; a tap during your own
   weapon skill's lock waits for the lock; a refusal "still casting" retries, a refusal "out of
   range" does not; never more than three sends; nothing sends after the window.
10. **First real band.** One job family with all its pages as tile specs. Register only while on
    that job. *Check:* headless: switching job withdraws the page; the off test (kit rule 7) passes.
11. **Landscape and controller** (optional). *Check:* headless at a landscape size: the strip
    reflows to one row group, nothing overlaps the game's own touch zones; controller: with a
    trigger held, each button maps to the tile shown under it.
12. **Live.** Walk the checklist below in the game.

## 8. Done when

**Headless** (tiers 1 and 2): every check in section 7 passes with no Lua errors, and
`/addon prof` in a fight scene shows the band under 1 ms a frame.

**Live** (tier 3), on a phone, on the band's job:

- [ ] Every tile on every page fires what it says, once per tap.
- [ ] A tile on recast shows its seconds and a tap on it buzzes without sending.
- [ ] While casting, every spell tile refuses; the moment the cast ends they work again.
- [ ] With 1000 TP the weapon skill tiles show a full fill and rim; at 2000 two pips.
- [ ] A party member opens a skillchain on your target: your closing weapon skill glows with the
      result's name, the bar runs amber then coloured then red, and the header shows the countdown.
- [ ] Close it: the skillchain lands, and burst nodules rise with only spells you can cast now.
- [ ] Tap a nodule during your weapon skill's animation: it waits, then casts, then shows landed or
      burst.
- [ ] A two-hour ability needs two taps; one tap alone, then waiting, sends nothing.
- [ ] Change job: the old band's page is gone, the new job's band appears (or none).
- [ ] Unload the band: the game draws exactly as before.

## 9. Things to leave out

- Do not send weapon skills or spells by building packets. Use the commands a player could type.
  (Some games refuse a melee weapon skill while not engaged; surface that as a refusal with its
  reason, and let the player engage.)
- Do not auto-fire anything. A tap is the only trigger.
- Do not read or write the player's gear profile files.
