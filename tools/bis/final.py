# categories, sources and the best sets from the measured values
from meas import *
import html
M=json.load(open('meas.json')); W={int(k):v for k,v in json.load(open('wh.json')).items()}
BOE={i for i,d in W.items() if 'Binds when equipped' in d['tooltip']}
OUT={16022,18634,18638,18639,12752,19530,260205,274198,16336,16337,16315,275972,15141,20481,252591,252477,249398,228176,249443,22406}
HITV=1.28
def category(i):
    c=CATS.get(i); s=(SRC.get(i) or {}).get('s',[])
    if i in OUT or c=='raid' and i not in BOE: return None
    if i in (22327,22334,22337,22339,22333,22345,22394): return 't05' # bosses summoned with the T0.5 brazier
    if c=='t05': return 't05'
    if i in BOE: return 'buy'
    if i in (18530,18537,18538): return 'dungeon'
    if re.search(r'- (Exalted|Revered|Honored|Friendly)',W[i]['tooltip']): return 'rep'
    return {'vendor':'vendor','craft':'craft','world':'world'}.get(c,c)
V={}
for s,d in M.items():
    e=d['empty'] if d['empty'] else d['items']['13003']
    V[s]={int(i):round(v-e,1) for i,v in d['items'].items()}
if __name__=='__main__':
    from collections import Counter
    print(Counter(category(i) for s in V for i in V[s]))
    for s in V:
        for i in V[s]:
            if category(i) in ('vendor','craft','world','unknown',None,'pvp') and V[s][i]>5: print(s,i,NAME.get(i),category(i),CATS.get(i),V[s][i])
    def best(cats,top=1):
        # per slot choose one item, total hit counts up to 80
        slots=[s for s in V if s not in('finger','trinket')]+['finger','finger','trinket','trinket']
        st0={0:(0,[])}
        for n,s in enumerate(slots):
            ch=[i for i in V[s] if category(i) in cats]; new={}
            if s=='trinket': ch=[i for i in ch if i!=272438]
            for h,(v,g) in st0.items():
                for i in ch:
                    if i in g: continue
                    if n and slots[n-1]==s and i<g[-1]: continue
                    k=min(80,h+st(i).get('17',0)); w=v+V[s][i]
                    if k not in new or new[k][0]<w: new[k]=(w,g+[i])
            st0=new
        h,(v,g)=max(st0.items(),key=lambda x:x[1][0]+HITV*x[0]); out={}
        for s,i in zip(slots,g):
            if s in('finger','trinket'): s+= '2' if s+'1' in out else '1'
            out[s]=i
        return out
    R={}
    for n,c in {'dungeon+quest':{'dungeon','quest','world'},'quick':{'dungeon','quest','world','reals'},'quick+buy':{'dungeon','quest','world','reals','buy'},'full':{'dungeon','quest','world','reals','buy','t05','rep','vendor'},'full-t05':{'dungeon','quest','world','reals','buy','rep','vendor'},'full-rep':{'dungeon','quest','world','reals','buy','t05'}}.items():
        g=best(c); R[n]=g; print('\n==',n,{t:round(dps(g,t,10000),1) for t in TAL},'hit',sum(st(i).get('17',0) for i in g.values()))
        for s,i in g.items(): print('  ',s,i,I[i]['name'],category(i),V[re.sub('[12]$','',s)][i],st(i).get('17',''))
    json.dump(R,open('sets.json','w'))
