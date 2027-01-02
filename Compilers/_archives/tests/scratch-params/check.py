import sys,collections
d=collections.defaultdict(set)
for l in open(sys.argv[1]):
    a=l.split()
    if len(a)==2:d[a[1]].add(a[0])
n=0
for f,k in sorted(d.items()):
    if {'C','d'}<=k or {'c','D'}<=k or {'c','C'}<=k or {'d','D'}<=k: print('MIXED',f,k);n+=1
    elif 'C' in k and 'D' not in k: print('NOT DEFINED',f);n+=1
print(len(d),'functions',n,'wrong')
