#!/usr/bin/env python3
"""Claude Code hook (PreToolUse, Bash): only ApolloCrossDev builds 68k code.

Reads the hook's JSON on stdin. Denies a command that runs another m68k compiler,
assembler or linker: by path, through a variable or PATH, in a container, or in a
script or Makefile that the command starts. Looking at such files is fine.
It is a guard against picking the wrong tool by accident, not a sandbox: it can't
see what a program does once it runs.
"""
import json, os, re, shlex, sys

HOME = os.path.expanduser('~')
ACD = os.environ.get('APOLLOCROSSDEV') or HOME + '/ApolloCrossDev'
GCC = ACD + '/Compilers/GCC-6.50-Dev'
# our own test builds of vasm and GCC
TEST = [HOME + '/ApolloProjects/scratch', '/tmp/claude-%d' % os.getuid()]
OK_WORD = 'APOLLO_OTHER_TOOLCHAIN'
TOOL = re.compile(r'^(m68k-[\w.-]*?-?(gcc|g\+\+|c\+\+|cpp|cc|as|ld|ld\.bfd|collect2)(-[\d.]+\w*)?'
                  r'|vasm(m68k)?(_\w+)?|vlink|vc|vbccm68k|phxass|phxlnk|asm-?one|asmpro|devpac|genam|slink|blink)$', re.I)
IMAGE = re.compile(r'(m68k|amiga|vbcc|crosstools|bebbo)', re.I)
TOOLVAR = re.compile(r'^(PATH|CC|CXX|CPP|AS|LD|ASM|\w*VASM|\w*COMPILER|\w*PREFIX|\w*CROSS\w*|\w*TOOLCHAIN\w*)$')
WRAP = {'time', 'env', 'nice', 'nohup', 'exec', 'command', 'sudo', 'xargs', 'arch', 'caffeinate', 'timeout',
        'then', 'do', 'else', 'elif', 'if', 'while', 'until', '!', '{'}
SHELL = {'sh', 'bash', 'zsh', 'dash', 'source', '.', 'eval'}
ASSIGN = re.compile(r'^([A-Za-z_]\w*)\+?=(.*)$', re.S)


def inside(p, d):
    return p == d or p.startswith(d.rstrip('/') + '/')


def allowed(p):
    r = os.path.realpath(p)
    return any(inside(r, os.path.realpath(t)) for t in [GCC] + TEST)


def expand(s, env):
    for _ in range(4):
        s = re.sub(r'\$\{(\w+):?-([^{}]*)\}', lambda m: env.get(m[1]) or os.environ.get(m[1]) or m[2], s)
        n = re.sub(r'\$(?:\{(\w+)\}|\((\w+)\)|(\w+))',
                   lambda m: env.get(m[1] or m[2] or m[3], os.environ.get(m[1] or m[2] or m[3], m[0])), s)
        if n == s:
            break
        s = n
    return re.sub(r'(^|[:=])~(?=/|$)', lambda m: m[1] + HOME, s)


def split(s):
    lex = shlex.shlex(s, posix=True, punctuation_chars='();<>|&\n')
    lex.whitespace, lex.commenters, lex.whitespace_split = ' \t\r', '', True
    return list(lex)


