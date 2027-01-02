# random calls with many kinds of parameters, caller and callee in separate files
import random
T=['int','int','unsigned','short','signed char','long long','double','double','float','int*','double*','const char*','struct S3','struct S12','struct S1']
H='''#ifndef P_H
#define P_H
#include <stdarg.h>
struct S1{signed char a;};struct S3{short a;signed char b;};struct S12{int a;double b;};
typedef unsigned U;
static inline U hi(U h,long long v){return (h*31+(U)v)^((U)(v>>32)*7+(h>>9));}
static inline U hd(U h,double v){return hi(h,(long long)(v*16));}
extern int gi[16];extern double gd[16];extern const char gs[40];
#define NI __attribute__((noinline,noclone))
'''
def val(r,t,loc):
    if t=='int*':return '&gi[%d]'%r.randrange(16)
    if t=='double*':return '&gd[%d]'%r.randrange(16)
    if t=='const char*':return '&gs[%d]'%r.randrange(36)
    if t=='struct S1':return 's1(%d)'%r.randrange(-99,99)
    if t=='struct S3':return 's3(%d,%d)'%(r.randrange(-999,999),r.randrange(-99,99))
    if t=='struct S12':return 's12(%d,%d.5)'%(r.randrange(-999,999),r.randrange(-99,99))
    c=[n for n,u in loc if u in('int','unsigned','short','signed char','long long')] if t not in('double','float') else [n for n,u in loc if u in('double','float')]
    if c and r.random()<.6:
        e=r.choice(c)
        return '(%s)(%s%s%d)'%(t,e,r.choice('+-'),r.randrange(9)) if t in('double','float') else '(%s)((U)%s%s%d)'%(t,e,r.choice('+-^'),r.randrange(9))
    return {'double':'%d.25'%r.randrange(-99,99),'float':'%d.5f'%r.randrange(-99,99)}.get(t,'(%s)%d'%(t,r.randrange(-120,120)))
def use(n,t):
    if t in('double','float'):return 'h=hd(h,%s);'%n
    if t in('int*','const char*'):return 'h=hi(h,*%s);'%n
    if t=='double*':return 'h=hd(h,*%s);'%n
    if t=='struct S1':return 'h=hi(h,%s.a);'%n
    if t=='struct S3':return 'h=hi(h,%s.a*3+%s.b);'%(n,n)
    if t=='struct S12':return 'h=hi(h,%s.a);h=hd(h,%s.b);'%(n,n)
    return 'h=hi(h,%s);'%n
