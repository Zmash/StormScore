import os
# writes StormScore/BisData.lua from the measured values
from final import *
import sys
DG={'lbrs':('Lower Blackrock Spire',10),'ubrs':('Upper Blackrock Spire',6),'brd':('Blackrock Depths',None),'scholo':('Scholomance',13),
 'stratl':('Stratholme Living',8),'stratu':('Stratholme Undead',7),'dme':('Dire Maul East',5),'dmw':('Dire Maul West',5),'dmn':('Dire Maul North',3),
 'hold':('Blackmaw Hold',7),'terrace':("Shaper's Terrace",10),'drowned':('The Drowned City',None),'st':('Sunken Temple',6),'mara':('Maraudon',None),
 'rfd':('Razorfen Downs',None),'i2994':('Alcaz Prison',None)}
LB={"Shadow Hunter Vosh'gajin",'War Master Voone','Mother Smolderweb','Quartermaster Zigris','Halycon','Gizrul the Slavener','Overlord Wyrmthalak','Spirestone Battle Lord','Spirestone Lord Magus'}
UND={'Baron Rivendare','Magistrate Barthilas','Ramstein the Gorger'}
DME={'Alzzin the Wildshaper','Hydrospawn','Isalien','Lethtendris'}; DMW={'Illyanna Ravenoak',"Immol'thar",'Magister Kalendris','Prince Tortheldrin'}
def wing(z,b):
    if z=='229': return 'lbrs' if b in LB else 'ubrs'
    if z=='329': return 'stratu' if b in UND else 'stratl'
    if z=='429': return 'dme' if b in DME else 'dmw' if b in DMW else 'dmn'
    return {'230':'brd','289':'scholo','2974':'hold','3001':'terrace','2970':'drowned','109':'st','349':'mara','129':'rfd','2994':'i2994'}.get(z)
def whchance(i):
    m=re.search(r'Drop Chance: ?(?:<[^>]+>)*([\d.]+)%',html.unescape(W[i]['tooltip'])); return float(m[1]) if m else None
FIX={18530:('dmn','Tribut-Truhe',None),18537:('dmn','Tribut-Truhe',24.8),18538:('dmn','Tribut-Truhe',1),10846:('st','Avatar of Hakkar',None),13164:('lbrs','Overlord Wyrmthalak',5.8)}
REP={'Warsong':'Warsong Outriders','Frostwolf':'Frostwolf Clan (Alterac)','Defilers':'The Defilers (Arathi)','Darkspear':'Darkspear Raiders','Barkskin':'Barkskin Burrow'}
LV={'Exalted':'ehrfürchtig','Revered':'respektvoll','Honored':'wohlwollend','Friendly':'freundlich'}
PROF={'Leatherworking':'Lederverarbeitung','Tailoring':'Schneiderei','Blacksmithing':'Schmiedekunst','Engineering':'Ingenieurskunst'}
RARE={'Spirestone Battle Lord','Spirestone Lord Magus','Jed Runewatcher'} # Rare Elite on Wowhead
ARENA={'Gorosh the Dervish','Grizzle',"Ok'thor the Breaker"} # Ring of Law: one of six per run
def info(i,c):
    s=(SRC.get(i) or {}).get('s',[]); dr=[q for q in s if q[0]=='d']
    if c=='dungeon':
        if i in FIX: return FIX[i]
        if not dr: return (None,'',None)
        ch=whchance(i) if len(dr)==1 else None
        if ch is None: ch=sum(float(q[3] or 0) for q in dr) or None
        if dr[0][2] in ARENA: return 'brd',dr[0][2]+' (1 von 6 Arena-Bossen)',round(ch/6,1)
        return wing(dr[0][1],dr[0][2]),' / '.join(q[2] for q in dr),ch
    if c=='quest':
        q=next((q[2] for q in s if q[0]=='q'),None) or next(x['quest']['name'] for x in I[i]['sources'] if 'quest' in x); return None,q,None
    if c=='reals': return None,next(re.search(r'226404:(\d+)',f)[1] for q in s for f in q if '226404:' in f)+' Reals bei Pix Xizzix, Booty Bay',None
    if c=='t05': return None,next(q[2] for q in s if q[0]=='q') if any(q[0]=='q' for q in s) else 'Boss, den du mit der T0.5-Räucherpfanne beschwörst',None
    if c=='rep':
        t=re.sub('<[^>]+>','',html.unescape(W[i]['tooltip'])); a=next((v for k,v in REP.items() if k in t),None); l=next(v for k,v in LV.items() if '- '+k in t); return None,f'{a}, {l}',None
    if c=='buy':
        k=next((q for q in s if q[0]=='c'),None)
        if k: return None,'Herstellbar: '+PROF[k[1]]+(' (teures Raid-Material)' if 'Spiritcaller' in NAME[i] else ''),None
        return None,'Weltdrop' if not dr else 'Weltdrop oder '+dr[0][2],None
    if c=='world': return None,{284086:'Rar-Elite: Scarlet Executioner',22403:''}.get(i,'Weltdrop'),None
    if c=='vendor': return None,'Dunkelmond-Jahrmarkt',None
