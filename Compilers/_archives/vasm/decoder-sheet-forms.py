#!/usr/bin/env python3
"""Write the instructions of the decoder sheet that vasm 2.0g lacked, with their words, as a plain list.
The words come from the bit patterns of the sheet (AKB core/cpu-68080/decoder/*.md), not from vasm.
   python3 decoder-sheet-forms.py <ApolloKnowledgeBase checkout> > decoder-sheet-forms.txt"""
import re,subprocess,sys
akb=sys.argv[1]; P={}
for f in ('ammx','int-0','int-4','3dnow'):
    t=subprocess.run(['git','-C',akb,'show','origin/main:core/cpu-68080/decoder/%s.md'%f],capture_output=True,text=True,check=True).stdout
    for l in t.split('\n'):
        c=[x.strip() for x in l.split('|')]
        if len(c)>5 and c[2].startswith('`') and not c[1].startswith('free'): P.setdefault(re.sub(r' \((AMMX|marked)\)','',c[1]),(c[2].strip('`'),c[3].strip('`'),c[4]))
def bits(pat):
    """[(field name, bit)] from bit 15 to 0: every cell of the pattern"""
    out=[]; i=0
    while i<len(pat):
        m=re.match(r'([A-Za-z0-9#<>./-]+(?: [A-Za-z]+(?=\())?)\((\d+)\)',pat[i:])
        if pat[i]==' ': i+=1; continue
        # a word directly followed by (n) is a field, everything else is single letters
        j=i
        while j<len(pat) and pat[j]!=' ': j+=1
        rest=pat[i:]
        m=re.match(r'((?:Count Repeat|Mask Dn|[A-Za-z]+(?:-[A-Za-z]+)?|<<>>|<<))\((\d+)\)',rest)
        if m: out+=[(m[1],k) for k in range(int(m[2])-1,-1,-1)]; i+=m.end(); continue
        # letters before a field in the same group, such as 1AA or 'BD'
        m=re.match(r'([01ABDCFLRw])',rest); assert m,(pat,rest); out.append((m[1],None)); i+=1
    assert len(out)==16,(pat,len(out),out); return out
def enc(key,f1,f2,w1=None,w2=None):
    p1,p2,st=P[key]; assert st=='yes',(key,st); r=[]
    for pat,f in ((p1,f1),(p2,f2)):
        v=0; seen={}
        for n,k in bits(pat):
            if n in '01' : b=int(n)
            elif k is None:
                # several single cells with one letter: first is the high bit
                tot=sum(1 for a,x in bits(pat) if a==n and x is None); seen[n]=seen.get(n,0)+1
                b=(f[n]>>(tot-seen[n]))&1
            else: b=(f[n]>>k)&1
            v=v<<1|b
        r.append(v)
    return r
hx=lambda ws:' '.join('%04x'%w for w in ws)
out=[]
def t(src,ws,key): out.append((src,hx(ws),key))
MEM=[('(a2)',0x12,[]),('(a3)+',0x1b,[]),('-(a7)',0x27,[]),('(-8,a5)',0x2d,[0xfff8]),('(4,a1,d2.l*2)',0x31,[0x2a04])]
VR=[0,1,7,8,15,16,23,24,31]
def vea(n): return ('v%d'%n,n&15,[],n>>4)
EAS=[vea(n) for n in VR]+[(s,e,x,0) for s,e,x in MEM]
def amx(key,eas,b,d,ea,x=(),a=0,src=None,b6=0x40):
    w=enc(key,{'A':a,'B':b>>4,'D':d>>4,'EA':ea,'0':0},{'Reg-B':b&15,'Reg-Dest':d&15,'StartReg':b&15,'Count Repeat':d&15,'Mask Dn':d&15})
    return [w[0],w[1]|b6]+list(x)
