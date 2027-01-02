# Tests for -mscratch-params=

`mk.sh` writes 60 programs with random calls: up to 21 parameters of every kind, structures, variable
arguments, recursion, calls in tail position, pointers to functions, and in C++ virtual functions of two base classes. Caller and
callee are in separate files. Compile the `p*_?.c` and `p*_?.cpp` files with

    -mscratch-params=8 -mnew-data-regs=32 -mnew-fpu-regs=32 [-msaved-regs=LIST] -m68080 -mhard-float -fwrapv -w

at different levels, compile `main.c` the same way, and link all with g++. The output must be `expected.txt`
(made with GCC for x86 at -O0, -O1 and -O2).

With `SCRATCH_PARAMS_LOG=<file>` set while compiling, `check.py <file>` finds functions that are called in
another way than they are defined. Delete the file before a new build.

Two things the list does not show:
- a C or C++ file compiled without the option writes nothing to it, so compare the symbols of such files by hand;
- a function that the program defines and a system header declares uses the stack only where that header is
  included. Without the header in the defining file it shows up as MIXED and needs `stkparm` there.
