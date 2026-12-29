# ApolloCrossDev is intended to help (future) Amiga/Apollo developers to setup a Cross Compiler in Ubuntu Linux (x64) or MacOS (Silicon).

## Content:
ApolloCrossDev is based on the excellent Amiga-GCC repositories by Stefan -Bebbo- Franke
1. BinUtils (ar=archiver | as=GNU ASM | ld=linker | nm=symbols | objdump=objects | ranlib=libindex)
2. GNU-GCC Compilers for C and C++ (6.50-Stable | **6.50-Dev (recommended)** | 13.1/2/3 Beta | 15.2 Beta)
3. VASM Assembler (Apollo optimised Assembler from Dr. Volker Barthelsmann & Frank Wille) 
4. Amiga OS Native Development Kits (1.3, 3.9 and 3.2 = default)
5. Libraries/Includes (MUI5, SDL-Base+Mixer+TTF+Image, Vorbis, Ogg, GL, FreeType, Timidity, ZLib, JPeg, PNG)
6. C/C++/ASM Source-Code examples with automated Build from Makefiles
7. Apollo Sourcecode collection with some basic Apollo C++ and ASM routines, including Debug on Serial Output (TTY)

## Requirements:
1. Linux: 
- Ubuntu 24.04.3 LTS amd64 (Intel) is the supported Linux (other Linux distro may fail unless you downgrade gcc to 12)
- Intel or AMD X64 processor 8Gb+ RAM | 50Gb+ HD | 4+ Cores (VM and Docker ae supported)
  
2. MacOS:
- MacOS Sequoia, Tahoe or Golden Gate running on Mac Silicon M1-M2-M3-M4 hardware (Intel x64 is not tested/supported)
  
