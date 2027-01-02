# mk.sh N: q1..qN and main.c (N must be 120 for eh.cpp and asm.c)
n=$1; m=$((n+4)); mkdir -p q; for i in $(seq 1 $n); do python3 gen.py $i > q/q$i.c; done
{ echo '#include <stdio.h>'; echo 'unsigned long abicall(void*); extern unsigned long abi_before[72],abi_after[72];'
for i in $(seq 1 $m); do echo "unsigned t$i(void);"; done
echo "unsigned (*const tab[])(void)={$(seq -s, -f 't%g' 1 $m)};"
cat <<'C'
#ifndef PD
#define PD 32
#endif
/* PD: the first persistent register of D8-D31 and of FP8-FP31 */
int main(void){int i,j;for(j=0;j<24;j++)abi_before[j]=0xA5000000+j*0x10101;
for(j=0;j<24;j++){abi_before[24+2*j]=0x3FF00000+j*0x10001;abi_before[25+2*j]=0x12345600+j;}
for(i=0;i<sizeof tab/sizeof*tab;i++){unsigned s=abicall((void*)tab[i]),bd=0,bf=0;
for(j=PD-8;j<24;j++){if(abi_after[j]!=abi_before[j])bd|=1u<<j;
if(abi_after[24+2*j]!=abi_before[24+2*j]||abi_after[25+2*j]!=abi_before[25+2*j])bf|=1u<<j;}
printf("q%d %08x%s",i+1,s,bd||bf?" CHANGED":"");if(bd||bf)printf(" d%06x f%06x",bd,bf);printf("\n");fflush(stdout);}return 0;}
C
} > main.c
