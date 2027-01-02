# Which registers a function keeps (68080)

**Policy 1, decided 2 January 2027: today's rule stays.** ApolloCrossDev, and
everything built with it, uses this:

| | Scratch: a call may change them | Kept: a function must restore them |
|---|---|---|
| Data | D0-D1, **D8-D31** | D2-D7 |
| Address | A0-A1, **A8-A15** | A2-A6, A7 (stack) |
| FPU | FP0-FP1, **FP8-FP31** | FP2-FP7 |
| AMMX | **V0-V31** | none |

So every register the 68080 adds is scratch.

- C and C++: nothing to do. The compiler uses the new registers only with
  `-mnew-data-regs=32` and `-mnew-fpu-regs=14` or `32` (both default to 8), and
  then doesn't expect them to survive a call. It doesn't use A8-A15 or, by
  itself, V registers.
- Assembler: don't leave a value in a new register across a call to C code, a
  library or the OS. You may change the new registers without saving them.
  Between your own assembler routines you may agree on something else.
- Interrupt code must save every register it uses, and is not built with the
  two options above.

## Measured alternatives

Time against policy 1, + is slower:

| Also kept | POV-Ray | Robin Hood (a call every 91 cycles) | H.264 player |
|---|---|---|---|
| D16-D31 | +0.5 % ± 0.8 | 0.0 % | not measured |
| D16-D31, FP16-FP31 (player: also A10-A15) | +3.1 % ± 2.6 | +0.6 % | 0.0 % |
| D8-D31, FP8-FP31 (player: also A8-A15) | +6.5 % ± 1.5 | +4.7 % | +0.7 % |
| the same, and V2-V31 | not measured | not measured | +5.9 % |

POV-Ray: 10 function orders, ± one standard error. Robin Hood: middle value of
5 function orders. POV-Ray and Robin Hood ran on a UniCorn, the player on a
Stand Alone.

## Still open

The final ABI follows after a broader investigation with more team members.
For that, draft PR #84 has the trial option `-msaved-regs=<list>`, its tests and
the results. It is not in main and no released program may use it. A8-A15 need
a test of their own once BANK reaches them on a core.
