-----------------------------------
-- Defense of armor in roguelite runs
-- A set is best within its own levels. Its defense grows there, and very little after that.
-- Armor that isn't here keeps the defense it has. The launcher writes these numbers into the item descriptions of
-- the game, from launcher/item_text.txt. A test rewrites that file when they change. See docs/roguelite_runs.md
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

---@enum xi.roguelite.archetype
xi.roguelite.archetype =
{
    HEAVY   = 1,
    MARTIAL = 2,
    SCOUT   = 3,
    HEALER  = 4,
    CASTER  = 5,
}

local archetype = xi.roguelite.archetype

xi.roguelite.archetypeOfJob =
{
    [xi.job.WAR] = archetype.HEAVY,
    [xi.job.PLD] = archetype.HEAVY,
    [xi.job.DRK] = archetype.HEAVY,
    [xi.job.DRG] = archetype.HEAVY,
    [xi.job.MNK] = archetype.MARTIAL,
    [xi.job.SAM] = archetype.MARTIAL,
    [xi.job.NIN] = archetype.MARTIAL,
    [xi.job.PUP] = archetype.MARTIAL,
    [xi.job.THF] = archetype.SCOUT,
    [xi.job.RNG] = archetype.SCOUT,
    [xi.job.BST] = archetype.SCOUT,
    [xi.job.COR] = archetype.SCOUT,
    [xi.job.DNC] = archetype.SCOUT,
    [xi.job.WHM] = archetype.HEALER,
    [xi.job.BRD] = archetype.HEALER,
    [xi.job.SMN] = archetype.HEALER,
    [xi.job.SCH] = archetype.HEALER,
    [xi.job.BLM] = archetype.CASTER,
    [xi.job.RDM] = archetype.CASTER,
    [xi.job.BLU] = archetype.CASTER,
    [xi.job.GEO] = archetype.CASTER,
}

xi.roguelite.levelsPerLateDefense = 5 -- After its best levels, a full set gains 1 defense for each of these

