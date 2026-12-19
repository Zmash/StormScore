import bis,json,re,sys
from concurrent.futures import ThreadPoolExecutor
src=open('bis.py',encoding='utf8').read()
import subprocess,os
def raw(t):
    f=f'runs/o{next(bis.cnt)}_{os.getpid()}.siml'; open(f,'w',encoding='utf8',newline='\n').write(t)
    o=subprocess.run(['./wowsimcli-1.0.92.exe','sim','--infile',f],capture_output=True,text=True,encoding='utf8'); os.remove(f)
    d=json.loads(o.stdout) if o.stdout.startswith('{') else {}
    if 'raidMetrics' not in d: raise Exception((o.stdout+o.stderr)[:400])
    return d['raidMetrics']['parties'][0]['players'][0]['dps']
bis.raw=lambda t:{'dps':raw(t)}
NOW=dict(back=275668,chest=(10070,12723),feet=10846,finger1=275738,finger2=(11979,12723),hands=17007,head=252605,legs=252486,main_hand=280056,neck=(12035,12723),ranged=263412,shoulder=275737,trinket1=19120,trinket2=280065,waist=16680,wrist=13135)
ENC=dict(back=849,chest=913,feet=8489,hands=931,legs=8489,main_hand=1900,wrist=905)
T='053001-053030310051212251-053'
def d(g,t=T,it=20000,enc=None): return raw(bis.txt({k:v for k,v in g.items() if v},t,it,ENC if enc is None else enc,45 if bis.MODE=='dungeon' else 180))
def hit(g): return sum(bis.I[i[0] if isinstance(i,tuple) else i].get('stats',{}).get('17',0) if isinstance(bis.I[i[0] if isinstance(i,tuple) else i].get('stats',{}),dict) else 0 for i in g.values() if i)
def par(jobs):
    def f(j):
        try: r=d(*j[1:]); return j[0],r['avg'],r.get('stdev',0)
        except Exception as e: return j[0],None,str(e)[:300]
    with ThreadPoolExecutor(5) as ex: return list(ex.map(f,jobs))
