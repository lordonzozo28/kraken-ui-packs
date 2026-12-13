# Pack: native sign-in

Signing in to the official service from inside the app, on a phone, without a Windows launcher:
an account card, the one-time code if the account uses one, a character picker, and straight into
the game behind a plain progress screen.

Read [`KIT.md`](../../KIT.md) first. This pack is different from the others in one way that matters:
**it talks to a real account on a real service.** A mistake here can lock or flag a player's
account. The safety rules in section 2 are requirements, not suggestions, and a build that breaks
one of them is not done, however well it signs in.

This pack describes the approach and the acceptance tests only. It contains no vendor code or data,
no disassembly, no protocol captures, no addresses, and no credentials, and it must stay that way.
Everything your assistant needs from the vendor's software comes from the player's own legitimate
install, on their own device, at run time.

---

## 1. Goal

A player who owns the game and has an account can open the app, enter their details once, and
reach their character in the game, with the app never doing anything the official launcher would
not do, and never doing it more often.

## 2. Safety rules (required)

1. **One attempt per player action.** One tap of Sign in is one sign-in attempt. No retry loops, no
   automatic retry on failure, no retry on a timer, no retry on app resume. A failed attempt shows
   the service's own reason and waits for the player.
2. **No background sign-in.** Never sign in at app launch, on network change, or from a test,
   unless the player pressed the button in this session. Automated tests never reach the real
   service (section 6).
3. **Only what the official launcher sends.** Drive the vendor's own sign-in code with the same
   inputs, in the same order, at the same pace a person using the official launcher would. Do not
   write your own client for the service's protocol.
4. **Credentials stay on the device**, in the platform's secure store (the Keychain on Apple
   devices). Never logged, never in a crash report, never in a screenshot, never sent anywhere but
   to the vendor's own code in this process. Wipe them from memory after use.
5. **The one-time code is the player's to type or paste.** The app may offer a Paste button. It
   never reads codes from messages, email, or another app.
6. **Stop on anything unexpected.** A screen, state or answer the flow does not know ends the
   attempt and shows the game's own screen or a plain error. It never guesses a button.
7. **The player can always see what happened**: a short log of steps and the service's messages,
   with no secrets in it.

## 3. The approach

The service's sign-in is implemented by a library that ships with the official launcher. The game
itself runs on XI on Anything by translating the original client code ahead of time with the
project's recompiler. The same can be done for the sign-in library:

1. **The player's own copy.** The player copies the official launcher's files from their own
   install onto their device, next to the game's files (the same way they bring the game's files).
   The app finds the library there. If it is not there, native sign-in is simply unavailable and the
   app uses the existing sign-in path.
2. **Translate it like the game.** Run the recompiler over that library (it has its own module
   option for libraries) to produce C. Map the library into the guest address space beside the game
   at a free location and let it relocate. Start its runtime and create its main object as the
   launcher does. Check the library's identity (timestamp and size) before mapping, and refuse any
   build the translation was not made from.
3. **Drive it as the launcher does.** Study, from the player's own copy and your own analysis, the
   sequence the launcher uses: load the member's details into the library's store, start its
   sign-in machine, pump it until it reports signed in or an error, then read back the session
   results the game needs. Reproduce exactly that sequence. Run it on a worker thread; the game
   thread never blocks on it.
4. **Hand over to the game.** Give the game the session results the launcher would give it, then
   let the game's own lobby run.
5. **Character picker (optional).** Read the character names from the lobby's own list as the game
   receives it, show them on the sign-in card ("Play as"), and walk the game's lobby screens by the
   name of the window in front: accept, select character, the character, yes. Stop on any screen not
   in that list (rule 6). Hide the lobby behind a black progress screen until the player is in the
   zone, and always offer "Show the game" to drop the cover.

Write down what you learn in your own notes, in your own words. Do not publish disassembly, slot
maps or captures with your build.

## 4. Hooks

Upstream already has the plug-in point for this. Its game-drawn sign-in screen (`host/signin.c`)
signs in to the open server software (`host/lsb_login.c`), and takes an official sign-in from a
**private folder** named by `XI_POL` at build time (upstream `docs/building.md`): that folder's
`xi-build.json` lists the C sources to compile, one of which implements `host/signin_pol.h`. Build
your sign-in there. **That folder stays on your own machine**: it is never part of a public repo,
because it is built from your copy of the vendor's software.

| Need | Where |
|---|---|
| The interface to implement | upstream `host/signin_pol.h`, chosen by the `XI_POL` folder's `xi-build.json` (C sources only is fine; make the build accept a folder with no extra crate) |
| Recompiling the library | upstream `recomp/` with a module option and a metadata file for the library; the loader must map at any free base and set up the library's thread-local storage; the guest runtime must be up before the sign-in screen |
| Running guest code from the host | guest calls with the guest lock held, on a guest thread |
| Bringing the install up to date first | the official lobby takes only the newest client, so the sign-in path updates the install first, as the launcher does (one update per tap too) |
| A native card (optional) | platform text fields over the game view, so password managers can fill and codes can be pasted; the game-drawn screen hands its fields to the card |
| Progress lines on the card | a hook on the runtime's log lines, filtered to the sign-in's steps, secrets never included |
| Secure storage | the platform's keychain. Keep the app's identifier stable across reinstalls, or saved logins are lost |
| Lobby window names, character list | the game's menu manager (front window name); the lobby's character list as the game receives it |
| Progress cover | a native view over the game view, removed when the game reports in-zone |

## 5. Steps

1. **Find and identify** the player's copy. *Check:* with no copy, the option is hidden; with a
   different build, a plain "this version is not supported" and nothing mapped.
2. **Translate and map.** *Check:* offline, the library maps, its runtime starts, its object is
   created. No network.
3. **The sign-in sequence against a stand-in.** Build a local stand-in for the service that answers
   exactly enough for the library to proceed, from your own observation, and run only against it.
   *Check:* signed-in result reached; each error path (bad password, bad code, service down) shows
   its message and stops; one tap gives exactly one attempt (count connections at the stand-in).
4. **Hand-over** to the game, against the project's static test server. *Check:* the game's lobby
   appears.
5. **Character picker and cover**, against a local lobby stand-in with several characters. *Check:*
   picks the named character; an unknown screen stops the walk and shows the game.
6. **Keychain.** *Check:* details survive a restart; "use a different account" replaces them;
   nothing secret in any log (grep the logs for the test password and code).
7. **One real sign-in, by the player, by hand.** Not by a test, not by the assistant.

## 6. Done when

Offline (all automated, no real service):
- [ ] Every check in section 5, steps 1 to 6, passes.
- [ ] A test asserts that 1 tap = 1 attempt, including after a failure, after app resume, and after
      network loss. Zero attempts without a tap.
- [ ] A search of every log, crash report and saved file for the test credentials finds nothing.

Live (the player, once, by hand):
- [ ] Sign in with a one-time code: reach the character, with the cover up until the zone loads.
- [ ] Enter a wrong code on purpose: one attempt, the service's message, nothing more until the next
      tap.
- [ ] Turn off the network and tap Sign in: one attempt, a plain error, no retry when the network
      returns.

## 7. Things to leave out

- Your own implementation of the service's protocol. Use the vendor's code, translated.
- Any vendor bytes, addresses, slot numbers, disassembly or captures in your repository.
- Automatic retries of any kind, account switching in a loop, or signing in more than one account
  at once.
- Tests that touch the real service.
- Publishing your sign-in folder, or signing in on anyone else's behalf.
