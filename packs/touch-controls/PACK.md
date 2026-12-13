# Pack: touch controls

Playing with thumbs on a phone, and with a controller when one is connected. Upstream XI on Anything
already ships an on-screen gamepad (`host/touch.c`): a floating left stick, a camera drag, face
buttons, D-pad, shoulders, Back as the edge swipe. This pack refines it into a layout a player can
use for hours on a small screen, and makes controllers behave the same on every device.

Read [`KIT.md`](../../KIT.md) first. The touch layer is host code (C), so this pack is the one that
asks for the most care: test on the smallest screen you support.

---

## 1. Goal

A player can move, fight and navigate menus for a full session on a phone's smallest screen without
mis-presses, and a controller works the same way on phone, tablet and desktop.

## 2. Design rules

**Portrait**
- The game picture gets as much of the screen as possible: 4:3 at full width, the controls under it.
- Under the picture: D-pad left, face buttons right, two sticks between them, a shoulder row above.
- Thumbs must not touch each other on the two sticks. The D-pad's four directions and the face
  cluster's four buttons need gaps a thumb can find without looking; measure on the smallest screen.
- Small, rarely used buttons may be small; players look down for them.
- The band (bands pack) shares this area as a page the player swipes to.

**Landscape**
- The picture is the whole screen. One disc under each thumb in the lower corners (a drag on the
  left disc moves, the right turns the camera). Nothing of the UI sits over a disc. The UI asks the
  host where the discs are (`xi.panel.avoid` in Kraken UI) and keeps out.

**Everywhere**
- A tap that is not on a control is a click where it landed (menus, targets).
- Back is the platform's back: the edge swipe on iOS, Back on Android. Hold Escape long enough for
  the game to see it (it reads the keyboard once a frame).
- A real controller in use hides the touch controls and is the game's pad; a touch brings them back.
- Haptics: light on a control press, nothing on a drag.

**Controllers**
- Map by **position**, not by printed letter: the bottom face button is "confirm" whatever is printed
  on it. Some controllers report their face buttons by printed letters on some platforms (a
  Nintendo-style layout read as such on iOS); correct for it with one table, position -> logical
  button -> what the game expects, used by both the controller path and the touch path.
- Let the player remap per controller, saved in the app's data folder, not in the game's own pad
  configuration.
- The game's own pad map (its registry setting) stays the game's.

**Optional: the band on a controller**: see the bands pack, section 3.

## 3. Hooks

| Need | Where |
|---|---|
| The on-screen pad, layouts, drawing | upstream `host/touch.c` (layouts in points), the graphics back end's touch shapes |
| What the game sees | SDL's virtual gamepad fed to the game as an XInput pad (`runtime/portable/input.c`, `dinput.c`) |
| Face-button table | one header shared by `input.c` and `touch.c` (Kraken UI: `padface.h`) |
| Telling Lua where the controls are | Kraken UI `xi.panel.avoid()` (rects to keep out of), `xi.panel.landscape()` |
| Triggers as events for addons | Kraken UI: triggers as blockable button events in the addon host's key hook |

## 4. Steps

1. **Measure.** List your target screens in points (the smallest phone, its other screen if it
   folds, a tablet). Draw the current layout on each. *Check:* a picture per screen with every
   control's rectangle and its distance to its neighbours.
2. **Portrait layout** with gaps from step 1. *Check:* no two controls closer than your minimum; the
   two sticks' thumb areas do not overlap; a scripted test presses the centre and each edge of every
   control and gets that control.
3. **Landscape discs** and `avoid` rects. *Check:* a headless frame at landscape sizes: no UI rect
   intersects a disc.
4. **Controller table.** *Check:* unit test: for each supported controller family, each physical
   position maps to the same logical button on every platform.
5. **Remap per controller.** *Check:* a remap survives a restart and does not change the game's own
   pad configuration.
6. **Live.**

## 5. Done when

- [ ] One hour of play on the smallest screen: no mis-press you can blame on the layout.
- [ ] Rotate mid-fight: controls move to their landscape places, nothing of the UI covers a disc.
- [ ] Connect a controller: touch controls hide; disconnect or touch: they return.
- [ ] The same physical button confirms on phone, tablet and desktop, with two controller brands.
- [ ] Back works from every menu with the edge swipe.

## 6. Things to leave out

- No gesture pads, thumb arcs, or layouts that switch on their own between town and combat. Players
  found them harder, not easier. Offer them as options if you must, never as the default.
- Do not change the game's own controller configuration.