-- levels are the best ones of a set. defense is that of the full set at the first and at the last of them.
-- Where several archetypes share a set, the job of the wearer decides which numbers count.
-- wearers are those who find it in a run. Others may still be able to wear it. items are head, body, hands, legs and feet.
xi.roguelite.armorSets =
{
    -- From level 7, 8 or 10
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.FACEGUARD, xi.item.SCALE_MAIL, xi.item.SCALE_FINGER_GAUNTLETS, xi.item.SCALE_CUISSES, xi.item.SCALE_GREAVES },
        levels  = { 10, 14 },
        defense = { 30, 37 },
    },
    {
        wearers = { archetype.MARTIAL },
        items   = { xi.item.HACHIMAKI, xi.item.KENPOGI, xi.item.TEKKO, xi.item.SITABAKI, xi.item.KYAHAN },
        levels  = { 8, 14 },
        defense = { 21, 32 },
    },
    {
        wearers = { archetype.SCOUT, archetype.HEAVY },
        items   = { xi.item.LEATHER_BANDANA, xi.item.LEATHER_VEST, xi.item.LEATHER_GLOVES, xi.item.LEATHER_TROUSERS, xi.item.LEATHER_HIGHBOOTS },
        levels  = { 7, 14 },
        defense = { 19, 30 },
    },
    {
        wearers = { archetype.HEALER, archetype.CASTER },
        items   = { xi.item.CIRCLET, xi.item.ROBE, xi.item.CUFFS, xi.item.SLOPS, xi.item.ASH_CLOGS },
        levels  = { 7, 14 },
        defense = { 17, 24 },
    },

    -- Level 15
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.ENYOS_MASK, xi.item.ENYOS_BREASTPLATE, xi.item.ENYOS_GAUNTLETS, xi.item.ENYOS_CUISSES, xi.item.ENYOS_LEGGINGS },
        levels  = { 15, 24 },
        defense = { 39, 64 },
    },
    {
        wearers = { archetype.MARTIAL },
        items   = { xi.item.HOSHIKAZU_HACHIMAKI, xi.item.HOSHIKAZU_GI, xi.item.HOSHIKAZU_TEKKO, xi.item.HOSHIKAZU_HAKAMA, xi.item.HOSHIKAZU_KYAHAN },
        levels  = { 15, 24 },
        defense = { 33, 54 },
    },
    {
        wearers = { archetype.SCOUT },
        items   = { xi.item.NJORDS_MASK, xi.item.NJORDS_JERKIN, xi.item.NJORDS_GLOVES, xi.item.NJORDS_TROUSERS, xi.item.NJORDS_LEDELSENS },
        levels  = { 15, 24 },
        defense = { 31, 51 },
    },
    {
        wearers = { archetype.HEALER },
        items   = { xi.item.ANUS_TIARA, xi.item.ANUS_DOUBLET, xi.item.ANUS_GAGES, xi.item.ANUS_BRAIS, xi.item.ANUS_GAITERS },
        levels  = { 15, 24 },
        defense = { 26, 45 },
    },
    {
        wearers = { archetype.CASTER },
        items   = { xi.item.NEMAINS_CROWN, xi.item.NEMAINS_ROBE, xi.item.NEMAINS_CUFFS, xi.item.NEMAINS_SLOPS, xi.item.NEMAINS_SABOTS },
        levels  = { 15, 24 },
        defense = { 25, 42 },
    },

    -- Level 25
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.PHOBOSS_MASK, xi.item.PHOBOSS_CUIRASS, xi.item.PHOBOSS_GAUNTLETS, xi.item.PHOBOSS_CUISSES, xi.item.PHOBOSS_SABATONS },
        levels  = { 25, 34 },
        defense = { 66, 78 },
    },
    {
        wearers = { archetype.MARTIAL },
        items   = { xi.item.TSUKIKAZU_JINPACHI, xi.item.TSUKIKAZU_TOGI, xi.item.TSUKIKAZU_GOTE, xi.item.TSUKIKAZU_HAIDATE, xi.item.TSUKIKAZU_SUNE_ATE },
        levels  = { 25, 34 },
        defense = { 56, 67 },
    },
    {
        wearers = { archetype.SCOUT },
        items   = { xi.item.FREYRS_MASK, xi.item.FREYRS_JERKIN, xi.item.FREYRS_GLOVES, xi.item.FREYRS_TROUSERS, xi.item.FREYRS_LEDELSENS },
        levels  = { 25, 34 },
        defense = { 53, 62 },
    },
    {
        wearers = { archetype.HEALER },
        items   = { xi.item.EAS_TIARA, xi.item.EAS_DOUBLET, xi.item.EAS_DASTANAS, xi.item.EAS_BRAIS, xi.item.EAS_CRACKOWS },
        levels  = { 25, 34 },
        defense = { 47, 56 },
    },
    {
        wearers = { archetype.CASTER },
        items   = { xi.item.BODBS_CROWN, xi.item.BODBS_ROBE, xi.item.BODBS_CUFFS, xi.item.BODBS_SLOPS, xi.item.BODBS_PIGACHES },
        levels  = { 25, 34 },
        defense = { 44, 53 },
    },

    -- Level 35
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.DEIMOSS_MASK, xi.item.DEIMOSS_CUIRASS, xi.item.DEIMOSS_GAUNTLETS, xi.item.DEIMOSS_CUISSES, xi.item.DEIMOSS_LEGGINGS },
        levels  = { 35, 44 },
        defense = { 80, 110 },
    },
    {
        wearers = { archetype.MARTIAL },
        items   = { xi.item.HIKAZU_KABUTO, xi.item.HIKAZU_HARA_ATE, xi.item.HIKAZU_GOTE, xi.item.HIKAZU_HAKAMA, xi.item.HIKAZU_SUNE_ATE },
        levels  = { 35, 44 },
        defense = { 68, 95 },
    },
    {
        wearers = { archetype.SCOUT },
        items   = { xi.item.FREYAS_MASK, xi.item.FREYAS_JERKIN, xi.item.FREYAS_GLOVES, xi.item.FREYAS_TROUSERS, xi.item.FREYAS_LEDELSENS },
        levels  = { 35, 44 },
        defense = { 64, 88 },
    },
    {
        wearers = { archetype.HEALER },
        items   = { xi.item.ENLILS_TIARA, xi.item.ENLILS_GAMBISON, xi.item.ENLILS_KOLLUKS, xi.item.ENLILS_BRAYETTES, xi.item.ENLILS_CRACKOWS },
        levels  = { 35, 44 },
        defense = { 58, 84 },
    },
    {
        wearers = { archetype.CASTER },
        items   = { xi.item.MACHAS_CROWN, xi.item.MACHAS_COAT, xi.item.MACHAS_CUFFS, xi.item.MACHAS_SLOPS, xi.item.MACHAS_PIGACHES },
        levels  = { 35, 44 },
        defense = { 55, 84 },
    },

    -- Level 45
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.ATES_MASK, xi.item.ATES_CUIRASS, xi.item.ATES_GAUNTLETS, xi.item.ATES_FLANCHARD, xi.item.ATES_SOLLERETS },
        levels  = { 45, 54 },
        defense = { 114, 116 },
    },
    {
        wearers = { archetype.MARTIAL },
        items   = { xi.item.GENTA_KABUTO, xi.item.GENTA_HARA_ATE, xi.item.GENTA_GOTE, xi.item.GENTA_NO_HAKAMA, xi.item.GENTA_SUNE_ATE },
        levels  = { 45, 54 },
        defense = { 97, 102 },
    },
    {
        wearers = { archetype.SCOUT },
        items   = { xi.item.IDIS_MASK, xi.item.IDIS_JERKIN, xi.item.IDIS_GLOVES, xi.item.IDIS_TROUSERS, xi.item.IDIS_LEDELSENS },
        levels  = { 45, 54 },
        defense = { 91, 92 },
    },
    {
        wearers = { archetype.HEALER },
        items   = { xi.item.NAMRUS_TIARA, xi.item.NAMRUS_JUBBAH, xi.item.NAMRUS_DASTANAS, xi.item.NAMRUS_SHALWAR, xi.item.NAMRUS_CRACKOWS },
        levels  = { 45, 54 },
        defense = { 86, 91 },
    },
    {
        wearers = { archetype.CASTER },
        items   = { xi.item.NEITS_CROWN, xi.item.NEITS_COAT, xi.item.NEITS_CUFFS, xi.item.NEITS_SLOPS, xi.item.NEITS_PIGACHES },
        levels  = { 45, 54 },
        defense = { 86, 91 },
    },

    -- Level 55
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.FOURTH_DIVISION_ARMET, xi.item.FOURTH_DIVISION_CUIRASS, xi.item.FOURTH_DIVISION_GAUNTLETS, xi.item.FOURTH_DIVISION_CUISSES, xi.item.FOURTH_DIVISION_SABATONS },
        levels  = { 55, 67 },
        defense = { 117, 131 },
    },
    {
        wearers = { archetype.MARTIAL, archetype.SCOUT, archetype.HEALER, archetype.CASTER },
        items   = { xi.item.COBRA_UNIT_HAT, xi.item.COBRA_UNIT_COAT, xi.item.COBRA_UNIT_CUFFS, xi.item.COBRA_UNIT_SLOPS, xi.item.COBRA_UNIT_PIGACHES },
        levels  = { 55, 67 },

        defenseOf =
        {
            [archetype.MARTIAL] = { 104, 112 },
            [archetype.SCOUT  ] = { 93, 111 },
            [archetype.HEALER ] = { 93, 96 },
            [archetype.CASTER ] = { 93, 96 },
        },
    },

    -- Level 68
    {
        wearers = { archetype.HEAVY },
        items   = { xi.item.FOURTH_DIVISION_HAUBE, xi.item.FOURTH_DIVISION_BRUNNE, xi.item.FOURTH_DIVISION_HENTZES, xi.item.FOURTH_DIVISION_SCHOSS, xi.item.FOURTH_DIVISION_SCHUHS },
        levels  = { 68, 71 },
        defense = { 132, 140 },
    },
    {
        wearers = { archetype.MARTIAL, archetype.SCOUT },
        items   = { xi.item.COBRA_UNIT_CAP, xi.item.COBRA_UNIT_HARNESS, xi.item.COBRA_UNIT_MITTENS, xi.item.COBRA_UNIT_SUBLIGAR, xi.item.COBRA_UNIT_LEGGINGS },
        levels  = { 68, 71 },

        defenseOf =
        {
            [archetype.MARTIAL] = { 113, 122 },
            [archetype.SCOUT  ] = { 113, 115 },
        },
    },
    {
        wearers = { archetype.HEALER, archetype.CASTER },
        items   = { xi.item.COBRA_UNIT_CLOCHE, xi.item.COBRA_UNIT_ROBE, xi.item.COBRA_UNIT_GLOVES, xi.item.COBRA_UNIT_TREWS, xi.item.COBRA_UNIT_CRACKOWS },
        levels  = { 68, 71 },
        defense = { 97, 108 },
    },
}

