# Pack: gear builder

Gear sets and the rules for when to wear them, edited on the phone. Today a player's gear-swap
behaviour lives in a long Lua profile per job. Gear Builder turns it into three things you can see
and change with your thumb: **sets**, **rules**, and **toggles / modes**, run by one generic engine
profile that is the same file for every job.

Read [`KIT.md`](../../KIT.md) first. A band (the bands pack) can bind tiles to sets, toggles and rule
groups, but this pack does not need it.

| Rules | Flow | Try it |
|---|---|---|
| ![Rule list](shots/rules.png) | ![Flow canvas](shots/flow.png) | ![Try it](shots/try-it.png) |

*Design mockups. The flow canvas and the rule list are two views of the same data; Try it shows which
rules fired for an action and why the others did not, answered by the real engine.*

---

## 1. Goal

A player can see, test and change what they wear for every action on a job, on the phone, without
editing Lua, and nothing they do can leave them worse off than their existing profile.

## 2. Design rules

**The model**
- **Sets**: reusable, tagged gear sets. A set lists up to 16 slots; a slot it leaves out keeps what is
  worn. Tags (`nuke`, `idle`, `overlay`) are for finding sets, not for logic.
- **Rules**: an ordered list, read top to bottom like a firewall. A row is:
  - **WHEN**: the moment. idle, engaged, resting, precast, midcast, ability, weapon skill, ranged
    (pre and mid), item, pet.
  - **MATCH**: which action. Anything; a name; a family (every spell whose name starts with "Aspir");
    a skill (Elemental Magic); a type.
  - **CONDITIONS**: all must hold. A toggle, a mode or a mode's tag, a buff, MP% / HP% / TP, status,
    support job, an item worn, the target's distance, day and weather against the spell's element,
    the pet; combined with `not`, `any`, `all`.
  - **THEN**: the sets to put on, in order; optionally weapons borrowed for this action only; a note.
  - Every matching row applies, later over earlier. That is how layering works (nuke, then burst
    pieces on top, then the waist piece).
- **Groups**: a named run of rows. A *first match* group applies only its first matching row (the
  `if / elseif` chain of a hand-written profile). Any group can be switched off at runtime.
- **Toggles** (on / off) and **modes** (one value of a list). A mode value may carry a weapon set,
  tags rules can test (`melee`, `dual wield`), what it needs (a support job) and the value it falls
  back to when that is lost.

**Screens**
1. *Sets*: search, tag chips, cards showing which slots each set fills and how many rules use it.
2. *Set editor*: the 16 slots in the game's equipment-screen order; "keeps what's on" for empty
   slots; "Fill from what I'm wearing"; the rules that use this set; ownership checks.
3. *Rules*: sections by moment; each row shows number, name, MATCH chip, CONDITION chips, THEN sets,
   an on/off switch. A coloured bar marks a first-match group. Drag to reorder.
4. *Rule sheet*: edit one row. WHEN chips, MATCH as a segmented control, "+ Add condition", THEN.
5. *Flow*: the same rules as a top-to-bottom node graph per moment (Precast, Midcast, Aftercast as
   lanes; rule cards; set chips at the ends; curves port to port). Editing a node edits its row. Cards
   never overlap; test it.
6. *Try it*: pick an action and a situation (toggles, weapons, day and weather, distance). Shows the
   rules that fired in order, the ones that did not **with the reason**, and the resulting gear slot
   by slot, coloured by the rule that put it on. The answer comes from the engine itself, never from
   a second implementation in the UI.

**Safety**
- The player's existing profile is the default for every job and is **never written to**.
- The rules file is data only. It is loaded in an empty environment and cannot call anything.
- If the rules file fails any check, the engine loads the job's own profile instead and prints one
  line saying why.
- Every save is checked before it is written; the previous file is kept for one-tap revert.

## 3. Hooks

| Need | Where |
|---|---|
| Swapping gear | A gear-swap addon that runs Lua profiles per job and exposes handlers per moment. Upstream runs Ashita's LuAshitacast unmodified; Windower's GearSwap works the same way. The engine is a profile for it. |
| Turning it on for one job | After the job's own profile loads on a job change, send `/lac load <EngineProfile>` (one command, once). Switching back is `/lac load` or a job change. No profile edits. |
| Commands from the UI and bands | `/lac fwd <words>`: each toggle's words, each mode's words and values, `group <key> on|off`, `set <name>` (equip now), `status` |
| Editor UI | A Kraken UI full-screen page (`xi_ui_page` frame, see the everyday-pages pack) or an ImGui window on plain upstream |
| What the player owns | An item export (name, augment string as the gear addon matches it) from an inventory addon, read from the player's own data folder |

## 4. Data

**The rules file**, one per job, in the character's gear-addon folder under `builder/`:

