import os
import sys
# writes StormScore/BisEnchants.lua: per slot the enchants worth their price (best first), from ench.json (ench2.py) and the market prices
import json,re
from prices import P,price
E=json.load(open('ench.json')); ED=json.load(open('ench_dungeon.json')); D=json.load(open('src/db.json'))['enchants']
PT=open('D:/WoW/World of Warcraft/_forever_/Interface/AddOns/ProfessionTooltip/Data/Enchanting.lua',encoding='utf8').read()
REC={int(a):list(map(int,r.split(','))) for a,r in re.findall(r'\[(\d+)\] = \{ \d+, "[^"]+", \{ ([\d, ]+) \}',PT)}
TYPE={'head':1,'back':4,'chest':5,'wrist':6,'hands':7,'legs':9,'feet':10,'main_hand':13}
SLOT=[('head','Kopf',1),('back','Umhang',15),('chest','Brust',5),('wrist','Handgelenke',9),('hands','Hände',10),('legs','Beine',7),('feet','Füße',8),('main_hand','Waffe',16)]
LIB={2543:([18332,1,18335,1,14344,2,12938,2],0,'Arcanum of Rapidity'),2544:([18333,1,18335,1,14344,4,12753,2],0,'Arcanum of Focus'),
 **{e:([11737,1,11754,1,11951,4,11563,4],300000,'Lesser Arcanum of Voracity') for e in(1506,1508,1509,1510)}}
WHAT={8217:'Proc: nächster Zauber kritisch',2543:'+1 % Tempo',931:'+1 % Tempo',34:'+3 % Angriffstempo',1900:'Proc: +100 Stärke',803:'Proc: Feuerschaden'}
ST={0:'Stärke',1:'Beweglichkeit',3:'Intelligenz',5:'Zauberschaden',14:'Angriffskraft'}
FROM={2543:'Quest: Lorekeeper Lydros in Dire Maul',2544:'Quest: Lorekeeper Lydros in Dire Maul',**{e:'Quest „Libram of Voracity“ in den Burning Steppes, 30 Gold' for e in (1506,1508,1509,1510)}}
src=lambda r:'quest' if r['id'] in LIB else 'kit' if r['id']==34 or 'Armor Kit' in r['name'] else 'enchanter'
RAIDONLY={2504,2566}
def rows(s,E=E):
    out=[]
    for z in E[s]:
        e=z['effect']; x=next(v for v in D if v['effectId']==e and (v['type']==TYPE[s] or TYPE[s] in v.get('extraTypes',[])) and v.get('phase',1)==1 and v.get('enchantType')!=2)
        if (z['dps'] or 0)<.4 or e in RAIDONLY or 'Off-Hand' in x['name'] or 'Fiery Blaze' in x['name'] or 'Healing' in x['name']: continue
        gold=0; name=x['name'].split(' - ')[-1]
        if e in LIB: m,gold,name=LIB[e]
        elif e==34 or 'Armor Kit' in name: m=[x['itemId'],1]; name='Iron Counterweight' if e==34 else name
        else:
            m=next((REC[k] for k in x.get('applySpellIds',[])+[x.get('spellId')] if k in REC),None)
            if not m: continue
        m=list(zip(m[::2],m[1::2])); cost=gold+sum(q*(price(i)[0] if price(i) else float('inf')) for i,q in m) # no market price: unknown, so never the cheap pick
        st=x.get('stats') or []; w=WHAT.get(e) or ('+%d alle Werte'%st[0] if len(st)>3 and st[0] and st[3] else next(('+%d %s'%(st[k],n) for k,n in ST.items() if len(st)>k and st[k]),'Proc'))
        out.append(dict(id=e,dps=z['dps'],name=name,what=w,mats=m,gold=gold,cost=cost))
    top=max(r['dps'] for r in out)
    # worth it: nothing cheaper comes within 0.2 DPS
    keep=[r for r in out if r['dps']>=.3*top and not any((o['cost']<r['cost'] or o['cost']==r['cost'] and o['dps']>r['dps']) and o['dps']>=r['dps']-.2 for o in out)]
    keep.sort(key=lambda r:-r['dps']); ch=[r for r in keep[1:] if r['cost']<=30000]
    if ch and keep[0]['cost']>30000: ch[0]['cheap']=True
    return keep
if __name__=='__main__':
    L=['local SS = StormScore','-- Generated (tools/bis/gen_ench.py), do not edit. DPS: WoWSims Forever 1.0.76 in pre-raid gear at 60, against no enchant.',
     '-- enchantsDungeon: the same for a dungeon pull (3 elites of level 60, 45 s).',
     '-- Only enchants worth their price: nothing cheaper was as good (market prices of 16 Dec 2026). cheap: the best one for up to 3 gold.',
     '-- mats: { item, count }. other: DPS of everything else that may be on your gear.']
    for var,EE in (('enchants',E),('enchantsDungeon',ED)):
        L.append(f'SS.BIS.{var} = {{'); print('==',var)
        for s,n,sl in SLOT:
            K=rows(s,EE); L.append(f'\t{{ key = "{s}", name = "{n}", slot = {sl},')
            for r in K:
                L.append(f'\t\t{{ id = {r["id"]}, dps = {r["dps"]:.1f}, name = "{r["name"]}", what = "{r["what"]}", '+('cheap = true, ' if r.get('cheap') else '')+f'source = "{src(r)}", '+(f'from = "{FROM[r["id"]]}", ' if r['id'] in FROM else '')+'mats = { '+', '.join('{ %d, %d }'%m for m in r['mats'])+' } },'); print(s,r['name'],r['what'],r['dps'],'%.1fg'%(r['cost']/1e4),'GÜNSTIG' if r.get('cheap') else '')
            ids={r['id'] for r in K}; L.append('\t\tother = { '+', '.join(f'[{z["effect"]}] = {z["dps"]:.1f}' for z in EE[s] if z['effect'] not in ids and (z['dps'] or 0)>=.05)+' },\n\t},')
        L.append('}')
    open(os.path.expanduser('~/Projects/WoW Addons/StormScore/StormScore/BisEnchants.lua'),'w',encoding='utf8',newline='\n').write('\n'.join(L)+'\n')
    sys.exit()
    top_={s:rows(s)[0]['id'] for s,_,_ in SLOT}; cheap={s:next((r['id'] for r in rows(s) if r.get('cheap')),top_[s]) for s,_,_ in SLOT}
    from final import *
    cur=dict(head=(10187,12723),neck=19159,shoulder=(10228,12723),chest=(10070,12723),waist=16680,legs=18298,feet=10846,wrist=13135,hands=17007,finger1=276734,finger2=11862,trinket1=19120,trinket2=280065,back=274612,main_hand=280056,ranged=263412)
    pre=dict(json.load(open('sets.json'))['quick'],main_hand=13285)
    for n,g,t in(('jetzt',cur,'TF+Reverb'),('60',pre,'Standard')):
        print(n,{k:round(dps(g,t,20000,e),1) for k,e in(('ohne',{'x':0}),('beste',top_),('günstig',cheap))})