3. Git tools installed from CLI: open terminal and type: sudo apt install git (Linux) or xcode-select --install (MacOS)
4. Microsoft Visual Studio Code (VS-Code) downloaded and installed (https://code.visualstudio.com)
5. Microsoft Visual Studio Code Extensions:
   - Microsoft C/C++ (Intellisense, debugging and code browsing)
   - Microsoft C/C++ Themes (UI Theme Pack - high contrast recommeded)
   - Microsoft C/C++ Extension Pack (collection of popular extensions)
   - Microsoft Makefile Tools (support for C/C++ Makefiles)

## Installation:
1. Open VS-Code Click "View" and select "Open Command Palette" (or press CTRL+Shift+P)
2. In drop-down list Select "git clone" and type https://github.com/WDrijver/ApolloCrossDev  
3. After download Click "Open" and accept "trust the authors" and Click "Open Workspace" in the right corner popup window
4. Select "Terminal" in the menu and then "New Terminal"
5. In the terminal windows type ./GCC-6.50-Dev-Linux.sh or ./GCC-6.50-Dev-MacOS.sh to install the latest ApolloCrossDev Toolchain (*)
6. After the installation is finished type nano ~/.bashrc (on MacOS: nano ~/.zshrc)
7. At the end of the file add: export APOLLOCROSSDEV="<path to your ApolloCrossDev folder>" (for example: export APOLLOCROSSDEV="$HOME/ApolloCrossDev") and save, so projects outside the Projects folder find the toolchain

(*) GCC-6.50-Base = Original Baseline (Nov 2024) | GCC-6.50-Stable = Fallback if you have any issues with GCC-6.50-Dev

## Test Compiler:
1. Click "Terminal" in menu and select "Run Build Task" (or press CTRL-Shift-B)
2. Select "Build ApolloDemo" from the drop-down List
3. Watch ApolloCrossDev Compile (Step #1) + Link (Step #2) the ApolloDemo Project
4. Copy the ApolloDemo executable (and its Data folder) from Projects/ApolloDemo to your Apollo V4 and doubleclick ApolloDemo to experience Apollo V4 power

## Test Serial Terminal Debugger:
(NOTE: Serial Debug requires PL2303 USB to Serial cable + TTY Terminal Program | Settings: 115200-8-1-N)

## Create a new Project:
1. Right-Click Projects Folder and select "New Folder..." to create a new <projectname> Folder
2. Right-Click <projectname> Folder and select "New File..." to create .c .cpp and .s source files
3. Copy Makefile template from Projects/_makefiles to <projectname> Folder
4. Change the Project/<projectname> line and make other customizations to Makefile if needed
5. Create your C and/or Assembler code using .c for C, .cpp for C++ and .s for ASM
6. Right-Click <projectname> Folder and select "Open in integrated Terminal"
7. Type "make" to Compile and Link, then copy the executable to your Apollo V4

A project can also live in its own folder or git repository outside ApolloCrossDev: copy the Makefile template there and set APOLLOCROSSDEV (Installation step 7).

TIP:  The Makefile template contains additional information on Compiler Options
      please take you time to read this information carefully if your new to GCC/Amiga

--------------------------------------------------------------------------------------------------------------------

## Other Resources:
1. Docs folder containing a collection of Amiga and Apollo Reference Manuals (PDF), including the
   AmigaDOS Reference Manual for AmigaOS 3.2 (Thomas Richter, 2024, freely distributable unmodified)
   and the exFAT File System Specification (Microsoft, CC BY 4.0) in Docs/exFAT
2. Apollo 68080 AMMX/SAGA Basic Coding Documentation  : http://apollo-core.com/index.htm?page=coding
3. ApolloOS - Apollo V4 Open Source OS Distro Image   : http://www.apollo-computer.com/downloads.php

## FPU programs built with GCC-6.50-Dev need core 12969 or newer:
With GCC-6.50-Dev the options -m68080 -m68881 (or -mhard-float) now give the new FPU instructions, and link libraries that
use them. Such a program stops on an older core.
- For older cores: add -mno-new-fpu when you compile AND when you link. That gives the same code and libraries as before.
- Rebuild all C and C++ files of a program together: long double is 64 bits with the new FPU, 96 bits with -mno-new-fpu.
- Nothing changes for other CPUs, or for -m68080 without an FPU option (no FPU instructions).
- -fbaserel32 and -resident32 still use the old FPU instructions.
- A branch on the result of a load or calculation has no ftst before it: these instructions set the FPU flags themselves.
  Checked on core 13035. Core 12953 did not set them, the cores in between are not known. For a core that does not, add
  -mnew-fpu-features=2043 (the default without bit 2048) to your own code; the libraries are built with the default.
- Still old instructions, because the core has no new form: branches and sets on an FPU compare (fbcc, fscc) and moves of
  the FPU control registers.
- Accuracy on core 13020: better than the old libraries or about equal; in newlib pow, powf and sinh are slightly worse.
- C++ exceptions: compile C++ programs and libraries again. Code from earlier builds of this compiler can crash, abort or
  give wrong doubles after a catch, with the old FPU too.
- A 68881 instruction in your own asm() statements stays what it is. Test __M68K_NEW_FPU__ to write both versions.
- GCC-6.50-Stable, GCC 13 and GCC 15 are not changed.
Background, measurements and plan: Docs/new-fpu-and-128bit-plan.md

## Apollo 68080 C/C++ opcode support:
GCC-6.50-Patched Compiler opcode support for Apollo 68080      : cmpiw.l + addiw.l + dbra.l
GCC-6.50-Dev, new FPU instructions of core 12969 and newer     : fload/fstore, fadd/fsub/fmul/fdiv ea,FPb,FPd, fsqrtn,
  fnegn, fabsn, fintn, fintrzn, fcmpn, ftstn, fstorem/floadm (opcodes $FCxx/$FDxx; "n" = the new form of the 68881 name)
Assembler only (vasm), not generated by GCC                    : moviw.l + bcc.s+
Opt-in with -mmove3q (GCC-6.50-Dev), not usable on a V4 yet    : move3q (stores -1 and 1 to 7 as a long; core 13020 and
                                                                 older silently do not store the constant)
Roadmap for future Compiler opcode support for Apollo 68080    : move2.b
Not planned (LineA, only on cores 10280-10904)                 : mov3q (LineA form) + clr.q + movs.b/w + movz.b/w
  Use the fused pairs instead: moveq #0 + move.b/w (= movz), move.w + ext.l (= movs.w)