```lua
return {
  format = 1, job = 'BLM',
  toggles = { { key = 'MagicBurst', label = 'Magic Burst', cmd = { 'mb' }, default = false } },
  modes   = { { key = 'Stance', label = 'Weapons', cmd = { 'weapon' }, default = 'auto',
                values = { { key = 'auto', label = 'Auto', set = 'W_auto' },
                           { key = 'club', label = 'Club', set = 'W_club', tags = { 'melee' } },
                           { key = 'dw', label = 'Dual wield', set = 'W_dw', tags = { 'melee', 'dw' },
                             needs = { k = 'subjob', any = { 'NIN', 'DNC' } }, fallback = 'club' } } } },
  groups  = { { key = 'midcast', label = 'Midcast by spell', pick = 'first' } },
  sets    = { Idle = { tags = { 'idle' }, items = { Head = 'Some Hat', Back = { Name = 'Some Cape', Augment = '...' } } } },
  rules   = {
    { id = 'r01', label = 'Idle', when = { 'idle', 'resting' }, equip = { 'Idle' } },
    { id = 'r02', label = 'Refresh under 51% MP', when = { 'idle', 'resting' },
      cond = { { k = 'mpp', op = '<', v = 51 } }, equip = { 'RefreshIdle' } },
    { id = 'r15', label = 'Aspir', group = 'midcast', when = { 'midcast' },
      match = { { k = 'family', is = 'Aspir' } }, equip = { 'Dark', 'Aspir' } },
  },
}
```

Condition kinds to support: `toggle, mode, mode_tag, buff, mpp, hpp, tp, status, subjob, worn,
dist, obi (day/weather vs element), skill, name, family, pet, time, not, any, all`. Add kinds as data,
never as code in the rules file.

**The switch file**, one per character: `{ BLM = 'builder' }`. A job left out runs its own profile.

**Augments**: write augmented items exactly as the gear addon matches them, copying the augment
string from the player's item export. Never invent an augment. When the player owns several
augmented copies of an item, the editor must not offer the bare name.

## 5. Architecture

```
<gear addon folder>/<character>/
  EngineProfile.lua        the engine: generic, same file for every job
  builder/switch.lua       which jobs use it
  builder/<JOB>.rules.lua  data only
addons/libs/
  xi_gb.lua                read, check, write, revert the rules data (shared by the page and bands)
  xi_ui_gearbuilder.lua    the page: Sets / Rules / Flow / Try it
tools/
  mock_gearaddon.lua       an offline stand-in for the gear addon (EquipSet, the action and player
                           objects, the chat queue), so the engine runs in plain LuaJIT
  equiv.lua                runs a hand-written profile and the engine side by side over a scenario grid
```

**Engine**, on load: read the switch file; read the job's rules with an empty environment; check
everything (format, job, every set's slots and items, every row's WHEN, conditions, groups and set
names, every mode's sets); on any failure load the job's own profile, copy its handlers in, run its
load hook, print one line. Each handler makes one pass over its moment's rows, in order, and applies
each match through the gear addon's own equip call. It also keeps: borrowed weapons come back at the
next default, a mode value that lost what it needs drops to its fallback once.

## 6. Steps

1. **Mock gear addon.** *Check:* a small hand-written profile runs in plain LuaJIT against the mock
   and reports what it would wear for an idle, a cast and a weapon skill.
2. **Engine reads and checks.** *Check:* five fallback cases all wear what the job's own profile
   wears: switched off, no rules file, a set with a bad slot name, a rules file that tries to call a
   function, a broken switch file.
3. **Engine runs rules.** *Check:* a three-row layering example and a first-match group give the
   expected slots; a borrowed weapon returns at the next idle.
4. **Equivalence.** Translate one of your real profiles into a rules file by hand or with an
   importer. *Check:* `equiv.lua` over a grid of toggles × modes × day/weather × distance × support
   job × spells, abilities and weapon skills reports **0 differing slots**. Then turn one rule off
   and confirm the harness reports differences (it can see changes).
5. **Try it**: the engine answers "what fired, what didn't and why, what you'd wear" as data.
   *Check:* the answer for three situations matches step 4's harness.
6. **Read-only page**: Sets, Rules, Flow, Try it over the real file. *Check:* headless renders at a
   phone's cover and inner sizes, both orientations; no card overlaps another (fail the render if
   one does); contrast 4.5:1 in every theme; no touch zone overlaps another.
7. **Editing**: set editor, rule sheet, reorder, toggles and modes, revert. *Check:* every save
   passes the engine's checks before it is written; a bad edit is refused with the reason; revert
   restores the previous file byte for byte.
8. **Turning on per job**: the switch file from the page, `/lac load` after job change. *Check:*
   headless: switching a job on sends one command; a failed send leaves the old profile running.
9. **Bands** (optional): tiles bound to a set, a toggle, a mode, a group.
10. **Live.**

## 7. Done when

Headless: steps 1 to 8 pass with no errors; the equivalence run for at least one real profile is 0
differences, and its one-rule-off run is not.

Live:
- [ ] With the job switched to the builder, idle, engage, cast, weapon skill: gear matches what
      the old profile wore.
- [ ] Try it, for a spell you cast often, names the same gear you see after casting it.
- [ ] Change a rule on the phone, cast: the change shows. Revert: it is gone.
- [ ] Break the rules file on purpose (rename a set a rule uses): one line says why, and the old
      profile runs.
- [ ] Switch the job off: the old profile runs and the file you wrote is untouched.

## 8. Things to leave out

- Never edit or overwrite the player's own profiles.
- No code in the rules file, ever, however convenient.
- No automatic changes: the engine never edits rules on its own, and the UI never switches a job
  on without the player asking.