-- The starting clothes of each race are a set too
local clothesLevels  = { 1, 6 }
local clothesDefense = { 6, 15 }

local armorVar    = 'RogueliteArmor'
local armorOffset = 1000 -- Local variables can't be negative
local armorSlots  = { xi.slot.HEAD, xi.slot.BODY, xi.slot.HANDS, xi.slot.LEGS, xi.slot.FEET }

local setOfItem

-- The set of each item, with the defense that the full set has by itself
---@return table<integer, { set: table, own: integer }>
xi.roguelite.getSetOfItem = function()
    if setOfItem then
        return setOfItem
    end

    setOfItem = {}

    local sets = { unpack(xi.roguelite.armorSets) }
    for _, info in pairs(xi.player.startingRaceInfo) do
        local gear = info.gear
        table.insert(sets, { items = { gear.body, gear.hand, gear.leg, gear.feet }, levels = clothesLevels, defense = clothesDefense })
    end

    for _, set in ipairs(sets) do
        local own = 0
        for _, itemId in ipairs(set.items) do
            own = own + GetReadOnlyItem(itemId):getMod(xi.mod.DEF)
        end

        for _, itemId in ipairs(set.items) do
            setOfItem[itemId] = { set = set, own = own }
        end
    end

    return setOfItem
end

