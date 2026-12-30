# ApolloCrossDev — project notes

This project is part of **Apollo Projects**: the central project
instructions (knowledge base first, lessons back to it, the test devices,
work style) apply here. ApolloCrossDev is itself the toolchain those
instructions name; this file holds only what is specific to working on
it.

Read at the start of every session: `ROADMAP.md` (status, open items,
decisions) and `MEMORY.md` (working facts). The user guide is
`README.md`. The knowledge base's `toolchain/` pages describe the
toolchain as developers use it; keep them and this repository in step.

## What this project is

The cross toolchain for Amiga and Apollo V4 developers on Ubuntu (x64)
and macOS (Apple Silicon), based on Bebbo's amiga-gcc: binutils, GCC
(6.50-Stable, **6.50-Dev, recommended**, 13.x and 15.2 beta), vasm and
vlink, the NDKs (1.3, 3.9, 3.2 default), libraries (MUI 5, SDL, ...),
the 68080 opcode patches, `Docs/` (reference manuals) and `Projects/`
(examples and Makefile templates).

One repository: **WDrijver/ApolloCrossDev** (public), default branch
`main`. It is also the developer's install: `~/ApolloCrossDev` on each
Mac is a clone, and the scripts build into `Compilers/` inside it.

## Target (exception, see ROADMAP)

The repository's own code runs on the host: shell install scripts,
patches to GCC and binutils (C), and Python helpers. The hub's "Apollo V4
only" rule applies to what the compiler generates and to the 68k
examples in `Projects/`, not to the host side.

## Rules

- **Stable vs Dev** (Willem, 2026-11-24): `GCC-6.50-Stable-*.sh` is a
  fixed baseline that only gets major patches (wrong code that shows up
  with the Stable patch set). Compiler fixes go to the Dev scripts. A fix
  that is only latent in Stable stays out of it. Base is the original
  November 2024 baseline and is never changed.
- **Both hosts.** A change to an install script is made in the Linux and
  the macOS script together, and run end to end on at least one of them;
  say which.
- **Every compiler patch** lives in `Compilers/_archives/patches/`, with a
  header that names the bug, a reproducer and, for code-generation
  changes, the measurement on a V4 (core, cycles). A code-generation
  change is checked against the knowledge base's 68080 coding guidelines
  and PRM pages, and proven with a reproducer built before and after.
- **Known compiler bugs** go into the knowledge base `toolchain/` pages
  (lesson PR) once fixed or worked around, so projects can drop their
  workarounds.
- **Public repository:** no lab addresses, tokens or private tool names.
  Do not commit build output (`Compilers/*` installs, `Tools/ApolloOS/bin`,
  example binaries).
- **Pull requests** for every change; contributors (e.g. TuKo1982) open
  PRs from their forks.