def main(seed,cpp):
    r=random.Random(seed);N=26;F=[];ext='cpp' if cpp else 'c'
    for i in range(N):
        a=[r.choice(T) for _ in range(r.choice([1,2,3,4,6,8,11,15,20]))]
        va=r.random()<.15
        if va:a.append('int')   # the last named parameter must not be a short or a float
        F.append((r.choice(['int','unsigned','double','long long','short','struct S12','float']),a,va))
    kind=[(r.choice('mvwsf') if cpp else 'f') for _ in F]
    h=H
    if cpp:h+='struct P1{virtual U z1(int,double)=0;int k1;virtual ~P1(){}};struct P2{virtual U z2(double*,int)=0;double k2;};struct O:P1,P2{int k;U z1(int,double);U z2(double*,int);\n'
    sig=lambda i,c='':'%s %sf%d(int dep%s%s)'%(F[i][0],c,i,''.join(',%s p%d'%(t,j) for j,t in enumerate(F[i][1])),',...' if F[i][2] else '')
    if cpp:
        for i in range(N):
            if kind[i]!='f':h+={'m':'NI ','v':'virtual ','w':'virtual ','s':'static NI '}[kind[i]]+sig(i)+';\n'
        h+='};extern O ob,*op;extern P2*q2;extern P1*q1;\n'
    for i in range(N):
        if kind[i]=='f':h+='extern NI '+sig(i)+';\ntypedef %s (*T%d)(int%s%s);extern T%d const V%d;\n'%(F[i][0],i,''.join(','+t for t in F[i][1]),',...' if F[i][2] else '',i,i)
    h+='''static inline struct S1 s1(int a){struct S1 s;s.a=a;return s;}
static inline struct S3 s3(int a,int b){struct S3 s;s.a=a;s.b=b;return s;}
static inline struct S12 s12(int a,double b){struct S12 s;s.a=a;s.b=b;return s;}
#endif
'''
    open('p%d.h'%seed,'w').write(h)
    parts=[['#include "p%d.h"\n'%seed] for _ in range(3)]
    def call(r,lo,loc,obj,tail=None):
        if lo>=N:return 'h=h*3+1;'
        j=tail or r.randrange(lo,min(N,lo+7));rt,a,va=F[j]
        ar='dep-1'+''.join(','+val(r,t,loc) for t in a)+(',7,2.5' if va else '')
        fn={'f':r.choice(['f%d','f%d','V%d'])%j,'s':'O::f%d'%j,'m':obj+'f%d'%j,'v':r.choice([obj,'op->'])+'f%d'%j,'w':'op->f%d'%j}[kind[j]]
        e='%s(%s)'%(fn,ar)
        if tail:return 'return %s;'%e
        if rt=='struct S12':return '{struct S12 t=%s;h=hi(h,t.a);h=hd(h,t.b);}'%e
        return 'h=%s(h,%s);'%('hd' if rt in('double','float') else 'hi',e)
    for i in range(N):
        rt,a,va=F[i];c='' if kind[i]=='f' else 'O::';obj='ob.'
        loc=[('p%d'%j,t) for j,t in enumerate(a)]
        b='{U h=%d;'%r.randrange(1<<20)
        if kind[i] in 'mvw':b+='h=hi(h,k);'
        order=list(loc);r.shuffle(order);cut=r.randrange(len(order)+1)
        b+=''.join(use(*x) for x in order[:cut])
        for _ in range(r.randrange(0,3)):b+=call(r,i+1,loc,obj)
        if r.random()<.3:
            by={}
            for n,t in loc:by.setdefault(t,[]).append(n)
            for t in by:r.shuffle(by[t])
            e='f%d(%s)'%(i,','.join(['dep-5']+[by[t].pop() for n,t in loc])+(',7,2.5' if va else ''))
            b+='if(dep>0)'+('{struct S12 t=%s;h=hi(h,t.a);h=hd(h,t.b);}'%e if rt=='struct S12' else 'h=%s(h,%s);'%('hd' if rt in('double','float') else 'hi',e))
        if cpp and r.random()<.4:b+='h=hi(h,q2->z2(&gd[%d],%d));h=hi(h,q1->z1(dep,%d.5));'%(r.randrange(16),r.randrange(99),r.randrange(99))
        b+=''.join(use(*x) for x in order[cut:])
        if va:b+='{va_list l;va_start(l,p%d);h=hi(h,va_arg(l,int));h=hd(h,va_arg(l,double));va_end(l);}'%(len(a)-1)
        js=[j for j in range(i+1,N) if F[j][0]==rt]   # a call in tail position
        if js and r.random()<.7:b+='if(h&3)'+call(r,i+1,loc,obj,r.choice(js))
        b+={'struct S12':'return s12((int)(h>>1),(double)(h&0xffff)/4);','double':'return (double)(h&0xfffff)/8;','float':'return (float)(h&0xffff)/4;','long long':'return ((long long)h<<20)^h;'}.get(rt,'return (%s)h;'%rt)+'}\n'
        parts[i%2].append(sig(i,c)+b)
    m=parts[2]
    if cpp:m.append('O ob,*op;P2*q2;P1*q1;U O::z1(int a,double b){return hd(a+k,b)+k1;}U O::z2(double*a,int b){return hd(b+k,*a)+(U)k2;}\n')
    for i in range(N):
        if kind[i]=='f':m.append('extern T%d const V%d;T%d const V%d=f%d;\n'%((i,)*5))
    m.append('int gi[16];double gd[16];extern const char gs[40];const char gs[40]="The quick brown fox jumps over the lazy";\n')
    m.append('#ifdef __cplusplus\nextern "C"\n#endif\nunsigned t%d(void){U h=1;int i,dep=12;for(i=0;i<16;i++){gi[i]=i*77-300;gd[i]=i*1.25-7;}\n'%seed)
    if cpp:m.append('op=&ob;q1=op;q2=op;ob.k=5;ob.k1=9;ob.k2=4;\n')
    for i in range(N):m.append(call(r,i,[],'ob.').replace('dep-1','dep')+'\n')
    m.append('return h;}\n')
    # every program has its own names
    import re
    for k in range(3):
        s=re.sub(r'\b(f\d+|V\d+|gi|gd|gs|ob|op|q1|q2|O|P1|P2)\b',lambda x:x.group(0)+'_%d'%seed,''.join(parts[k]))
        open('p%d_%d.%s'%(seed,k,ext),'w').write(s)
    s=open('p%d.h'%seed).read()
    open('p%d.h'%seed,'w').write(re.sub(r'\b(f\d+|V\d+|gi|gd|gs|ob|op|q1|q2|O|P1|P2)\b',lambda x:x.group(0)+'_%d'%seed,s))
for s in range(1,61):main(s,s>30)
