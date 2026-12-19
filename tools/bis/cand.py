import re,glob,json,sys
A='D:/WoW/World of Warcraft/_forever_/Interface/AddOns/'
C={
'head':"Face of The Five Thunders|Coif of The Five Thunders|Black Dragonscale Helm|Skyfury Helm|Soothsayer's Headdress|Scarlet Executioner's Guise",
'neck':"Nacreous Shell Necklace|Mark of Fordring|Beads of Ogre Might|Amulet of the Darkmoon|Star of Mystaria|Tempest Talisman",
'shoulder':"Pauldrons of The Five Thunders|Spaulders of The Five Thunders|Savage Gladiator Shoulders|Death's Clutch|Mantle of the Timbermaw|Soulstealer Mantle|Truestrike Shoulders|Shroud of the Nathrezim",
'back':"Arcanoweave Cloak|Howler's Furs|Cape of the Black Baron|Heliotrope Cloak|Sergeant Major's Cape|Shroud of Domination|Royal Tribunal Cloak|Regal Direhorn Drape",
'chest':"Chain of The Five Thunders|Timbermaw Tunic|Savage Gladiator Chain|Tombstone Breastplate|Ogre Forged Hauberk|Bonebrace Hauberk",
'wrist':"Bands of The Five Thunders|Blackmist Armguards|Wildheart Bracers|Tranquil Wristguards|Slashclaw Bracers|Spitfire Bracers",
'hands':"Gauntlets of The Five Thunders|Fists of The Five Thunders|Bloodmail Gauntlets|Skyfury Gauntlets|Devilsaur Gauntlets|Storm Gauntlets|Gordok's Gloves|Voone's Vice Grips",
'waist':"Girdle of The Five Thunders|Belt of the Archmage|Windseeker's Belt|Clutch of Andros|Ban'thok Sash|Stormseeker's Girdle|Might of the Timbermaw|Cord of Elements",
'legs':"Ironfeather Leggings|Pristine Scorpid Leggings|Bloodmail Legguards|Devilsaur Leggings|Sentinel's Lizardhide Pants|Legplates of The Five Thunders|Leggings of Destruction|Warbear Woolies",
'feet':"Bloodmail Boots|Treads of The Five Thunders|Greaves of Withering Despair|Kayser's Boots of Precision|Windreaver Greaves|Premier Knight-Champion's Scalemail Boots",
'finger':"Don Julio's Band|Channeler's Ring|Blackstone Ring|Ring of Demonic Guile|Seal of Rivendare|Songstone of Ironforge|Eye of Orgrimmar|Cutthroat's Signet",
'trinket':"Blackhand's Breadth|Heart of Wyrmthalak|Hand of Justice|Adaptive Combat Assistant|Darkmoon Card: Maelstrom|Highborne Research Tablet|Behemoth Bones",
'main_hand':"The Unstoppable Force|Brain Hacker|Flameslash Crescent|Hammer of Thundering Hooves|The Blackrock Slicer|Seeping Willow|Stormcarver",
'ranged':"Totem of the Maelstrom|Totem of the Storm|Totem of Rage"}
src={};aud={};tips={}
for f in glob.glob(A+'GearQuestForever*/**/*.lua',recursive=True):
    if 'Languages' in f: continue
    t=open(f,encoding='utf8',errors='replace').read()
    for m in re.finditer(r'^\s*\[(\d+)\]=(\{.*?name="((?:[^"\\]|\\.)*)".*)$',t,re.M):
        i=int(m[1]);n=m[3].replace('\\"','"').replace("\\'","'")
        if 'Audit' in f: aud[i]=n
        if 'sourceType' in m[2]: src.setdefault(n,{}).setdefault(i,m[2][:700])
    if 'AuditTips' in f:
        for m in re.finditer(r'^\s*\[(\d+)\]="(.*)",?$',t,re.M): tips[int(m[1])]=m[2].replace('\\n',' / ')
names={}
for i,n in aud.items(): names.setdefault(n,[]).append(i)
if __name__=='__main__':
    for s,l in C.items():
        print('#####',s)
        for n in l.split('|'):
            ids=sorted(set(names.get(n,[]))|set(src.get(n,{})))
            print('**',n,ids)
            for i in ids:
                print('   ',i,'SRC',re.sub(r'name="[^"]*",','',src.get(n,{}).get(i,'-'))[:420]); print('       TIP',tips.get(i,'-')[:600])
