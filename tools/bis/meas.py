from opt2 import *
import hashlib,time
BAN=re.compile("^Sentinel|Songstone of Iron|Stormpike|^Warden's Signet|^Watcher's Signet")
def bonus(g,b,tal='Standard',it=5000,enc=ENC):
    x=txt(g,TAL[tal],it,enc,180)
    if b: x=x.replace('\n\nitem_swap',f'\n  bonus_stats(stats({b}))\n\nitem_swap',1)
    k=hashlib.md5(x.encode()).hexdigest()
    if k in cache: return cache[k]
    v=raw(x)['dps']['avg']
    with lock: cache[k]=v
    return v
def par(f,L,n=10):
    def q(a):
        try: return f(a)
        except Exception as e: return None
    with ThreadPoolExecutor(n) as ex: r=list(ex.map(q,L))
    json.dump(cache,open('cache.json','w')); return r
# neutral context: good quick gear without set pieces, plenty of hit
C0=dict(A,hands=18368,legs=227020,feet=22240,chest=11726,trinket2=11815); SUR='hit_rating=80'
SPARE={'finger':272408,'trinket':272437}
if __name__=='__main__':
    t=time.time(); out={}; P={}
    for s in ('head','neck','shoulder','back','chest','wrist','hands','waist','legs','feet','finger1','trinket1','main_hand','ranged'):
        k=GRP.get(s,s); L=[i for i in poolfor(s,FULL,9) if not BAN.search(NAME[i])]+[i for i in WEB[k] if not BAN.search(NAME[i])]
        if k=='trinket': L=[i for i in L if st(i) or I[i].get('itemEffects')]
        c=CUR.get(s); L+=[c] if isinstance(c,int) else []
        if s in('finger1','trinket1'): L.append(CUR[k+'2'])
        P[s]=list(dict.fromkeys(L))
    print({s:len(p) for s,p in P.items()},flush=True)
    base=bonus(C0,SUR); print('base',base,flush=True)
    for s,p in P.items():
        k=GRP.get(s); without={a:v for a,v in C0.items() if a!=s}
        e=None if s=='main_hand' else bonus(without,SUR)
        def one(i):
            if k and C0[k+'2']==i: # already worn in the other slot: measured next to a spare one
                w={**without,k+'2':SPARE[k]}; return bonus({**w,s:i},SUR)-bonus(w,SUR)+e
            return bonus({**C0,s:i},SUR)
        r=par(one,p)
        out[k or s]={'empty':e,'items':{i:v for i,v in zip(p,r) if v}}
        print('##',s,round(time.time()-t),[(NAME.get(i,i),round(v-(e or base),1),CATS.get(i)) for v,i in sorted(((v,i) for i,v in zip(p,r) if v),reverse=True)[:14]],'FEHLER',[NAME.get(i,i) for i,v in zip(p,r) if not v],flush=True)
        json.dump(out,open('meas.json' if MODE=='raid' else f'meas_{MODE}.json','w'))
