# which is better: hit from items (Standard talents) or 5 % hit from the resto talent and hit-free items?
from final import *
def best(cats,cap):
    slots=[s for s in V if s not in('finger','trinket')]+['finger','finger','trinket','trinket']
    st0={0:(0,[])}
    for n,s in enumerate(slots):
        ch=[i for i in V[s] if category(i) in cats and i!=272438]; new={}
        for h,(v,g) in st0.items():
            for i in ch:
                if i in g or (n and slots[n-1]==s and i<g[-1]): continue
                k=min(cap,h+st(i).get('17',0)); w=v+V[s][i]
                if k not in new or new[k][0]<w: new[k]=(w,g+[i])
        st0=new
    h,(v,g)=max(st0.items(),key=lambda x:x[1][0]+HITV*x[0]); out={}
    for s,i in zip(slots,g):
        if s in('finger','trinket'): s+='2' if s+'1' in out else '1'
        out[s]=i
    return out
SETS={'Dungeon+Quest':{'dungeon','quest','world','reals'},'mit AH':{'dungeon','quest','world','reals','buy'},'alles':{'dungeon','quest','world','reals','buy','t05','rep','vendor'}}
for n,c in SETS.items():
    a,b=best(c,80),best(c,30)
    hit=lambda g:sum(st(i).get('17',0) for i in g.values())/10
    print(n,'| Items mit Treffer:',hit(a),{t:round(dps(a,t,15000),1) for t in TAL},'| Items ohne Zwang:',hit(b),{t:round(dps(b,t,15000),1) for t in TAL},flush=True)
