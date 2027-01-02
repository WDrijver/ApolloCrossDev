# mk.sh: p1..p60 (C up to 30, C++ from 31) and main.c, in the current folder
python3 "$(dirname "$0")/gen.py"
{ echo '#include <stdio.h>'; for s in $(seq 60); do echo "unsigned t$s(void);"; done; echo 'int main(void){'
for s in $(seq 60); do echo "printf(\"p$s %08x\\n\",t$s());fflush(stdout);"; done; echo 'return 0;}'; } > main.c
