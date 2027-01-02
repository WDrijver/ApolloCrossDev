# ROADMAP.md: ApolloCrossDev

The progress tracker for the toolchain. Keep it current.

## Status

- GCC-6.50-Dev is the recommended compiler; fixes through PR #70
  (2026-12-31). Joined Apollo Projects on 2026-12-12.

## Open items

- [ ] Programs with ApolloLib built in need a rebuild with the 128-bit
      version (PR #48, core 12969 and newer); copies of ApolloLib in other
      repositories need this version first.
- [ ] ApolloLib: four routines got longer with 128-bit AMMX (ConstLoop,
      KeyTransLoop, HorizontalLineLoop, EndianSwapLongBuffer); red flag for
      the core developer.
- [x] 128-bit AMMX in C: `Projects/ApolloLib/ApolloCrossDev_AMMX.h`, one macro
      per instruction; the programmer picks V0-V31. 13 to 27 times faster than
      plain C in three simple loops (cores 13067 and 13074). Later, if there is
      demand: V0-V31 as registers that GCC allocates itself.
- [ ] vasm: mnemonics for 128-bit AMMX, so the `V_` macros in
      `ApolloCrossDev_LibASM.s` can go.
- [ ] C++ exceptions: three fixes for GCC-6.50-Dev (`bbb-eh-handler-live-fix`,
      `libgcc-unwind-fpu-regs-fix`, `dwarf2out-eh-frame-align-fix`). C++ code
      must be compiled again. Stable and Base probably have the same faults:
      not checked.
- [x] Wrong code: twenty-four faults and two compiler crashes corrected (PR #64, #65,
      #67, #68, #69, #70, #73), found with random programs compared with the host. Programs built with an
      older compiler can have them. To rebuild: ApolloOS R10, RHLOS, ApolloPDF,
      sagasd.device.
- [x] `move16` and `clr16` for copies and clears of a known size of 16 bytes and
      more with `-m68080` (`-mno-move16` for older cores). Measured on cores 13067
      and 13074: 64 bytes copied in 10 cycles, was 34.
- [x] 68080 pipeline model, FPU latencies and `dbra` counter (PR #60), and up to 32
      FPU registers with `-mnew-fpu-regs=32` (PR #61, #62; default 8). POV-Ray is
      about 1.6 % faster.
- [x] `moviw.l` for small constants (PR #66).
- [ ] Decide on PR #45 (no double-indirect by default for the 68080). Its updated
      version, PR #59, was closed: on top of the FPU patches of that moment
      POV-Ray went from 2.6 % to 4.4 % slower (average over 5 function orders,
      core 13067).
- [x] Parameters in registers for functions that are private to one file:
      `-mprivate-regparm`, default for the 68080 (PR #68). POV-Ray is 2.8 %
      faster (average over 5 function orders, core 13074).
- [x] D8-D31 as scratch registers for 32-bit values: `-mnew-data-regs=32`, off by
      default (8). Never for interrupt code. ApolloTube's decoder is 1.0 to 1.6 %
      faster (three films, core 13067), POV-Ray is not faster (0.3 % slower, average
      over 5 function orders).
- [ ] Calling convention for the new registers: `-msaved-regs=LIST` names the
      registers of D8-D31 and FP8-FP31 that a function keeps for its caller.
      Off by default, to compare splits in ApolloTube and POV-Ray; then choose
      one for all programs and libraries.
- [ ] A8-A15 in GCC: tried for pointers from the stack, copied with LEA. Gain
      in ApolloTube's busy functions 0.1 % of the instructions (0.4 % if they are
      kept over calls), so left out. Look again when BANK reaches A8-A15.
- [ ] POV-Ray crashed once on a V4 in a build with an earlier version of the FPU
      patches (illegal instruction while memory was freed). Not explained, and
      not seen again.
- [ ] MOVE3Q (decoder sheet of core 13012): `-mmove3q` in GCC-6.50-Dev, `move3q`
      in vasm and gas. Core 13020 stores nothing (V4 test, 2026-12-29). Core
      13062 stores correctly (reported by the core tests, 2026-12-30). To do: run
      the compiler's own test on 13062; on by default once such a core is the minimum everywhere.
- [ ] `move2.b` generation (README roadmap).
- [ ] Code placement: keep busy functions together. The instruction cache is
      1-way (core developer, 2026-12-30) and behaves as 32 KB (measured on cores
      13037 and 13062). Two busy functions a multiple of 32 KB apart push each
      other out, even when they are small. Moving one object file of POV-Ray,
      without changing its code, made it from 7 % faster to 28 % slower. To do:
      a way to put the busy functions of a program next to each other, within 32
      KB (link order first, then perhaps by profile). Until then, compare
      compiler changes only with all functions at the same address. The core
      developer plans three improvements, all after the first official 128-bit
      core: the 2-way instruction cache back on, instruction prefetch in the
      background, and early decoding of the instruction size back on. Measure
      again on that core before building much here.
- [ ] `fstore.s` and the old `fmove.s`: storing a double as a single. Core 13062
      fixes the wrong values of core 13035 (V4 test, 2026-12-30, 882 values):
      too large is now infinity (1e300 gave $7FBF21E4) and too small is now 0
      with the right sign (1e-50 gave $006F73D2). Two differences from IEEE
      remain, both with FPCR 0 (round to nearest): the extra bits are cut off,
      so about half of the normal results are one step too small (0.1 gives
      $3DCCCCCC instead of $3DCCCCCD), and results below the smallest normal
      single become 0 instead of a denormal (1e-40). To do: ask the core
      developer if both are meant to stay.
- [x] New FPU in GCC-6.50-Dev (PR #47): the default for `-m68080` with an
      FPU, with 64-bit `long double` and its own library set. Programs need
      core 12969 or newer; `-mno-new-fpu` gives the old code and libraries.
- [ ] Accuracy of the maths libraries on the V4: division (about 40 bits) and
      square root (about 32 bits) limit them. Numbers and plan:
      `Docs/new-fpu-and-128bit-plan.md`, A4 and step 4.
- [ ] libnix `printf` hangs on denormal doubles on a V4 (the core treats them
      as 0, and `__vfprintf_total_size.c` loops on them). Not new.
- [ ] newlib `setjmp`/`longjmp` with the old FPU code don't save FP2-FP7: doubles
      kept in registers can be wrong after a `longjmp`. Not new; the new-FPU set
      does save them.
- [ ] clib2 in the Stable and Base scripts: probably stops at the
      `arc4random` type like Dev did (fixed there in PR #50). Not run yet.
- [x] Dev install scripts: stop with FAILED and an error code when a part fails,
      work with a space in PATH (Ogg, Vorbis, PNG, JPEG, FreeType and most SDL
      add-ons were skipped without a message), and build on macOS 27.
- [ ] The same three points in the Stable and Base scripts: not checked yet.
- [ ] GCC 13.x / 15.2: still beta; decide what "out of beta" needs.
- [ ] **Target exception (Willem):** proposed text for the hub
      instructions: "Exception, ApolloCrossDev: the repository's own code
      (install scripts, GCC/binutils patches, Python helpers) runs on the
      Ubuntu and macOS hosts; the V4 rule covers the generated code and
      the 68k examples in Projects/."
- [x] Linux end-to-end run of the Dev script, with the new-FPU and MOVE3Q
      patches (Ubuntu 24.04, 2026-12-30). It showed two older faults, now fixed:
      our vlink was never built (its archive isn't compressed, so the one of
      amiga-gcc was installed), and `mpega.h` was installed as `MPEGA.h` only.

## Decisions

- 2026-11-24: Stable is a fixed baseline (major patches only); Dev gets
  the fixes.
- 2026-12-09: ApolloOS host tools are no longer tracked here.
- Not planned: LineA opcodes (the old `mov3q`, `clr.q`, `movs`, `movz`; cores
  10280-10904 only); use the fused pairs.
- 2026-12-12: joined Apollo Projects; one main repo, no satellites.
- 2026-12-30: PR #54 (no `ftst` after an FPU operation that sets the flags)
  closed without merging. Correct on core 13035, but no measurable gain in
  POV-Ray, and wrong branches on cores that don't set the flags (12953). The
  commit stays available as `refs/pull/54/head`.
