from final import *
R=json.load(open('sets.json')); g=dict(R['quick+buy']); g['main_hand']=13285
T={'head':1,'shoulder':3,'back':4,'chest':5,'wrist':6,'hands':7,'legs':9,'feet':10,'main_hand':13}
out={}
def run(a):
    s,e=a
    try: return bonus(g,'hit_rating=20',it=15000,enc={**ENC,s:e})
    except Exception as x: return None
for s,t in T.items():
    c={}
    for x in D['enchants']:
        if t!=x['type'] and t not in x.get('extraTypes',[]): continue
        if x.get('phase',1)>1 or x.get('enchantType')==2: continue
        c.setdefault(x['effectId'],x)
    none=bonus(g,'hit_rating=20',it=15000,enc={k:v for k,v in ENC.items() if k!=s})
    L=list(c); r=par(run,[(s,e) for e in L]); rows=[]
    for e,v in zip(L,r):
        x=c[e]
        rows.append(dict(effect=e,dps=None if v is None else round(v-none,2),hit=(x.get('stats') or [0]*18)[17] if len(x.get('stats') or [])>17 else 0,name=x['name'],spell=x.get('spellId'),item=x.get('itemId'),lvl=x.get('lvl'),src=x.get('sources'),etype=x.get('enchantType'),q=x.get('quality'),cls=x.get('classAllowlist')))
    rows.sort(key=lambda z:-(z['dps'] if z['dps'] is not None else -99)); out[s]=rows
    json.dump(out,open('ench.json' if MODE=='raid' else f'ench_{MODE}.json','w'))
    print('##',s); [print('  ',z['dps'],z['effect'],z['name'],z['spell'],z['item'],'hit' if z['hit'] else '',z['cls'] or '',json.dumps(z['src'])[:150]) for z in rows if z['dps'] is None or z['dps']>.4 or z['hit']]
print([ (k,v) for k,v in ((e,[x['name'] for x in D['enchants'] if x['effectId']==e]) for e in (8487,8490))])