class Guard:
    def __init__(self, cwd):
        self.cwd, self.env, self.seen = cwd, {'HOME': HOME, 'PWD': cwd}, set()

    def path(self, s):
        return os.path.normpath(os.path.join(self.cwd, s))

    def tool(self, word):
        """word is run as a program"""
        if '/' not in word:
            if TOOL.match(word):
                for d in self.env.get('PATH', os.environ.get('PATH', '')).split(':'):
                    p = os.path.join(self.path(d or '.'), word)
                    if os.access(p, os.X_OK):
                        return None if allowed(p) else p
            return None
        p = self.path(word)
        if TOOL.match(os.path.basename(p)) or TOOL.match(os.path.basename(os.path.realpath(p))):
            # a path that isn't there, or with a variable that isn't known here, says nothing
            return p if os.access(p, os.X_OK) and not allowed(p) else None
        return None

    def value(self, name, v):
        """a variable that a build uses: a tool, or folders with tools"""
        if not TOOLVAR.match(name):
            return None
        for part in re.split(r'[\s:]+', v):
            if '/' not in part:
                continue
            p = self.path(part)
            if p.endswith('-'):                 # a prefix such as /opt/amiga/bin/m68k-amigaos-
                p = os.path.dirname(p)
            if not os.path.isdir(p):
                if self.tool(part):
                    return p
                continue
            for d in (p,) if name == 'PATH' else (p, p + '/bin'):
                try:
                    names = sorted(os.listdir(d))
                except OSError:
                    continue
                for f in names:
                    t = d + '/' + f
                    if f != 'vc' and TOOL.match(f) and os.path.isfile(t) and os.access(t, os.X_OK) and not allowed(t):
                        return t
        return None

    def file(self, f, make=False):
        """a script or Makefile that the command starts"""
        p = self.path(f)
        if p in self.seen or len(self.seen) > 20 or not os.path.isfile(p) or os.path.getsize(p) > 300000:
            return None
        self.seen.add(p)
        with open(p, encoding='latin-1') as h:
            s = h.read()
        if '\0' in s or (s.startswith('#!') and not make and not re.match(r'#!.*\b(ba|z|da|k)?sh\b', s)):
            return None
        return self.makefile(s) if make else self.text(s)

    def makefile(self, s):
        for line in s.replace('\\\n', ' ').split('\n'):
            m = re.match(r'^(?:export |override )?\s*([A-Za-z_]\w*)\s*(\+|:{1,3}|\?)?=\s*(.*)$', line)
            if m:
                if m[2] == '?' and m[1] in self.env:
                    continue
                v = expand(m[3].split(' #')[0], self.env)
                r = self.value(m[1], v)
                self.env[m[1]] = v
            elif line.startswith('\t'):
                r = self.text(re.sub(r'\$\((\w+)\)', r'${\1}', line.lstrip('@-+\t ')).replace('$$', '$'))
            else:
                m = re.match(r'^\s*-?include\s+(.+)$', line)
                r = m and next(filter(None, (self.file(x, True) for x in expand(m[1], self.env).split())), None)
            if r:
                return r
        return None

    def text(self, s):
        """shell text, one command line at a time"""
        lines, i = s.replace('\\\n', ' ').split('\n'), 0
        while i < len(lines):
            if not lines[i].strip() or lines[i].lstrip().startswith('#'):
                i += 1
                continue
            n, words = 1, None
            while i + n <= len(lines) and n <= 200:     # a quoted text can take several lines
                try:
                    words = split('\n'.join(lines[i:i + n]))
                    break
                except ValueError:
                    n += 1
            if words is None:
                n, words = 1, re.split(r'\s+|(?<=[;|&])|(?=[;|&])', lines[i])
            first = '\n'.join(lines[i:i + n])
            i += n
            # the text of a here document is no command, unless a shell reads it
            for m in re.finditer(r'(?<!<)<<-?\s*[\'"]?(\w+)[\'"]?', first):
                j = i
                while j < len(lines) and lines[j].strip() != m[1]:
                    j += 1
                if j < len(lines):
                    w = re.split(r'[;|&]\s*', first[:m.start()])[-1].split()
                    if w and os.path.basename(w[0]) in SHELL:
                        r = self.text('\n'.join(lines[i:j]))
                        if r:
                            return r
                    i = j + 1
            r = self.words(words)
            if r:
                return r
        return None

    def words(self, words):
        cmd = []
        for w in words + [';']:
            if w and set(w) <= set('();|&\n'):
                r = self.command(cmd)
                if r:
                    return r
                cmd = []
            elif w.startswith('#') and not cmd:
                cmd = ['#']
            elif w:
                for x in re.findall(r'\$\((?!\w+\))([^()]*)\)|`([^`]*)`', w):   # inside a quoted word
                    r = self.text(x[0] or x[1])
                    if r:
                        return r
                cmd.append(w)
        return None

    def command(self, w):
        w = [expand(x, self.env) for x in w]
        put, export = [], False
        while w:
            m = ASSIGN.match(w[0])
            name = os.path.basename(w[0])
            if m:
                put.append((m[1], m[2]))
                w = w[1:]
            elif name in ('export', 'typeset', 'local', 'declare', 'readonly'):
                export, w = True, w[1:]
            elif name in WRAP or name == '$':
                k = 1           # with the options of env, nice, timeout, xargs ...
                while k < len(w) and (w[k].startswith('-') or re.match(r'^\d+[smh]?$', w[k])):
                    k += 1
                w = w[k:]
            else:
                break
        old = dict(self.env)
        for n, v in put:
            # X=old/vasm alone is only a name; it counts when a command gets it
            if w or export or n == 'PATH':
                r = self.value(n, v)
                if r:
                    return r
            self.env[n] = v
        r = self.run(w) if w and not export else None
        if w and not export:
            self.env = old
        return r

    def run(self, w):
        name = os.path.basename(w[0])
        if name == 'cd':
            d = self.path(w[1]) if len(w) > 1 else HOME
            if os.path.isdir(d):
                self.cwd = d
            return None
        r = self.tool(w[0])
        if r:
            return r
        if name in ('docker', 'podman', 'container') and 'run' in w:
            for x in w[w.index('run') + 1:]:
                if not x.startswith(('-', '/', '.')) and '=' not in x and ':/' not in x and IMAGE.search(x):
                    return 'the container ' + x
        if name == 'eval':
            return self.text(' '.join(w[1:]))
        if name in SHELL:
            for k, x in enumerate(w[1:], 1):
                if re.match(r'^-[a-z]*c$', x):
                    return self.text(w[k + 1]) if k + 1 < len(w) else None
                if not x.startswith('-'):
                    return self.file(x)
            return None
        if name in ('make', 'gmake'):
            return self.make(w[1:])
        return self.file(w[0]) if '/' in w[0] else None

    def make(self, a):
        old, files, r, k = self.cwd, [], None, 0
        while k < len(a) and not r:
            x = a[k]
            m = ASSIGN.match(x)
            if x in ('-C', '-f') and k + 1 < len(a):
                k += 1
                if x == '-C':
                    self.cwd = self.path(a[k])
                else:
                    files.append(a[k])
            elif x.startswith('-C') and len(x) > 2:
                self.cwd = self.path(x[2:])
            elif m:
                r = self.value(m[1], m[2])
                self.env[m[1]] = m[2]
            k += 1
        for f in files or ('GNUmakefile', 'makefile', 'Makefile'):
            if not r and os.path.isfile(self.path(f)):
                r = self.file(f, make=True)
                break
        self.cwd = old
        return r


def main():
    d = json.load(sys.stdin)
    c = (d.get('tool_input') or {}).get('command') or ''
    if d.get('tool_name') not in (None, 'Bash') or not c:
        return
    r = Guard(d.get('cwd') or os.getcwd()).text(c)
    if not r:
        return
    if re.match(r'\s*' + OK_WORD + r'=1\s', c):
        out, why = 'ask', 'This runs a 68k tool outside ApolloCrossDev: %s. Allow it only if you agreed to it.' % r
    else:
        out, why = 'deny', ('ApolloCrossDev is the only toolchain for 68k code, and this command uses %s. '
                            'Use the tools in %s/bin (on PATH: m68k-amigaos-gcc, vasmm68k_mot, vlink). '
                            'If the build really needs the other tool, stop and ask the user. Only after '
                            'their yes: start the command with %s=1, which asks them to confirm.' % (r, GCC, OK_WORD))
    print(json.dumps({'hookSpecificOutput': {'hookEventName': 'PreToolUse', 'permissionDecision': out,
                                             'permissionDecisionReason': why}}))


if __name__ == '__main__':
    main()
