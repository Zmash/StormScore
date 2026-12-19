from pool import *
import sys
RAIDS=re.compile('Barrow Deeps|Hyjal|Molten Core|Onyxia|Blackwing|Zul.Gurub|Ahn|Naxx|Azuregos|Kazzak|Emeriss|Lethon|Ysondre|Taerar|Lord Kaz')
GQ={i:t for n,d in cand.src.items() for i,t in d.items()}
T05='The Five Thunders'
EBZ={229:'Blackrock Spire',230:'Blackrock Depths',289:'Scholomance',329:'Stratholme',429:'Dire Maul',3001:"Shaper's Terrace",2974:'Blackmaw Hold',349:'Maraudon',109:"Sunken Temple"}
def cat(i):
    x=I[i]; e=SRC.get(i); gq=GQ.get(i,''); g=e['g'] if e else ''
    if x.get('setName')==T05: return 't05'
    if x['name'].startswith(('Premier ','Field Marshal','Grand Marshal','High Warlord','Warlord','General','Knight-','Lieutenant Commander','Champion','Blood Guard','Legionnaire','Sergeant','Stone Guard','First Sergeant','Marshal','Senior')): return 'pvp'
    if RAIDS.search(gq) : return 'raid'
    if not e:
        zs=[Z.get(s['drop'].get('zoneId'),'') for s in x.get('sources',[]) if 'drop' in s]
        if any(RAIDS.search(z) for z in zs): return 'raid'
        if any(zs): return 'dungeon'
        if any('quest' in s for s in x.get('sources',[])): return 'quest'
        if any('crafted' in s for s in x.get('sources',[])): return 'craft'
        return 'unknown'
    k={s[0] for s in e['s']}
    if 'v' in k and any('226404' in ''.join(s) for s in e['s']): return 'reals'
    if 'p' in g: return 'pvp'
    if any(s[0]=='d' and len(s)>4 and s[4]=='1' for s in e['s']) and not any(s[0]=='d' and s[4]=='0' for s in e['s']): return 'raid'
    if 'r' in g and not set(g)&set('dqQcwv'): return 'raid'
    if 'e' in g and 'r' in k: return 'rep'
    if 'd' in k: return 'dungeon'
    if 'q' in k: return 'quest'
    if 'c' in k: return 'craft'
    if 'v' in k: return 'vendor'
    if k&{'w','m','R','x','o'}: return 'world'
    return 'unknown'
U=[x['id'] for x in D['items'] if x.get('type') in SLOT and usable(x) and 'scalingOptions' in x and not (x['type']==13 and x['weaponType']==9)]
NAME={i:I[i]['name'] for i in U}
def ids(n): return [i for i in U if NAME[i]==n]
CATS={i:cat(i) for i in U}
WEB={s:[i for n in l.split('|') for i in ids(n) if i not in (22097,22101,22099)] for s,l in cand.C.items()}
A=dict(head=20134,neck=22403,shoulder=13374,back=272411,chest=18530,wrist=12966,hands=14615,waist=13956,legs=14612,feet=14616,finger1=272406,finger2=17713,trinket1=13965,trinket2=22321,main_hand=13285,ranged=272432)
B=dict(head=227021,neck=22403,shoulder=227003,back=272411,chest=227024,wrist=227017,hands=227006,waist=227018,legs=252486,feet=14616,finger1=19325,finger2=272406,trinket1=13965,trinket2=22321,main_hand=19323,ranged=272432)
def best(g,it=6000,**k): 
    r=many([((g,t),dict(it=it,**k)) for t in TAL]); return max(zip(r,TAL))
def weights(g,t):
    base=dps(g,t,20000)
    # read stat indexes by swapping: use bonus_stats
    names={0:('strength',40),1:('agility',40),3:('intellect',40),4:('spell_damage',40),14:('attack_power',80),17:('hit_rating',20),18:('crit_rating',28),20:('haste_rating',20),21:('expertise_rating',20),31:('mp5',20),13:('spirit',40)}
    out={}
    def one(kv):
        k,(n,a)=kv; x=txt(g,TAL[t],20000,ENC,180).replace('\n\nitem_swap',f'\n  bonus_stats(stats({n}={a}))\n\nitem_swap',1)
        assert 'bonus_stats' in x; return k,(raw(x)['dps']['avg']-base)/a
    with ThreadPoolExecutor(6) as ex: return dict(ex.map(one,names.items()))
