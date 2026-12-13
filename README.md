# Kraken UI prompt packs

Instruction sets, not code. Each pack describes one feature of Kraken UI, a touch-first mobile UI that
runs on [XI on Anything](https://github.com/ff-on-anything/xi-on-anything), well enough that your own AI
coding assistant can build it in your own checkout. You keep the code it writes.

## How to use a pack

1. Clone XI on Anything and get it building (its `docs/building.md`).
2. Give your assistant three things: [`KIT.md`](KIT.md), the pack's `PACK.md`, and the checkout.
3. Ask it to work through the pack's **Steps** in order and stop at each **Done when** check.
4. Play with the result. Change the design rules to taste; they are rules, not law.

Start with the kit. Every pack builds on the extension contract it describes, so packs written by
other people plug into the same places.

## Packs

| Pack | What you get |
|---|---|
| [bands](packs/bands/PACK.md) | Per-job button strips: pages of action tiles with recasts, TP fill, skillchain closers, magic burst nodules |
| [gear-builder](packs/gear-builder/PACK.md) | Gear sets and rules you edit on the phone, run by one generic gear engine |
| [everyday-pages](packs/everyday-pages/PACK.md) | Native pages for the everyday game windows: items, magic, travel, progress, chat |
| [touch-controls](packs/touch-controls/PACK.md) | Pad, sticks, target and camera gestures, controller mapping |
| [native-sign-in](packs/native-sign-in/PACK.md) | Signing in to the official service from inside the app, safely |

## Writing your own pack

Copy [`packs/TEMPLATE.md`](packs/TEMPLATE.md). A good pack names the goal, the rules a player would
notice, the exact host hooks it uses, the data it needs and where that data comes from, a step order
where each step can be tested on its own, and acceptance checks a person can run without reading code.

## Ground rules for every pack

- **No proprietary bytes.** Packs never include the game's files, the service's data, disassembly, or
  anyone's credentials. Where a feature needs game data, the pack says where the player's own install
  keeps it.
- **One action per player action.** Nothing a pack builds may loop, retry on its own, or send anything
  to a server faster than a person could. This matters most for sign-in and for anything that acts in
  the game.
- **Headless first.** Every pack's checks run against a fake game in the addon test host before
  anything runs in the live game.

By Lord Onzozo. MIT licensed, like XI on Anything.

If these help you, tips are welcome at [ko-fi.com/lordonzozo](https://ko-fi.com/lordonzozo). Tips only: nothing here is paid or locked.