IMM=('#$1122334455667788',0x3c,[0x1122,0x3344,0x5566,0x7788],0)
dn=lambda n:'d%d'%n if n<8 else 'e%d'%(n-8)
three={'vand':'VAND (ea),B,D','vor':'VOR (ea),B,D','veor':'VEOR (ea),B,D','vandn':'VANDN (ea),B,D','vnor':'VNOR (ea),B,D','bsel':'BSEL',
 'vadd.b':'VADD.B (ea),B,D','vadd.w':'VADD.W (ea),B,D','vsub.b':'VSUB.B (ea),B,D','vsub.w':'VSUB.w (ea),B,D','vaddus.b':'VADDus.B (ea),B,D','vaddus.w':'VADDus.w (ea),B,D',
 'vsubus.b':'VSUBus.B (ea),B,D','vsubus.w':'VSUBus.w (ea),B,D','vmul88':'VMUL88 (ea),B,D','vmula':'VMULA (ea),B,D','vmulhw':'VMULHW (ea),B,D','vmullw':'VMULLW (ea),B,D','vavg.b':'VAVG.B (ea),B,D'}
for n,k in three.items():
    for i,(s,e,x,a) in enumerate(EAS+[IMM]):
        b,d=VR[(i*2+1)%9],VR[(i*4+3)%9]; t('%s %s,v%d,v%d'%(n,s,b,d),amx(k,0,b,d,e,x,a),k)
for n in ('mergeb','mergew','mergel'):
    for i,(s,e,x,a) in enumerate(EAS+[IMM]):
        b,d=VR[(i*2+1)%9],VR[(i*4+3)%8]; t('%s %s,v%d,%s'%(n,s,b,'v%d:v%d'%(d,d+1) if i&1 else 'v%d'%d),amx(n.upper(),0,b,d,e,x,a),n.upper())
for n,k in (('c2p','C2P'),('p2c','P2C'),('unpackpix','UNPACKPIX'),('unpackbusw','UNPACKBUSW'),('vlsr1','VLSR1'),('vlsl1','VLSL1')):
    for i,(s,e,x,a) in enumerate(EAS+[IMM]):
        d=VR[(i*4+3)%8]; p=n.startswith('unpack') and i&1; t('%s %s,%s'%(n,s,'v%d:v%d'%(d,d+1) if p else 'v%d'%d),amx(k,0,0,d,e,x,a),k)
for n,k in (('packuswb','PACKUSWB B,D,(ea)'),('packpix','PACKPIX B.D(EA)')):
    for i,(s,e,x,a) in enumerate(EAS):
        b,d=VR[(i*2+1)%9],VR[(i*4+3)%9]; t('%s v%d,v%d,%s'%(n,b,d,s),amx(k,0,b,d,e,x,a),k)
for i,(s,e,x,a) in enumerate(EAS):
    b,d=VR[(i*2+1)%9],VR[(i*4+3)%9]; t('storemask v%d,%s,%s'%(b,dn(d),s),amx('STOREMask B,mask,(ea)',0,b,d,e,x,a),'STOREMask')
for n,k,c,lo in (('vloadm','VLOADM','v',1),('vstorem','VSTOREM B-D,(Ea)','v',0),('dataldm','DATALDM','d',1),('datastm','DATASTM','d',0),('addrldm','ADDRLDM','a',1),('addrstm','ADDRSTM','a',0)):
    for s,e,x in MEM:
        for f,l in ((0,0),(2,5),(7,8),(8,15))+(() if c=='a' else ((0,31),(16,31),(31,31),(18,21))):
            r='%s%d'%(c,f)+('-%s%d'%(c,l) if l>f else '')
            t('%s %s'%(n,s+','+r if lo else r+','+s),amx(k,0,f,l-f,e,x,0,b6=0x40 if c!='a' else 0),k)
for n,im in (('splatb',[0x0080]),('splatw',[0x8001]),('splatl',[0x1234,0x5678])):
    for i,d in enumerate(VR): t('%s %s,v%d'%(n,dn(VR[-1-i]),d),amx(n.upper(),0,0,d,VR[-1-i]&15,(),VR[-1-i]>>4),n.upper())
    for s,e,x in MEM: t('%s %s,v20'%(n,s),amx(n.upper(),0,0,20,e,x),n.upper())
    t('%s #$%s,v24'%(n,{'splatb':'80','splatw':'8001','splatl':'12345678'}[n]),amx(n.upper(),0,0,24,0x3c,im),n.upper())
