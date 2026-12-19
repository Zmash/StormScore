import os
import json,re,subprocess,os,itertools,threading
from concurrent.futures import ThreadPoolExecutor
D=json.load(open('src/db.json',encoding='utf8')); I={x['id']:x for x in D['items']}; Z={z['id']:z['name'] for z in D['zones']}; N={n['id']:n['name'] for n in D['npcs']}
S=open(os.path.expanduser('~/Projects/WoW Addons/Consumates/companion/ENHANCEMENT.siml'),encoding='utf8').read()
MODE=os.environ.get('MODE','raid')
if MODE=='dungeon': # a 5-man pull: 3 elites of level 60, 45 s, only party buffs and own totems, buff food only
    i,j=S.index('party_buffs:'),S.index('encounter:'); k=S.index('  area_types')
    S=S[:i]+"party_buffs:\n\nraid_buffs:\n  arcane_intellect, mark_of_the_wild, power_word_fortitude\n  battle_shout 1\n\ndebuffs:\n  sunder_armor, faerie_fire\n\n"+"""encounter:
  duration 45
  duration_variation 5
  execute_proportion_20 0.2
  execute_proportion_35 0.35
"""+''.join(f"""  targets(id=1000{n}, name="Elite {n}", level=60, mob_type=humanoid, stats(attack_power=300, armor=3400, health=40000), min_base_damage=800, damage_spread=0.5, swing_speed=2, parry_haste)
""" for n in range(3))+S[k:]
CON="""  conjured dark_rune
  conjured_items dark_rune
  elixir elixir_of_the_mongoose, elixir_of_greater_strength, greater_arcane_elixir, greater_mageblood_elixir
  extra dragonbreath_chili
  flask flask_of_supreme_power
  food bat_hachee
  mh_imbue shadow_oil
  potions major_mana_potion
  resource_pot major_mana_potion"""
if MODE=='dungeon': CON='  food bat_hachee' # nobody uses flasks, elixirs or potions in a dungeon
O='053030310051212251'
TAL={'Standard':'053303102-'+O,'Tidal Focus':f'0530031-{O}-05','TF+Reverb':'0533031-053030310051002251-05'}
for k,v in list(TAL.items()): assert sum(map(int,v.replace('-','')))==51,(k,v)
ENC={'head':2543,'neck':856,'back':7667,'chest':1891,'wrist':1885,'hands':931,'legs':2543,'feet':1887,'main_hand':1900}
CUR=dict(back=274612,chest=(10070,12723),feet=10846,finger1=276734,finger2=11862,hands=17007,head=(10187,12723),legs=18298,main_hand=13003,neck=19159,ranged=263412,shoulder=(10228,12723),trinket1=20503,trinket2=19120,waist=16680,wrist=13135)
cache={};lock=threading.Lock();cnt=itertools.count()
try: cache=json.load(open('cache.json'))
except Exception: pass
def txt(g,tal,it,enc,dur):
    L=[]
    for s in sorted(g):
        i=g[s]; suf=0
        if isinstance(i,(tuple,list)): i,suf=i
        o={'id':i}
        if enc.get(s): o['enchant']=enc[s]
        if suf: o['randomSuffix']=suf
        L.append(f'  {s} `{json.dumps(o,separators=(",",":"))}`')
    t=S.replace('{{talents}}',tal).replace('{{race}}','orc').replace('{{gear}}','\n'.join(L)).replace('{{consumables}}',CON)
    return t.replace('iterations 20000',f'iterations {it}').replace('duration 180',f'duration {dur}')
def raw(t):
    f=f'runs/b{next(cnt)}_{os.getpid()}.siml'; open(f,'w',encoding='utf8',newline='\n').write(t)
    o=subprocess.run(['./wowsimcli-1.0.76.exe','sim','--infile',f],capture_output=True,text=True,encoding='utf8'); os.remove(f)
    d=json.loads(o.stdout) if o.stdout.startswith('{') else {}
    if 'raidMetrics' not in d: raise Exception((o.stdout+o.stderr)[:400])
    return d['raidMetrics']['parties'][0]['players'][0]
def dps(g,tal='Standard',it=6000,enc=ENC,dur=180):
    t=txt(g,TAL[tal],it,enc,dur); import hashlib; k=hashlib.md5(t.encode()).hexdigest()
    if k in cache: return cache[k]
    v=raw(t)['dps']['avg']
    with lock: cache[k]=v
    return v
def many(jobs):
    def f(j):
        try: return dps(*j[0],**j[1])
        except Exception as e: return str(e)
    with ThreadPoolExecutor(6) as ex: r=list(ex.map(f,jobs))
    json.dump(cache,open('cache.json','w')); return r
