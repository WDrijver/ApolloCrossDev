# ApolloCrossDev as the default toolchain for Claude Code

`setup.sh install` makes sure that Claude Code on this Mac builds 68k code with ApolloCrossDev only:

1. `~/ApolloKnowledgeBase` stands on `main` and is updated when a session starts. Work on another branch is kept.
2. ApolloCrossDev's tools are at the end of `PATH` and `APOLLOCROSSDEV` is set, in sessions and in new shells.
3. A check before every command stops other 68k compilers, assemblers and linkers: by path, through a variable or
   `PATH`, in a container, or in a script or Makefile that the command starts.

Allowed are `Compilers/GCC-6.50-Dev`, host tools, and our own test builds in `~/ApolloProjects/scratch`. Looking at
another tool (`ls`, `cmp`, `shasum`) is fine too. If a build needs another tool, Claude stops and asks.

- `setup.sh undo` takes everything back, `setup.sh status` shows what is set.
- No compiler is removed or changed.
- `test.sh` tests all of it in a made-up home folder.
- The check prevents mistakes. It doesn't see what a Python script or a running program starts.