# integer unit
D2=[('v%d'%n,n&7,n>>3) for n in VR]+[('(a1)',0x11,0),('(a7)+',0x1f,0),('-(a0)',0x20,0)]
S2=[('v%d'%n,n&7,n>>3,[]) for n in VR]+[(s,e,0,x) for s,e,x in MEM[:4]+[('$12345678',0x39,[0x1234,0x5678])]]
for n,k in (('vmove8','VMOVE8'),('vmove16','VMOVE16'),('vmove16.bm','VMOVE16.bm'),('vmove16.wm','VMOVE16.wm'),('vmove16c','VMOVE16C'),('vmove16c.bm','VMOVE16C.BM'),('vmove16c.wm','VMOVE16C.wm')):
    for i,(s,e,a,x) in enumerate(S2):
        ds,de,b=D2[(i*5+2)%len(D2)]; c=VR[(i*2)%9]; cnt=n.startswith('vmove16c')
        w=enc(k,{'nEA':e},{'AA'[0]:a,'B':b,'EA-B':de,'Reg-count':(c&15)<<1|c>>4}); t('%s %s%s,%s'%(n,dn(c)+',' if cnt else '',s,ds),w+x,k)
for s,e,x in MEM:
    for n in ('clr8','clr16'): t('%s %s'%(n,s),enc(n.upper(),{'nEA':e},{'A':0})+x,n.upper())
for n,k,sto in (('movex.w','MOVEX.W',1),('movex.l','MOVEX.L',1),('moveh.w','MOVEH.W',1),('movs.b','MOVS.B',0),('movs.w','MOVS.W',0),('movz.b','MOVZ.B',0),('movz.w','MOVZ.W',0)):
    for i,(s,e,a,x) in enumerate([(dn(v),v&7,v>>3,[]) for v in VR]+[(s,e,0,x) for s,e,x in MEM]):
        b=VR[(i*4+3)%9]
        t('%s %s,%s'%(n,s,dn(b)),enc(k,{'nEA':e},{'Reg-B':b&7,'B':b>>3,'D':0,'A':a})+x,k)
        if sto and e>7: t('%s %s,%s'%(n,dn(b),s),enc(k,{'nEA':e},{'Reg-B':b&7,'B':b>>3,'D':1,'A':0})+x,k)
rn=lambda r:(('a%d'%(r-100)),8+r-100,0) if r>=100 else (dn(r),r&7,r>>3)
for n in ('move2.b','move2.w','move2.l'):
    for i,(s,e,x) in enumerate(MEM):
        for b,c in ((2,3),(0,101),(103,107),(8,31),(17,100)):
            bs,bf,bb=rn(b); cs,cf,cc=rn(c)
            for st in (0,1): t('%s %s'%(n,'%s:%s,%s'%(bs,cs,s) if st else '%s,%s:%s'%(s,bs,cs)),enc(n.upper(),{'nEA':e},{'Reg-B':bf,'Reg-C':cf,'B':bb,'C':cc,'D':st,'A':0})+x,n.upper())
for k in [k for k in P if k.startswith('M') and '32*32 => 64' in k and 'AC' in k]:
    n=k.split('.')[0].lower(); p2=P[k][1].split(' +')[0]; P[k]=(P[k][0],p2.replace('<<>>(1) <<(1)','S(2)').replace('<<>>(1) <<>>(1)','S(2)'),P[k][2])
    for i,(s,e,a,x) in enumerate([(dn(v),v&7,v>>3,[]) for v in VR]+[(s,e,0,x) for s,e,x in MEM]):
        b=VR[(i*4+3)%9]; sh=(0,1,3)[i%3]; two=len(n)==5
        for A,B in (((0,1),(1,0)) if two else ((0,0),(1,1))):
            w=0x0020|{'maac':0,'msac':0xc00,'masac':0x400,'mssac':0xc00,'maaac':0}[n]|(b&7)<<12|a<<8|(b>>3)<<6|B<<4|sh<<2|A
            t('%s.l %s,%s%s,acc%d%s'%(n,s,dn(b),{0:'',1:'<<',3:'>>'}[sh],A,',acc%d'%B if two else ''),[0x4c00|e,w]+x,k)
