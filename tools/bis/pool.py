from bis import *
import cand
from collections import Counter
EB='D:/WoW/World of Warcraft/_forever_/Interface/AddOns/EasyBIS/Data/'
def src():
    R={}
    for l in open(EB+'Items.lua',encoding='utf8'):
        p=l.rstrip('\n').split('|')
        if len(p)>=5 and p[0].isdigit(): R[int(p[0])]=dict(g=p[2],f=p[3],s=[x.split('^') for x in p[4].split('~')])
    return R
SRC=src()
SLOT={1:'head',2:'neck',3:'shoulder',4:'back',5:'chest',6:'wrist',7:'hands',8:'waist',9:'legs',10:'feet',11:'finger',12:'trinket',13:'main_hand',14:'ranged'}
def st(i): return I[i]['scalingOptions'].get('0',{}).get('stats',{})
def usable(x):
    if x.get('phase',1)>1 or x.get('reqLvl',0)>60 or x.get('quality',0)<2: return False
    if x.get('classAllowlist') and 7 not in x['classAllowlist']: return False
    if x.get('armorType',0)>3: return False
    if x['type'] not in SLOT: return False
    if x['type']==13 and (x.get('handType')!=4 or x.get('weaponType') not in (1,4,8)): return False
    if x['type']==14 and x.get('rangedWeaponType')!=8: return False
    if x.get('factionRestriction')==1: return False
    return True
if __name__=='__main__':
    print(len(SRC)); 
    for n in (227019,272437,19044,20134,272432,23199,263412): print(n,I[n]['name'],st(n),I[n].get('factionRestriction'))
    print(Counter((x.get('weaponType'),x.get('handType')) for x in D['items'] if x['type']==13).most_common(20))
    for n in ('Seeping Willow','Stormcarver','Lord Alexander\'s Battle Axe','Darkmoon Card: Maelstrom','Staff of Hale Magefire'):
        for x in D['items']:
            if x['name']==n: print(n,x['id'],x.get('weaponType'),x.get('handType'),SRC.get(x['id']))
    print(Counter(k for x in D['items'] for k in x if 'action' in k.lower()))
    u=[x for x in D['items'] if usable(x)]; print('usable',len(u),'mit EB-Quelle',sum(x['id'] in SRC for x in u)); print(Counter(SLOT[x['type']] for x in u))
