# ROADMAP.md: ApolloCrossDev

The progress tracker for the toolchain. Keep it current.

## Status

- GCC-6.50-Dev is the recommended compiler; fixes through PR #44
  (2026-12-10). Joined Apollo Projects on 2026-12-12.

## Open items

- [ ] Review PR #45 (no double-indirect by default for the 68080).
- [ ] `move2.b` generation (README roadmap).
- [ ] `-mnew-fpu` (Dev, 68080 redesign core): run the
      install scripts end to end with the two new patches, decide about
      libraries built with it.
      Plan for the rest of the old FPU code and for better 68080/AMMX code:
      `Docs/new-fpu-and-128bit-plan.md` (2026-12-26).
- [ ] GCC 13.x / 15.2: still beta; decide what "out of beta" needs.
- [ ] **Target exception (Willem):** proposed text for the hub
      instructions: "Exception, ApolloCrossDev: the repository's own code
      (install scripts, GCC/binutils patches, Python helpers) runs on the
      Ubuntu and macOS hosts; the V4 rule covers the generated code and
      the 68k examples in Projects/."
- [ ] Linux end-to-end run of the Dev script after the latest fixes.

## Decisions

- 2026-11-24: Stable is a fixed baseline (major patches only); Dev gets
  the fixes.
- 2026-12-09: ApolloOS host tools are no longer tracked here.
- Not planned: LineA opcodes (`mov3q`, `clr.q`, `movs`, `movz`; cores
  10280-10904 only); use the fused pairs.
- 2026-12-12: joined Apollo Projects; one main repo, no satellites.