# FPU with FP0-FP31 (the sheet's NEWFPU tab): R, FF = 1, 11 register; 0, 00 long; 0, 01 single; 0, 10 double in memory
SZ={'.l':0,'.s':1,'.d':2}
FI={'.l':('#5',[0,5]),'.s':('#1.5',[0x3fc0,0]),'.d':('#1.5',[0x3ff8,0,0,0])}
FM=MEM+[('$1234.w',0x38,[0x1234]),('$12345678',0x39,[0x1234,0x5678]),('(*+12,pc,d0.l)',0x3b,[0x0808])]
def fpu(key,ea,b=0,d=0,a=0,r=0,ff=0):
    return enc(key,{'A':a,'B':b>>4,'D':d>>4,'EA':ea},{'Reg-B':(d if key.startswith('FCMP') else b)&15,'Reg-Dest':(b if key.startswith('Fload') else d)&15,'Count Repeat':d&15,'R':r,'F':ff})
def forms(n,key,three=0,fixed=None,low=1):
    """every kind of first operand; low = 0: only forms with one of FP8-FP31"""
    k=0
    def regs(hi):
        nonlocal k; k+=1
        b,d=VR[(k*2+1)%9],VR[(k*4+3)%9]
        if hi and not low and d<8: d+=8
        if fixed: return '',0,0
        if key.startswith('Fload'): return ',fp%d'%d,d,0
        return (',fp%d,fp%d'%(b,d) if three else ',fp%d'%d),b if three else 0,d
    for v in VR:
        t_,b,d=regs(v<8); t('%s fp%d%s'%(n,v,t_),fpu(key,v&15,b,d,v>>4,1,3),key)
    for z in '.l','.s':
        for v in 0,7: t_,b,d=regs(1); t('%s%s d%d%s'%(n,z,v,t_),fpu(key,v,b,d,0,0,SZ[z]),key)
    for z in SZ:
        for s,e,x in FM+[(FI[z][0],0x3c,FI[z][1])]: t_,b,d=regs(1); t('%s%s %s%s'%(n,z,s,t_),fpu(key,e,b,d,0,0,SZ[z])+x,key)
for n in ('fadd','fsub','fmul','fdiv'): forms(n,n.upper()+' (ea),FB,FD',1)
for n,o in (('fsqrt','FD'),('fneg','FD'),('fabs','FD'),('fcmp','FB'),('fint','FB'),('fintrz','FB')):
    forms(n+'n','%s (ea),%s'%(n.upper(),o)); forms(n,'%s (ea),%s'%(n.upper(),o),low=0)
forms('ftstn','FTST (ea)',fixed=1)
forms('fload','Fload')
for z in SZ:
    for i,(s,e,x) in enumerate([(s,e,x) for s,e,x in FM if 'pc' not in s]+([('d0',0,[]),('d7',7,[])] if z!='.d' else [])):
        b=VR[(i*4+3)%9]; t('fstore%s fp%d,%s'%(z,b,s),fpu('Fstore',e,b,ff=SZ[z])+x,'Fstore')
# a long, rounded to zero: R = 1, FF = 00 signed, 11 unsigned
for n,f in ('fstorerz.l',0),('fstoreurz.l',3):
    for i,(s,e,x) in enumerate([(s,e,x) for s,e,x in FM if 'pc' not in s]+[('d0',0,[]),('d7',7,[])]):
        for b in VR[(i*4+3)%9],VR[(i*2+1)%9]: t('%s fp%d,%s'%(n,b,s),fpu('Fstore',e,b,r=1,ff=f)+x,'Fstore')
for s,e,x in FM:
    for f,l in ((0,0),(1,3),(7,8),(0,31),(18,20),(31,31)):
        r_='fp%d'%f+('-fp%d'%l if l>f else '')
        t('floadm.d %s,%s'%(s,r_),fpu('FloadM',e,f,l-f,ff=2)+x,'FloadM')
        if 'pc' not in s: t('fstorem.d %s,%s'%(r_,s),fpu('FstoreM',e,f,l-f,ff=2)+x,'FstoreM')
for s,w,k in out: print('%-44s %-34s ; %s'%(s,w,k))
