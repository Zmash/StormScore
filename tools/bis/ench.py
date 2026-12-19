from final import *
R=json.load(open('sets.json')); g=dict(R['quick+buy']); g['main_hand']=13285
T={'head':1,'shoulder':3,'back':4,'chest':5,'wrist':6,'hands':7,'legs':9,'feet':10,'main_hand':13}
E=D['enchants']; seen={}
def run(a):
    s,e=a
    try: return bonus(g,'hit_rating=20',it=8000,enc={**ENC,s:e})
    except Exception: return None
for s,t in T.items():
    c={}
    for x in E:
        if x['type']!=t and t not in x.get('extraTypes',[]): continue
        S2=x.get('stats') or []; useful=any(len(S2)>k and S2[k] for k in (0,1,3,4,14,15,17,18,20,21,31,6,7,8,9,10,11)) or t==13
        if x.get('enchantType')==2: continue
        if useful: c[x['effectId']]=x
    if t==13 : c={k:x for k,x in c.items() if x.get('enchantType') in (None,1)}
    none=bonus(g,'hit_rating=20',it=8000,enc={k:v for k,v in ENC.items() if k!=s})
    L=[(s,e) for e in c]; r=par(run,L)
    print('##',s,[(x['name'].split(' - ')[-1],e,round(v-none,1),x.get('phase')) for v,e,x in sorted(((v,e,c[e]) for (q,e),v in zip(L,r) if v),key=lambda z:-z[0])[:9]],flush=True)
