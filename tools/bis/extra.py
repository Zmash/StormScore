import os
# writes StormScore/BisExtra.lua: the player's own worn items and a few items missing from BisData.lua, on the same DPS scale.
# Each slot's scale is fixed by its listed items: simmed here in the worn gear (WoWSims 1.0.92), against their value on the list.
# Run from the sim scratch folder in both modes: MODE=raid python extra.py; MODE=dungeon python extra.py; python extra.py write
from own import *
import statistics
P=os.path.expanduser('~/Projects/WoW Addons/StormScore/StormScore/')
ITEMS={ # id -> slot, fields
 12929:('neck','cat = "dungeon", from = "Pyroguard Emberseer", dungeon = "ubrs", chance = 19.37, name = "Emberfury Talisman"'),
 22409:('chest','cat = "dungeon", from = "Baron Rivendare", dungeon = "stratu", chance = 17.11, name = "Tunic of the Crescent Moon"'),
 227004:('chest','cat = "t05", from = "%T05%", name = "Vest of The Five Thunders"'),
 18102:('feet','cat = "dungeon", from = "Warchief Rend Blackhand", dungeon = "ubrs", chance = 18.05, name = "Dragonrider Boots"'),
 13961:('shoulder','cat = "quest", from = "Warlord\'s Command", name = "Halycon\'s Muzzle"'),
 279260:('main_hand','cat = "buy", from = "Herstellbar: Schmiedekunst", name = "Forest Defender\'s Axe"'),
}
src=open(P+'BisData.lua',encoding='utf8').read()
ITEMS[227004]=(ITEMS[227004][0],ITEMS[227004][1].replace('%T05%',re.search(r'id = 227016,.*?from = "([^"]*)"',src)[1]))
# raid drops of phase 1 (raidpool.py + keep.py pick them, raidwh.py fetches the tooltips): best of every slot in either mode
import html
WH=json.load(open('wh.json')); EB={}
for l in open('D:/WoW/World of Warcraft/_forever_/Interface/AddOns/EasyBIS/Data/Items.lua',encoding='utf8'):
    q=l.rstrip('\n').split('|')
    if q[0].isdigit() and len(q)>4: EB[int(q[0])]=q[4]
RZ={'2981':'Hyjal Summit','3052':'The Barrow Deeps','249':"Onyxia's Lair"}
q_=lambda s:'"'+s.replace('"','\\"')+'"'
def hitof(i): return bis.I[i]['scalingOptions']['0'].get('stats',{}).get('17',0)/10
for s,i in json.load(open('raidkeep.json')):
    if re.search(r'id = %d,'%i,src) or i not in EB: continue # already listed, or nobody knows where it comes from
    a=next((x.split('^') for x in EB[i].split('~') if x[:2]=='q^' or x[:2]=='d^' and x.split('^')[1] in RZ),None)
    if not a: print('ohne Quelle',i,EB[i]); continue
    tip=re.sub(r'<[^>]+>','',html.unescape(WH[str(i)]['tooltip']))
    by=re.search(r'Dropped by: ?(.+?)Drop Chance: ?([\d.]+)%',tip)
    if a[0]=='q': f='Raid-Quest: '+a[2]
    else: f=(by[1] if by else 'Trashmobs' if a[2]=='Trash' else a[2])+', '+RZ[a[1]]
    h=hitof(i)
    ITEMS[i]=(s,(f'hit = {h:g}, ' if h else '')+f'cat = "raid", from = {q_(f)}, '+(f'chance = {float(by[2]):g}, ' if by else '')+f'name = {q_(bis.I[i]["name"])}')
OWN={'back':'back','chest':'chest','neck':'neck','finger1':'finger','finger2':'finger'} # worn, not on the list
def listed():
    slot=None
    for l in src.split('\n'):
        m=re.search(r'key = "(\w+)", name = "[^"]+", slots',l); slot=m[1] if m else slot
        m=re.search(r'\{ id = (\d+), dps = ([-\d.]+), aoe = ([-\d.]+),(?: hit = ([\d.]+),)?',l)
        if m and slot: yield slot,int(m[1]),float(m[2]),float(m[3]),float(m[4] or 0)
