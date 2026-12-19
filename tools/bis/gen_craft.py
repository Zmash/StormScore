import os
# writes StormScore/BisCraft.lua: materials of every craftable item on the BiS list, from ProfessionTooltip's recipe data
import re
ROOT = os.path.expanduser('~/Projects/WoW Addons/StormScore/StormScore/')
PT = 'D:/WoW/World of Warcraft/_forever_/Interface/AddOns/ProfessionTooltip/Data/'
want = {int(i) for i in re.findall(r'id = (\d+), [^\n]*from = "Herstellbar', open(ROOT + 'BisData.lua', encoding='utf8').read() + open(ROOT + 'BisExtra.lua', encoding='utf8').read())}
mats = {}
for prof in ('Leatherworking', 'Tailoring', 'Blacksmithing', 'Engineering', 'Alchemy', 'Enchanting'):
    for m, made in re.findall(r'\{ \d+, "[^"]*", \{ ([\d, ]+) \}, (\d+),', open(PT + prof + '.lua', encoding='utf8').read()):
        made = int(made)
        if made in want and made not in mats:
            n = list(map(int, m.split(',')))
            mats[made] = list(zip(n[::2], n[1::2]))
missing = want - set(mats)
assert len(mats) > 0.8 * len(want), missing
L = ['local SS = StormScore', '-- Generated (tools/bis/gen_craft.py) from ProfessionTooltip, do not edit. Item -> { { material, count } }.', 'SS.BIS.craft = {']
L += [f'\t[{i}] = {{ ' + ', '.join('{ %d, %d }' % x for x in mats[i]) + ' },' for i in sorted(mats)]
L.append('}')
# vendor reagents (Rune Thread, ...) have no AH price: their vendor price, for crafted items and enchants alike
VP = {int(a): int(b) for a, b in re.findall(r'\[(\d+)\] = (\d+),', open(PT + 'VendorPrices.lua', encoding='utf8').read())}
used = {m for v in mats.values() for m, _ in v} | {int(x) for x in re.findall(r'\{ (\d+), \d+ \}', open(ROOT + 'BisEnchants.lua', encoding='utf8').read())}
L += ['-- Vendor prices: ForeverDB.net (https://foreverdb.net), GPL-3.0 7(b) credit.', 'SS.BIS.vendor = { ' + ', '.join(f'[{i}] = {VP[i]}' for i in sorted(used & set(VP))) + ' }']
open(ROOT + 'BisCraft.lua', 'w', encoding='utf8', newline='\n').write('\n'.join(L) + '\n')
print(len(mats), 'of', len(want), 'missing:', sorted(missing))
