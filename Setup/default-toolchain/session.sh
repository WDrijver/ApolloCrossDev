#!/bin/bash
# Claude Code hook (SessionStart): ApolloKnowledgeBase up to date, ApolloCrossDev's tools on PATH.
ACD="${APOLLOCROSSDEV:-$HOME/ApolloCrossDev}"; AKB="$HOME/ApolloKnowledgeBase"
BIN="$ACD/Compilers/GCC-6.50-Dev/bin"
if [ -n "$CLAUDE_ENV_FILE" ]; then
  { echo "export APOLLOCROSSDEV=\"$ACD\""
    echo "case \":\$PATH:\" in *\":$BIN:\"*) ;; *) export PATH=\"\$PATH:$BIN\" ;; esac"; } >> "$CLAUDE_ENV_FILE"
fi
echo "Apollo V4 work (68k code): ApolloCrossDev is the only toolchain. m68k-amigaos-gcc, vasmm68k_mot and vlink on PATH come from $BIN. Other 68k tools are blocked; if a build needs one, stop and ask the user."
[ -x "$BIN/vasmm68k_mot" ] && [ -x "$BIN/m68k-amigaos-gcc" ] || echo "WARNING: $BIN has no complete toolchain."
# only a clean main is updated, and never with a question or a long wait
g() { git -C "$AKB" "$@" 2>/dev/null; }
if [ "$(g branch --show-current)" = main ] && [ -z "$(g status --porcelain --untracked-files=no)" ]; then
  export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5"
  g -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 fetch -q origin main && g merge -q --ff-only FETCH_HEAD >/dev/null \
    || echo "WARNING: $AKB could not be updated, it may be old."
  echo "ApolloKnowledgeBase, the first source for Apollo V4 questions: $AKB at $(g log -1 --format='%h of %cs')."
else
  echo "WARNING: $AKB was not updated: it is not a clean main. For the newest text: git -C $AKB fetch, then git show origin/main:<file>."
fi
exit 0
