# Changelog

## 0.0.1 (prototype, 7 December 2026)

The camouflage alone, to check that it can work in solo and in multiplayer before the profession, the skinning and
the tanning are built.

- Two pieces to wear: **Dead Hide Mask** (eyes) and **Dead Hide Poncho** (jacket with hood), with the game's own
  models for now. Each piece gives half the camouflage.
- A new skill, **Mimicry** (Agility, like Sneaking), from level 0 to 10.
- "The look that hesitates": a zombie that spots a camouflaged player first looks at them (0.5 s at level 0, 6 s at
  level 10, half with one piece, longer crouched) and stands still; then it charges as usual. Too close (3 tiles at
  level 0, 1.2 at level 10), running, sprinting, a strike or a shot: no hesitation, and the zombie that saw it
  remembers the player for 2 minutes. Eight sandbox options (page Deadhide).
- Fixes found on the test bench before this version: a zombie that hesitated stood idle up to 10 s after it decided
  to charge (it is now set walking at once, through a wall or a window too); in multiplayer a zombie already walking
  toward the player walked on to him without a target (it is now stopped while it hesitates, and its walk request is
  cancelled); a zombie object the game reuses no longer keeps the previous zombie's look.
- Tests: `tests/sim_deadhide.lua` (50 checks, offline) and the pz-modkit bench: single player, dedicated server with
  two players and hosted game (see README, Multiplayer).
