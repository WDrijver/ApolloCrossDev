#!/bin/bash
# test.sh: tests guard.py and setup.sh in a made-up home folder; touches nothing else
H=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d "${TMPDIR:-/tmp}/apollo-deftool.XXXXXX"); T=$(cd "$T" && pwd -P); trap 'rm -rf "${T:?}"' EXIT
export HOME="$T/home"; unset APOLLOCROSSDEV CLAUDE_CONFIG_DIR CLAUDE_ENV_FILE; fail=0
ACD="$HOME/ApolloCrossDev"; GCC="$ACD/Compilers/GCC-6.50-Dev"; OLD="$ACD/Compilers/GCC-6.50-Dev.old-1"
SVN="$HOME/ApolloSVN/game"; AROS="$HOME/ApolloOS/bin/tools"; SCR="$HOME/ApolloProjects/scratch/vb/vasm"; P="$HOME/ApolloProjects/prog"
tool() { mkdir -p "$(dirname "$1")"; printf '#!/bin/bash\necho tool\n' > "$1"; chmod +x "$1"; }
for d in "$GCC" "$OLD"; do for t in m68k-amigaos-gcc m68k-amigaos-as m68k-amigaos-ld vasmm68k_mot vlink; do tool "$d/bin/$t"; done; done
tool "$SVN/vasmm68k_mot"; tool "$AROS/crosstools/m68k-aros-gcc"; tool "$SCR/vasmm68k_mot"; mkdir -p "$P/old" "$P/r10"
printf '#!/bin/sh\nvasmm68k_mot a.s -o a\n' > "$P/good.sh"; printf '#!/bin/sh\n# %s/vasmm68k_mot is old\nV=~/ApolloSVN/game/vasmm68k_mot\n$V a.s -o a\n' "$SVN" > "$P/bad.sh"
printf 'ACD_ROOT ?= $(HOME)/ApolloCrossDev\nPREFIX = $(ACD_ROOT)/Compilers/GCC-6.50-Dev\nCC = $(PREFIX)/bin/m68k-amigaos-gcc\nHOSTCC = /usr/bin/cc\nall:\n\t@$(CC) -m68080 a.c -o a\n\t$(HOSTCC) tool.c -o tool\n' > "$P/Makefile"
cp "$P/Makefile" "$P/r10/GNUmakefile"
printf 'V = $(HOME)/ApolloSVN/game\nall:\n\t$(V)/vasmm68k_mot a.s\n' > "$P/old/Makefile"
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
g() { # deny|ask|allow command
  local got; got=$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","cwd":sys.argv[1],"tool_input":{"command":sys.argv[2]}}))' "$P" "$2" | python3 "$H/guard.py" 2>"$T/err" | sed -nE 's/.*"permissionDecision": "([a-z]+)".*/\1/p')
  [ -s "$T/err" ] && got="error: $(tail -1 "$T/err")"
  if [ "${got:-allow}" = "$1" ]; then echo "PASS $1: ${2//$'\n'/ | }"; else echo "FAIL want $1, got ${got:-allow}: $2"; fail=$((fail+1)); fi
}
ok() { if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: '$2', want '$3'"; fail=$((fail+1)); fi; }
# ApolloCrossDev's tools, host tools, our test builds
g allow "m68k-amigaos-gcc -m68080 a.c -o a"
g allow "vasmm68k_mot -Fhunk a.s -o a.o && vlink a.o"
g allow "$GCC/bin/vasmm68k_mot a.s"
g allow "PATH=$GCC/bin:\$PATH m68k-amigaos-gcc a.c"
g allow "export PATH=\"$GCC/bin:\$PATH\"; make -j8"
g allow "make -C r10"
g allow "./good.sh"
g allow "/usr/bin/gcc host.c -o host; cc x.c; clang y.c; python3 tool.py"
g allow "$SCR/vasmm68k_mot a.s"
g allow "cd ~/ApolloProjects/scratch/vb/vasm && ./vasmm68k_mot a.s"
g allow "\${PREFIX:-$GCC}/bin/vasmm68k_mot a.s; \$nobody/bin/vasmm68k_mot a.s"
# looking at other tools, and only writing about them
g allow "ls -la $OLD/bin/vasmm68k_mot; shasum $SVN/vasmm68k_mot; cat old/Makefile"
g allow "OLD=$SVN/vasmm68k_mot; cmp \$OLD $GCC/bin/vasmm68k_mot"
g allow "git commit -m 'Notes
$SVN/vasmm68k_mot is old'"
g allow "cat > notes.md <<'EOF'
$SVN/vasmm68k_mot a.s
EOF"
g allow "echo \"don't\" # it's fine"
# every other 68k tool
g deny "$SVN/vasmm68k_mot a.s"
g deny "~/ApolloSVN/game/vasmm68k_mot a.s"
g deny "cd ~/ApolloSVN/game && ./vasmm68k_mot a.s"
g deny "$OLD/bin/m68k-amigaos-gcc a.c"
g deny "$AROS/crosstools/m68k-aros-gcc a.c"
g deny "PATH=$OLD/bin:\$PATH m68k-amigaos-gcc a.c"
g deny "export PATH=$OLD/bin:\$PATH
m68k-amigaos-gcc a.c"
g deny "make CC=$OLD/bin/m68k-amigaos-gcc"
g deny "make PREFIX=$OLD"
g deny "VASM=$SVN/vasmm68k_mot make"
g deny "V=$SVN/vasmm68k_mot; time \$V a.s"
g deny "x=\$($SVN/vasmm68k_mot a.s)"
g deny "if true; then $SVN/vasmm68k_mot a.s; fi"
g deny "for f in *.s; do $SVN/vasmm68k_mot \$f; done"
g deny "bash -c '$SVN/vasmm68k_mot a.s'"
g deny "bash <<EOF
$SVN/vasmm68k_mot a.s
EOF"
g deny "\${PREFIX:-$OLD}/bin/m68k-amigaos-gcc a.c"
g deny "./bad.sh"
g deny "sh bad.sh"
g deny "make -C old"
g deny "cd old && make"
g deny "docker run --rm -v \$PWD:/w amigadev/crosstools:m68k-amigaos make"
g ask "APOLLO_OTHER_TOOLCHAIN=1 $SVN/vasmm68k_mot a.s"
# setup.sh: install twice, a session, undo
git init -q -b main "$T/akb"; G="git -c user.name=t -c user.email=t@example.com"
(cd "$T/akb" && echo 1 > f && $G add f && $G commit -qm 1)
git clone -q "$T/akb" "$HOME/ApolloKnowledgeBase"
(cd "$HOME/ApolloKnowledgeBase" && git checkout -q -b lesson/x && echo l > l && $G add l && $G commit -qm lesson)
(cd "$T/akb" && echo 2 > f && $G commit -qam 2)
mkdir -p "$HOME/.claude"; printf '{\n  "theme": "dark", "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "true"}]}]}\n}' > "$HOME/.claude/settings.json"
echo 'export MINE=1' > "$HOME/.zshenv"; cp "$HOME/.claude/settings.json" "$T/s"; cp "$HOME/.zshenv" "$T/z"
"$H/setup.sh" install > "$T/log" 2>&1; ok "install" $? 0; "$H/setup.sh" install >> "$T/log" 2>&1; ok "install again" $? 0
S="$HOME/.claude/settings.json"; A="git -C $HOME/ApolloKnowledgeBase"
ok "two hooks, once" "$(grep -c apollo-toolchain/ "$S")" 2; ok "other settings kept" "$(grep -cE '"theme"|"Stop"' "$S")" 2
ok "AKB on the newest main" "$($A branch --show-current) $(cat "$HOME/ApolloKnowledgeBase/f")" "main 2"
ok "the lesson branch is kept" "$($A log -1 --format=%s lesson/x)" lesson
(cd "$T/akb" && echo 3 > f && $G commit -qam 3)
export CLAUDE_ENV_FILE="$T/env"; : > "$T/env"; bash "$HOME/.claude/apollo-toolchain/session.sh" > "$T/msg"
ok "a session updates AKB" "$(cat "$HOME/ApolloKnowledgeBase/f")" 3
ok "a session finds the tools" "$(. "$T/env"; command -v vasmm68k_mot; echo "$APOLLOCROSSDEV")" "$GCC/bin/vasmm68k_mot
$ACD"
ok "a session has no warning" "$(grep -c WARNING "$T/msg")" 0
if command -v zsh >/dev/null; then ok "a new shell finds the tools" "$(zsh -c 'command -v vasmm68k_mot')" "$GCC/bin/vasmm68k_mot"; fi
"$H/setup.sh" undo >> "$T/log" 2>&1; ok "undo" $? 0
cmp -s "$S" "$T/s"; ok "settings as before" $? 0; cmp -s "$HOME/.zshenv" "$T/z"; ok "zshenv as before" $? 0
ok "AKB on its branch again" "$($A branch --show-current)" lesson/x
[ $fail = 0 ] && echo "ALL PASS" || { echo "$fail FAILED"; cat "$T/log"; }
exit $((fail>0))
