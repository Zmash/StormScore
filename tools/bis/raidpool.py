from own import *
ZN={2159:"Onyxia's Lair",16597:'Hyjal Summit',16871:'The Barrow Deeps'}
TYPE={1:'head',2:'neck',3:'shoulder',4:'back',5:'chest',6:'wrist',7:'hands',8:'waist',9:'legs',10:'feet',11:'finger2',12:'trinket2',13:'main_hand',14:'ranged'}
WT={bis.I[i]['weaponType'] for i in (280056,12969,20220)}
P=[]
for x in bis.I.values():
    z=[s['drop'] for s in x.get('sources') or [] if 'drop' in s and s['drop'].get('zoneId') in ZN]
    so=(x.get('scalingOptions') or {}).get('0',{})
    if not z and not (not x.get('sources') and x.get('phase')==1 and so.get('ilvl',0)>=65 and x['quality']>=3): continue
    if x.get('classAllowlist') and 7 not in x['classAllowlist']: continue
    if x.get('armorType',0)>3: continue
    if 'type' not in x or not x.get('scalingOptions'): continue
    if x['type']==13 and not (x.get('handType')==4 and x['weaponType'] in WT): continue
    if x['type']==14 and not x['name'].startswith('Totem'): continue
    if x['type'] in TYPE: P.append((TYPE[x['type']],x['id']))
if __name__=='__main__':
    print(len(P),sum(1 for s,i in P if not bis.I[i].get('sources')))
    R=par([('b',NOW,T,30000)]+[((s,i),{**NOW,s:i},T,4000) for s,i in P]); b=R[0][1]
    json.dump([[s,i,v-b] for (s,i),v,e in R[1:] if v],open(f'raidpool_{bis.MODE}.json','w')); print('Fehler',[(j,e[:80]) for j,v,e in R[1:] if not v][:5])
