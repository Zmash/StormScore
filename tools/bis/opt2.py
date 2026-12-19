from opt import *
W={'0':.39,'1':.25,'3':.46,'4':.37,'14':.197,'18':.54,'20':.45,'21':.93,'31':.2,'13':.07}
def ep(i,h): return sum(W.get(k,h if k=='17' else 0)*v for k,v in st(i).items())
GRP={'finger1':'finger','finger2':'finger','trinket1':'trinket','trinket2':'trinket'}
def wd(i): return I[i]['scalingOptions']['0'].get('unroundedDps',0)
def poolfor(s,cats,n=7):
    k=GRP.get(s,s); L=[i for i in U if SLOT[I[i]['type']]==k and CATS[i] in cats and I[i].get('quality',0)>=3 and not I[i].get('randomSuffixOptions')]
    if k=='main_hand': return sorted(L,key=lambda i:-(wd(i)*2.3+ep(i,.5)))[:16]
    if k=='ranged': return L
    if k=='trinket': return sorted(L,key=lambda i:-ep(i,.9))[:10]+[i for i in L if I[i].get('itemEffects') and I[i].get('reqLvl',0)>=45][:60]
    S={*sorted(L,key=lambda i:-ep(i,0))[:n],*sorted(L,key=lambda i:-ep(i,1.0))[:n]}|{i for i in WEB[k] if i in L}
    return list(S)
EASY={'dungeon','quest','reals'}; FULL=EASY|{'craft','world','rep','t05','vendor'}
def ok(g):
    for a in ('finger','trinket'):
        if g[a+'1']==g[a+'2']: return False
    return sum(g[t] in (272437,272438,272439,272440) for t in ('trinket1','trinket2'))<2
def climb(g,cats,tal='Standard',it=3000,rounds=4,log=True):
    P={s:poolfor(s,cats) for s in g}; cur=dps(g,tal,it)
    for r in range(rounds):
        c=[]
        for s in g:
            for i in P[s]:
                h={**g,s:i}
                if i!=g[s] and ok(h): c.append((s,i,h))
        v=many([((h,tal),dict(it=it)) for _,_,h in c]); v=[(x,s,i) for x,(s,i,_) in zip(v,c) if not isinstance(x,str)]
        v.sort(reverse=True)
        # best single per slot, then pairs/triples of the best few so that hit can move between slots
        top=[]; seen=Counter()
        for x,s,i in v:
            if seen[s]<3: seen[s]+=1; top.append((x,s,i))
        top=top[:26]; J=[]
        for a,b in itertools.combinations(top,2):
            if a[1]!=b[1]:
                h={**g,a[1]:a[2],b[1]:b[2]}
                if ok(h): J.append(h)
        for x,s,i in top[:6]: J.append({**g,s:i})
        w=many([((h,tal),dict(it=it)) for h in J]); x,h=max(((x,n) for n,x in enumerate(w) if not isinstance(x,str)))[0:2]; h=J[h]
        if x<=cur+.4: break
        if log: print(round(x,1),{s:I[h[s]]['name'] for s in h if h[s]!=g[s]},flush=True)
        g,cur=h,x
    return g,cur
if __name__=='__main__':
    import time
    for s in A: print(s,len(poolfor(s,EASY)),len(poolfor(s,FULL)),[I[i]['name'] for i in poolfor(s,FULL) if i not in WEB[GRP.get(s,s)]][:14])
    unk=[i for i in U if CATS[i]=='unknown' and I[i].get('quality',0)>=3]
    for k in set(SLOT.values()): print('unknown',k,[(I[i]['name'],i,round(ep(i,.5))) for i in sorted((i for i in unk if SLOT[I[i]['type']]==k),key=lambda i:-ep(i,.5)-wd(i))[:5]])
