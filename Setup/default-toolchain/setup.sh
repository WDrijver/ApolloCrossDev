#!/bin/bash
# setup.sh install | undo | status
# Makes ApolloCrossDev the default and only 68k toolchain for Claude Code on this Mac:
#   1. ~/ApolloKnowledgeBase on main, updated at the start of every session
#   2. ApolloCrossDev's tools at the end of PATH, and APOLLOCROSSDEV set
#   3. a check before every command that stops other 68k compilers and assemblers
# It removes no compiler. "undo" takes everything back.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
CL="${CLAUDE_CONFIG_DIR:-${HOME:?}/.claude}"; D="$CL/apollo-toolchain"; SET="$CL/settings.json"; ENVF="$HOME/.zshenv"
AKB="$HOME/ApolloKnowledgeBase"; ACD="$HOME/ApolloCrossDev"; BIN="$ACD/Compilers/GCC-6.50-Dev/bin"
URL=https://github.com/ApolloTeam-dev/ApolloKnowledgeBase.git
die() { echo "STOP: $*" >&2; exit 1; }

edit() { # add | remove: our hooks in settings.json and our block in .zshenv, nothing else
  python3 - "$1" "$SET" "$D" "$ENVF" "$ACD" "$BIN" <<'P'
import json, os, re, sys
do, f, d, z, acd, bin = sys.argv[1:]
def put(f, t):
    with open(f + '.apollo-new', 'w') as o:
        o.write(t)
    if os.path.exists(f):
        os.chmod(f + '.apollo-new', os.stat(f).st_mode & 0o777)
    os.replace(f + '.apollo-new', f)
old = open(f).read() if os.path.exists(f) else ''
s = json.loads(old or '{}')
h = s.get('hooks', {})
for ev in list(h):
    for g in h[ev]:
        g['hooks'] = [x for x in g.get('hooks', []) if d not in x.get('command', '')]
    h[ev] = [g for g in h[ev] if g['hooks']]
    if not h[ev]:
        del h[ev]
if do == 'add':
    h.setdefault('PreToolUse', []).append({'matcher': 'Bash', 'hooks': [{'type': 'command', 'command': 'python3 "%s/guard.py"' % d, 'timeout': 10}]})
    h.setdefault('SessionStart', []).append({'hooks': [{'type': 'command', 'command': 'bash "%s/session.sh"' % d, 'timeout': 30}]})
s.pop('hooks', None)
if h:
    s['hooks'] = h
first = d + '/settings.before.json'
if do == 'remove' and os.path.exists(first) and json.load(open(first)) == s:
    put(f, open(first).read())          # nobody changed it: the same bytes as before
elif s or old:
    put(f, json.dumps(s, indent=2, ensure_ascii=False) + '\n')
t = open(z).read() if os.path.exists(z) else ''
t = re.sub(r'(?ms)^# >>> ApolloCrossDev default toolchain.*?^# <<< ApolloCrossDev\n', '', t)
if do == 'add':
    t += ('# >>> ApolloCrossDev default toolchain (Setup/default-toolchain/setup.sh undo removes this)\n'
          'export APOLLOCROSSDEV="%s"\ncase ":$PATH:" in *":%s:"*) ;; *) export PATH="$PATH:%s" ;; esac\n'
          '# <<< ApolloCrossDev\n' % (acd, bin, bin))
if t or os.path.exists(z):
    put(z, t)
P
}

case "$1" in
install)
  for t in m68k-amigaos-gcc vasmm68k_mot vlink; do [ -x "$BIN/$t" ] || die "$BIN/$t is missing: install ApolloCrossDev first"; done
  [ ! -L "$SET" ] && [ ! -L "$ENVF" ] || die "$SET or $ENVF is a link: change it by hand"
  [ ! -s "$SET" ] || python3 -m json.tool "$SET" >/dev/null || die "$SET is not valid JSON"
  if [ -e "$AKB/.git" ]; then
    [ -z "$(git -C "$AKB" status --porcelain --untracked-files=no)" ] || die "$AKB has uncommitted changes: commit them first"
    git -C "$AKB" fetch -q origin main
  else
    [ ! -e "$AKB" ] || die "$AKB is not a git checkout"
    git clone -q "$URL" "$AKB"
  fi
  mkdir -p "$D"
  B=$(git -C "$AKB" branch --show-current)
  if [ "$B" != main ]; then
    [ -n "$B" ] || { B="saved/before-toolchain-$(date +%Y%m%d%H%M)"; git -C "$AKB" branch "$B"; }
    git -C "$AKB" checkout -q main 2>/dev/null || git -C "$AKB" checkout -q -b main origin/main
    echo "$B" > "$D/akb-branch"      # that branch stays, with all its commits
  fi
  git -C "$AKB" merge -q --ff-only origin/main || die "$AKB: main has commits of its own, merge them first"
  [ -e "$D/settings.before.json" ] || [ ! -f "$SET" ] || cp -p "$SET" "$D/settings.before.json"
  cp "$HERE/guard.py" "$HERE/session.sh" "$D/"
  edit add
  "$0" status; echo "New sessions use it; running ones after a restart." ;;
undo)
  edit remove
  if [ -f "$D/akb-branch" ]; then git -C "$AKB" checkout -q "$(cat "$D/akb-branch")" || echo "$AKB stays on main"; fi
  [ ! -d "$D" ] || mv "$D" "$D.undone-$(date +%Y%m%d%H%M%S)"
  "$0" status ;;
status)
  echo "hooks:     $(grep -c 'apollo-toolchain/' "$SET" 2>/dev/null || true) of 2 in $SET"
  echo "zshenv:    $(grep -c '^# >>> ApolloCrossDev' "$ENVF" 2>/dev/null || true) of 1 block in $ENVF"
  echo "AKB:       $(git -C "$AKB" log -1 --format='%h %cs' 2>/dev/null) on '$(git -C "$AKB" branch --show-current 2>/dev/null)'"
  echo "toolchain: $("$BIN/vasmm68k_mot" -v 2>/dev/null | head -1)"
  echo "           $("$BIN/m68k-amigaos-gcc" --version 2>/dev/null | head -1)" ;;
*) echo "usage: setup.sh install | undo | status"; exit 2 ;;
esac