if 'write' not in sys.argv:
    aoe=bis.MODE=='dungeon'; jobs=[('base',NOW,T,40000)]
    for k,s in [*OWN.items(),*((k,k) for k in ('head','shoulder','wrist','hands','waist','legs','feet','main_hand','ranged')),('trinket2','trinket')]:
        # items without hit only, so that the scale does not depend on the hit cap
        c=sorted([x for x in listed() if x[0]==s and not x[4]],key=lambda x:-x[2])[:12]
        jobs+=[((k,i,a if aoe else r),{**NOW,k:i},T,12000) for _,i,r,a,_h in c]
        jobs+=[((k,i,None),{**NOW,k:i},T,15000) for i,(z,_) in ITEMS.items() if z==k]
    R=par(jobs); b=R[0][1]; out={'own':{},'items':{}}
    W=NOW['main_hand']; hitadj={'main_hand':0}
    # the worn axe has 1.5 % hit: taking it off costs hit too, which the list counts extra
    cap,hd=(5,7.9) if aoe else (8,12.8); hv=lambda h:min(cap,h)*hd
    for k in {j[0][0] for j in jobs[1:]}:
        lost=hv(7)-hv(8.5) if k=='main_hand' else 0
        d=[v0+lost-(v-b) for (kk,i,v0),v,e in R[1:] if kk==k and v0 is not None and v]
        off=statistics.median(d); print(bis.MODE,k,'Wert getragen',round(off,1),'Streuung',round(statistics.pstdev(d),1),len(d))
        out.setdefault('worn',{})[k]=off
        if k in OWN: out['own'][k]=round(off,1)
        for (kk,i,v0),v,e in R[1:]:
            if kk==k and v0 is None: out['items'][i]=round(v-b+off-lost,1)
    print(out['items']); json.dump(out,open(f'extra_{bis.MODE}.json','w'))
else:
    r,d=(json.load(open(f'extra_{m}.json')) for m in ('raid','dungeon'))
    L=['local SS = StormScore','-- Generated (tools/bis/extra.py), do not edit. Worn items and additions to the list, on the scale of BisData.lua.',
       '-- Worn: id -> { DPS, hit in %, DPS in dungeons, random suffix it was simmed with }']
    for k in OWN:
        w=NOW[k]; i,suf=w if isinstance(w,tuple) else (w,None)
        L.append(f'SS.BIS.other[{i}] = {{ {r["own"][k]}, 0, {d["own"][k]}'+(f', {suf}' if suf else '')+f' }} -- {bis.I[i]["name"]}')
    L.append('local add = {')
    for i,(s,f) in ITEMS.items():
        if 'cat = "raid"' in f and max(r['items'][str(i)]-r['worn'][s],d['items'][str(i)]-d['worn'][s])<-5: continue # no use for anyone with this gear
        k=s.rstrip("2"); L.append(f'\t{{ "{k}", {{ id = {i}, dps = {r["items"][str(i)]}, aoe = {d["items"][str(i)]}, {f} }} }},')
    L+=['}','for _, a in ipairs(add) do','\tfor _, slot in ipairs(SS.BIS.slots) do if slot.key == a[1] then slot[#slot + 1] = a[2] end end','end']
    # on-use effects (onuse.py): the dungeon sim fires them every pull, but they are on cooldown for most. shortcut: a pull every 75 s; measure it from logs if it matters
    import onuse
    fix=[(i,round(aoe-v*(1-min(1,75/onuse.cd(i))),1)) for sl,i,_,aoe in onuse.U for v in [json.load(open('onuse_dungeon.json'))[str(i)]] if v>2]
    L+=['-- on-use effects count in dungeons only as often as they are ready (a pull every 75 s)','local ready = { '+', '.join(f'[{i}] = {v}' for i,v in fix)+' }',
        'for _, slot in ipairs(SS.BIS.slots) do','\tfor _, item in ipairs(slot) do item.aoe = ready[item.id] or item.aoe end','end']
    open(P+'BisExtra.lua','w',encoding='utf8',newline='\n').write('\n'.join(L)+'\n'); print('\n'.join(L))