SL=[('head','Kopf',(1,)),('neck','Hals',(2,)),('shoulder','Schultern',(3,)),('back','Umhang',(15,)),('chest','Brust',(5,)),('wrist','Handgelenke',(9,)),('hands','Hände',(10,)),('waist','Taille',(6,)),('legs','Beine',(7,)),('feet','Füße',(8,)),('finger','Ringe',(11,12)),('trinket','Schmuck',(13,14)),('main_hand','Waffe',(16,17)),('ranged','Totem',(18,))]
MD=json.load(open('meas_dungeon.json')); VD={}
for s,d in MD.items():
    e=d['empty'] if d['empty'] else d['items']['13003']
    VD[s]={int(i):round(v-e,1) for i,v in d['items'].items()}
DHIT=0.79 # DPS per hit rating in dungeons, up to 5 %
L=lambda s:'"'+str(s).replace('\\','\\\\').replace('"','\\"')+'"'
used=set(); rows=[]; n=0; other={}
for s,name,sl in SL:
    c=[(V[s][i]+HITV*st(i).get('17',0),i) for i in V[s] if category(i) in('dungeon','quest','reals','buy','t05','rep','world','vendor')]
    c=[(v,i) for v,i in c if (info(i,category(i)) or (0,))[1] and not (category(i)=='dungeon' and not info(i,'dungeon')[0])]
    # the 16 best for raids and the 16 best for dungeons
    keep=[]
    for val,hv in ((V[s],HITV),(VD[s],DHIT)):
        top=sorted(((val[i]+hv*st(i).get('17',0),i) for v,i in c if i in val),reverse=True); n0=0
        for v,i in top:
            if n0<16 and (val[i]>0 or s=='main_hand'):
                n0+=1
                if i not in keep: keep.append(i)
    keep.sort(key=lambda i:-(V[s][i]+HITV*st(i).get('17',0)))
    for i in V[s]:
        if i not in keep: other[i]=(V[s][i],st(i).get('17',0)/10,VD[s].get(i,V[s][i]))
    rows.append(f'\t\t{{ key = {L(s)}, name = {L(name)}, slots = {{ {", ".join(map(str,sl))} }}'+',')
    for i in keep:
        k=category(i); d,t,ch=info(i,k); k='quest' if k in('world','vendor') else k
        if d: used.add(d)
        rows.append(f'\t\t\t{{ id = {i}, dps = {V[s][i]}, aoe = {VD[s][i]}, '+(f'hit = {st(i)["17"]/10:g}, ' if st(i).get('17') else '')+f'cat = {L(k)}, from = {L(t)}, '+(f'dungeon = {L(d)}, ' if d else '')+(f'chance = {ch:g}, ' if ch else '')+('rare = true, ' if t in RARE else '')+f'name = {L(I[i]["name"])} }},'); n+=1
    rows.append('\t\t},')
base='MeleeDps = 48.2, MeleeSpeed = 3.2, Strength = 16, Agility = 17, Stamina = 16'
out=['local SS = StormScore','-- Generated (tools/bis/gen.py), do not edit. DPS: WoWSims Forever 1.0.76, level 60 Enhancement, raid buffs, 3 minutes, one target.',
'-- aoe: the same in a dungeon pull (3 elites of level 60, 45 s, party buffs, own totems); dungeon: hit cap and value there.',
'-- Each item simmed on its own in the same gear, without its hit: 1 % hit is worth hitDps until hitCap, then nothing.',
'-- Sources: WoWSims item data; drop chances: Wowhead Forever, gaps filled from ForeverDB.net; rare: a rare spawn, its chance only counts when it is there; Reals per run: method.gg (16 Dec 2026).',
'SS.BIS = {',f'\thitCap = 8, hitDps = {HITV*10:g}, -- in % hit',"\trespecDps = 2.9, -- per % hit over the cap that lets a hit talent point go elsewhere (simmed 17 Dec: 2 points, +5.7 DPS)",f'\tdungeon = {{ hitCap = 5, hitDps = {DHIT*10:g} }},',f'\tweaponBase = {{ {base} }}, -- weapon DPS are relative to this one (Lord Alexander\'s Battle Axe)','\tdungeons = {']
for k,(nm,re_) in DG.items():
    if k in used: out.append(f'\t\t{k} = {{ name = {L(nm)}'+(f', reals = {re_}' if re_ else '')+' },')
out+=['\t},','\tslots = {']+rows+['\t},','\t-- simmed items that are not on the list, for the gear you wear: id -> { DPS, hit in %, DPS in dungeons }','\tother = {','\t\t'+', '.join(f'[{i}] = {{ {v}, {h:g}, {a} }}' for i,(v,h,a) in sorted(other.items())),'\t},','}']
p=os.path.expanduser('~/Projects/WoW Addons/StormScore/StormScore/BisData.lua')
open(p,'w',encoding='utf8',newline='\n').write('\n'.join(out)+'\n'); print(n,'items',len(used),'dungeons',used)
