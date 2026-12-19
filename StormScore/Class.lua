StormScore = StormScore or {}
local SS = StormScore

-- Everything class-specific lives here, so another class later is one more entry, not a hunt through the code.
local CLASSES = {
	SHAMAN = {
		scales = { ENH = '"Classic":SHAMAN2', RESTO = '"Classic":SHAMAN3', RAID = "RAID" }, -- RAID: see Raid.lua
		specs = { "ENH", "RESTO" }, -- display order: Enhancement always first
		-- corrections on top of Pawn's scale, per spec: added weight per point of a Pawn stat.
		-- Pawn's Classic Enhancement scale weighs Hp5 like Strength (1); Forever items carry big Hp5 values,
		-- so a 29 Hp5 cloth robe beat a 16 Str/16 Int chest. -0.9 brings Hp5 to 0.1, about Stamina's weight.
		statFix = { ENH = { Hp5 = -0.9 } },
		keySpell = { ENH = { "Stormstrike", "SS" }, RESTO = { "Healing Wave", "HW" }, RAID = { "Stormstrike", "SS" } },
		-- DPS per point (hit, crit, haste, expertise: per 1 %), WoWSims Forever 1.0.73 with Zmash's gear of 2026-12-15
		-- and the companion's rotation, which does not run out of mana (else Intellect and Mp5 come out far too high)
		raid = { dps = 608.9, Strength = 0.325, Agility = 0.234, Intellect = 0.352, Spirit = 0.072, Ap = 0.163, SpellDamage = 0.297,
			NatureSpellDamage = 0.150, FireSpellDamage = 0.112, Mp5 = 0.082, HitRating = 9.677, CritRating = 5.961, HasteRating = 3.157,
			ExpertiseRating = 6.680, ArmorPenetration = 0.050, SpellPenetration = 0.521, MeleeDps = 2.223 },
		-- item subclasses this class can wear (classic)
		armor = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [9] = true }, -- misc, cloth, leather, mail, shield, totem
		weapons = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true }, -- axes, maces, staff, fist, dagger
		mailLevel = 40,
		-- damage type and icon per spell, for the report
		spells = {
			["Attack"] = { "physical", "INV_Axe_09" }, ["Stormstrike"] = { "physical", "Ability_Shaman_Stormstrike" },
			["Windfury Weapon"] = { "physical", "Spell_Nature_Cyclone" }, ["Windfury Totem"] = { "physical", "Spell_Nature_Windfury" },
			["Earth Shock"] = { "nature", "Spell_Nature_EarthShock" }, ["Lightning Bolt"] = { "nature", "Spell_Nature_Lightning" },
			["Chain Lightning"] = { "nature", "Spell_Nature_ChainLightning" }, ["Lightning Shield"] = { "nature", "Spell_Nature_LightningShield" },
			["Flame Shock"] = { "fire", "Spell_Fire_FlameShock" }, ["Fire Nova"] = { "fire", "Spell_Fire_SealOfFire" },
			["Magma Totem"] = { "fire", "Spell_Fire_SelfDestruct" }, ["Searing Totem"] = { "fire", "Spell_Fire_SearingTotem" },
			["Flametongue Weapon"] = { "fire", "Spell_Fire_FlameTounge" }, ["Fire Shield"] = { "fire", "Spell_Fire_Immolation" },
			["Frost Shock"] = { "frost", "Spell_Frost_FrostShock" }, ["Frostbrand Weapon"] = { "frost", "Spell_Frost_FrostBrand" },
			["Healing Wave"] = { "heal", "Spell_Nature_MagicImmunity" }, ["Lesser Healing Wave"] = { "heal", "Spell_Nature_HealingWaveLesser" },
			["Chain Heal"] = { "heal", "Spell_Nature_HealingWaveGreater" }, ["Healing Stream Totem"] = { "heal", "INV_Spear_04" },
		},
		defaults = {
			damage = {
				["Attack"] = 0.316, ["Windfury Weapon"] = 0.177, ["Flame Shock"] = 0.166,
				["Stormstrike"] = 0.139, ["Lightning Shield"] = 0.062, ["Earth Shock"] = 0.050,
				["Frost Shock"] = 0.040, ["Windfury Totem"] = 0.038, ["Magma Totem"] = 0.004,
				["Searing Totem"] = 0.003, ["Fire Nova"] = 0.003, ["Lightning Bolt"] = 0.001,
			},
			heal = { ["Healing Wave"] = 0.65, ["Lesser Healing Wave"] = 0.20, ["Chain Heal"] = 0.15 },
		},
	},
}

SS.CLASS_NAME = "SHAMAN" -- the class StormScore scores for (an alt of another class scores for a saved shaman)
SS.CLASS = CLASSES[SS.CLASS_NAME]
SS.SCALES = SS.CLASS.scales
SS.SPECS = SS.CLASS.specs