-- Of the full set, not rounded
---@param set table
---@param job xi.job
---@param level integer
---@return number?
xi.roguelite.getSetDefense = function(set, job, level)
    local defense = set.defense or set.defenseOf[xi.roguelite.archetypeOfJob[job]]
    if not defense then
        return nil
    end

    local first, last = unpack(set.levels)
    if level > last then
        return defense[2] + math.floor((level - last) / xi.roguelite.levelsPerLateDefense)
    end

    return defense[1] + (defense[2] - defense[1]) * math.max(0, level - first) / (last - first)
end

-- Makes up for the difference to the defense that the worn armor has by itself. Counts again after a change of
-- gear or level, so it can be called at any time.
---@param member CBaseEntity
xi.roguelite.updateArmor = function(member)
    local bonus = 0

    -- Each piece has its own share of the full set
    for _, slot in ipairs(armorSlots) do
        local entry = xi.roguelite.getSetOfItem()[member:getEquipID(slot)]
        local full  = entry and xi.roguelite.getSetDefense(entry.set, member:getMainJob(), member:getMainLvl())
        if full then
            local own = GetReadOnlyItem(member:getEquipID(slot)):getMod(xi.mod.DEF)
            bonus     = bonus + own * full / entry.own - own
        end
    end

    bonus = math.floor(bonus + 0.5)

    local stored = member:getLocalVar(armorVar)
    local before = stored > 0 and stored - armorOffset or 0
    if bonus ~= before then
        member:addMod(xi.mod.DEF, bonus - before)
        member:setLocalVar(armorVar, bonus + armorOffset)
    end
end
