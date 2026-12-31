-----------------------------------
-- How companions fight
-- Called by companionutils::Prepare whenever their jobs, levels or weapons change.
-- Spells they can not cast are skipped by the gambit system. Job abilities are only added
-- if their jobs and levels allow them. Pets, rolls, blue magic and arts are in companion_jobs.lua.
-----------------------------------
require('scripts/globals/companion_jobs')
require('scripts/globals/gambits')
require('scripts/globals/trust')
-----------------------------------
xi = xi or {}
xi.companion = xi.companion or {}
xi.companion.tactics = xi.companion.tactics or {}

local function addAbility(member, target, conditions, abilityId, retryDelay)
    if member:knowsAbility(abilityId) then
        member:addGambit(target, conditions, { ai.r.JA, ai.s.SPECIFIC, abilityId }, retryDelay)
    end
end

-- Keeps an ability's own effect up while fighting
local function addStance(member, abilityId, effectId)
    addAbility(member, ai.t.SELF, { ai.c.NOT_STATUS, effectId }, abilityId)
end

local function addSpell(member, target, conditions, selector, spell, retryDelay)
    member:addGambit(target, conditions, { ai.r.MA, selector, spell }, retryDelay)
end

-- Raises come between, once nobody left standing is in danger
local function addCures(member, emergencyPercent, normalPercent)
    addSpell(member, ai.t.PARTY, { ai.c.HPP_LT, emergencyPercent }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.SLEEP_I }, ai.s.SPECIFIC, xi.magic.spell.CURE)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.SLEEP_II }, ai.s.SPECIFIC, xi.magic.spell.CURE)
    addSpell(member, ai.t.PARTY, { ai.c.HPP_LT, 50 }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    addSpell(member, ai.t.PARTY_DEAD, { ai.c.ALWAYS, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.RAISE)
    addSpell(member, ai.t.PARTY, { ai.c.HPP_LT, normalPercent }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
end

local function addNukes(member, delay)
    addSpell(member, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, ai.s.MB_ELEMENT, xi.magic.spellFamily.NONE)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_SC_AVAILABLE, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.NONE, delay)
end

local function canShoot(member)
    local weapon = member:getEquippedItem(xi.slot.RANGED)
    local ammo   = member:getEquippedItem(xi.slot.AMMO)
    if not weapon then
        return ammo ~= nil and ammo:getSkillType() == xi.skill.THROWING
    end

    local skill = weapon:getSkillType()
    if skill == xi.skill.THROWING then
        return true
    end

    return ammo ~= nil and (skill == xi.skill.ARCHERY or skill == xi.skill.MARKSMANSHIP)
end

-- Who the gambits count as the tank of a party
local tankJobs = set{ xi.job.NIN, xi.job.PLD, xi.job.RUN }

local profiles = {}

profiles[xi.job.WAR] = function(member)
    if tankJobs[member:getMainJob()] then
        addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.PROVOKE)
    elseif not xi.companion.tactics.backLineJobs[member:getMainJob()] then
        addAbility(member, ai.t.TARGET, { ai.c.NOT_PT_HAS_TANK, 0 }, xi.jobAbility.PROVOKE)
    end

    addStance(member, xi.jobAbility.BERSERK, xi.effect.BERSERK)
    addStance(member, xi.jobAbility.AGGRESSOR, xi.effect.AGGRESSOR)
    addStance(member, xi.jobAbility.WARCRY, xi.effect.WARCRY)
    addStance(member, xi.jobAbility.RETALIATION, xi.effect.RETALIATION)
    addStance(member, xi.jobAbility.RESTRAINT, xi.effect.RESTRAINT)
    addStance(member, xi.jobAbility.BLOOD_RAGE, xi.effect.BLOOD_RAGE)
    addStance(member, xi.jobAbility.WARRIORS_CHARGE, xi.effect.WARRIORS_CHARGE)
    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.TOMAHAWK }, xi.jobAbility.TOMAHAWK)
end

profiles[xi.job.MNK] = function(member)
    addAbility(member, ai.t.SELF, { ai.c.HPP_LT, 50 }, xi.jobAbility.CHAKRA)
    addStance(member, xi.jobAbility.FOCUS, xi.effect.FOCUS)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.DODGE)
    addStance(member, xi.jobAbility.IMPETUS, xi.effect.IMPETUS)
    addStance(member, xi.jobAbility.MANTRA, xi.effect.MAX_HP_BOOST)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.PERFECT_COUNTER)
end

profiles[xi.job.WHM] = function(member)
    addAbility(member, ai.t.PARTY, { ai.c.HPP_LT, 25 }, xi.jobAbility.DIVINE_SEAL)
    addAbility(member, ai.t.TANK, { ai.c.HPP_LT, 25 }, xi.jobAbility.MARTYR)
    addAbility(member, ai.t.CASTER, { ai.c.MPP_LT, 25 }, xi.jobAbility.DEVOTION)
    addCures(member, 25, 75)

    addStance(member, xi.jobAbility.AFFLATUS_SOLACE, xi.effect.AFFLATUS_SOLACE)

    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.PETRIFICATION }, ai.s.SPECIFIC, xi.magic.spell.STONA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.SILENCE }, ai.s.SPECIFIC, xi.magic.spell.SILENA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.PARALYSIS }, ai.s.SPECIFIC, xi.magic.spell.PARALYNA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.CURSE_I }, ai.s.SPECIFIC, xi.magic.spell.CURSNA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.BLINDNESS }, ai.s.SPECIFIC, xi.magic.spell.BLINDNA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.POISON }, ai.s.SPECIFIC, xi.magic.spell.POISONA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.DISEASE }, ai.s.SPECIFIC, xi.magic.spell.VIRUNA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS_FLAG, xi.effectFlag.ERASABLE }, ai.s.SPECIFIC, xi.magic.spell.ERASE)

    addSpell(member, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.PROTECT }, ai.s.HIGHEST, xi.magic.spellFamily.PROTECTRA)
    addSpell(member, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.SHELL }, ai.s.HIGHEST, xi.magic.spellFamily.SHELLRA)
    addSpell(member, ai.t.MELEE, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)

    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, ai.s.HIGHEST, xi.magic.spellFamily.PARALYZE, 60)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.SLOW, 60)
end

profiles[xi.job.BLM] = function(member)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.MANA_WALL)
    addAbility(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.ENMITY_DOUSE)
    addAbility(member, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, xi.jobAbility.ELEMENTAL_SEAL)
    addAbility(member, ai.t.SELF, { ai.c.MPP_LT, 50 }, xi.jobAbility.MANAWELL)
    addNukes(member, 30)
end

profiles[xi.job.RDM] = function(member)
    addAbility(member, ai.t.SELF, { { ai.c.MPP_LT, 20 }, { ai.c.HPP_GTE, 60 } }, xi.jobAbility.CONVERT)
    addCures(member, 25, 60)

    addStance(member, xi.jobAbility.COMPOSURE, xi.effect.COMPOSURE)
    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, xi.jobAbility.SABOTEUR)

    addSpell(member, ai.t.MASTER, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)
    addSpell(member, ai.t.MELEE, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)
    addSpell(member, ai.t.CASTER, { ai.c.NOT_STATUS, xi.effect.REFRESH }, ai.s.HIGHEST, xi.magic.spellFamily.REFRESH)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.REFRESH }, ai.s.HIGHEST, xi.magic.spellFamily.REFRESH)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PHALANX }, ai.s.HIGHEST, xi.magic.spellFamily.PHALANX)

    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, ai.s.HIGHEST, xi.magic.spellFamily.PARALYZE, 60)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.SLOW, 60)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.DIA }, ai.s.HIGHEST, xi.magic.spellFamily.DIA, 60)
    addSpell(member, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, ai.s.MB_ELEMENT, xi.magic.spellFamily.NONE)
end

profiles[xi.job.THF] = function(member)
    addAbility(member, ai.t.SELF, { ai.c.NOT_HAS_TOP_ENMITY, 0 }, xi.jobAbility.SNEAK_ATTACK)
    addAbility(member, ai.t.SELF, { ai.c.NOT_HAS_TOP_ENMITY, 0 }, xi.jobAbility.TRICK_ATTACK)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.BULLY)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.DESPOIL)
    addStance(member, xi.jobAbility.FEINT, xi.effect.FEINT)
    addStance(member, xi.jobAbility.ASSASSINS_CHARGE, xi.effect.ASSASSINS_CHARGE)
    addStance(member, xi.jobAbility.CONSPIRATOR, xi.effect.CONSPIRATOR)
end

profiles[xi.job.PLD] = function(member)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.SENTINEL)
    addAbility(member, ai.t.SELF, { ai.c.HPP_LT, 50 }, xi.jobAbility.RAMPART)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.PALISADE)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.FEALTY)
    addAbility(member, ai.t.SELF, { { ai.c.MPP_LT, 40 }, { ai.c.TP_GTE, 1000 } }, xi.jobAbility.CHIVALRY)
    addAbility(member, ai.t.TARGET, { ai.c.IS_ECOSYSTEM, xi.ecosystem.UNDEAD }, xi.jobAbility.HOLY_CIRCLE)
    addStance(member, xi.jobAbility.MAJESTY, xi.effect.MAJESTY)

    if member:getShieldSize() > 0 then
        addAbility(member, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, xi.jobAbility.SHIELD_BASH)

        -- Until Flash at level 37 this is what gets the enemy's attention back without a warrior's Provoke
        addAbility(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.NOT_HAS_TOP_ENMITY, 0 }, xi.jobAbility.SHIELD_BASH)
    end

    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.FLASH }, xi.jobAbility.DIVINE_EMBLEM)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.FLASH }, ai.s.SPECIFIC, xi.magic.spell.FLASH)
    addSpell(member, ai.t.PARTY, { ai.c.HPP_LT, 50 }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)

    -- Cures draw the enemy too, so the tank helps with small wounds while it is after someone else
    if member:getMainJob() == xi.job.PLD then
        addSpell(member, ai.t.PARTY, { { ai.c.HPP_LT, 80 }, { ai.c.NOT_HAS_TOP_ENMITY, 0 } }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    end

    addSpell(member, ai.t.PARTY_DEAD, { ai.c.ALWAYS, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.RAISE)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PROTECT }, ai.s.HIGHEST, xi.magic.spellFamily.PROTECT)
end

profiles[xi.job.DRK] = function(member)
    addStance(member, xi.jobAbility.LAST_RESORT, xi.effect.LAST_RESORT)
    addAbility(member, ai.t.SELF, { { ai.c.NOT_STATUS, xi.effect.SOULEATER }, { ai.c.HPP_GTE, 75 } }, xi.jobAbility.SOULEATER)
    addAbility(member, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, xi.jobAbility.WEAPON_BASH)
    addAbility(member, ai.t.TARGET, { ai.c.IS_ECOSYSTEM, xi.ecosystem.ARCANA }, xi.jobAbility.ARCANE_CIRCLE)
    addStance(member, xi.jobAbility.DIABOLIC_EYE, xi.effect.DIABOLIC_EYE)
    addStance(member, xi.jobAbility.SCARLET_DELIRIUM, xi.effect.SCARLET_DELIRIUM)
    addAbility(member, ai.t.SELF, { ai.c.HPP_LT, 75 }, xi.jobAbility.DARK_SEAL)
    addAbility(member, ai.t.SELF, { ai.c.HPP_LT, 75 }, xi.jobAbility.NETHER_VOID)
    addSpell(member, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, ai.s.SPECIFIC, xi.magic.spell.STUN)
    addSpell(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.HPP_LT, 75 }, ai.s.HIGHEST, xi.magic.spellFamily.DRAIN, 60)
    addSpell(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.MPP_LT, 60 }, ai.s.HIGHEST, xi.magic.spellFamily.ASPIR, 60)
    addSpell(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.NOT_STATUS, xi.effect.STR_BOOST }, ai.s.SPECIFIC, xi.magic.spell.ABSORB_STR, 60)
    addSpell(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.NOT_STATUS, xi.effect.ACCURACY_BOOST }, ai.s.SPECIFIC, xi.magic.spell.ABSORB_ACC, 60)

    -- Puts all MP left into the next weapon skill
    addAbility(member, ai.t.SELF, { { ai.c.TP_GTE, 1000 }, { ai.c.NOT_STATUS, xi.effect.CONSUME_MANA } }, xi.jobAbility.CONSUME_MANA)
end

profiles[xi.job.BRD] = function(member)
    -- Before the songs that they strengthen
    local firstSong = member:getMainLvl() < 29 and xi.effect.MINUET or xi.effect.MARCH
    addAbility(member, ai.t.SELF, { ai.c.NOT_STATUS, firstSong }, xi.jobAbility.NIGHTINGALE)
    addAbility(member, ai.t.SELF, { ai.c.NOT_STATUS, firstSong }, xi.jobAbility.TROUBADOUR)
    addAbility(member, ai.t.SELF, { ai.c.NOT_STATUS, firstSong }, xi.jobAbility.MARCATO)

    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.MARCH }, ai.s.HIGHEST, xi.magic.spellFamily.MARCH)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.MINUET }, ai.s.HIGHEST, xi.magic.spellFamily.VALOR_MINUET)

    -- The second song until the first March
    if member:getMainLvl() < 29 then
        addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.MADRIGAL }, ai.s.HIGHEST, xi.magic.spellFamily.MADRIGAL)
        addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PAEON }, ai.s.HIGHEST, xi.magic.spellFamily.ARMYS_PAEON)
    end

    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.ELEGY }, ai.s.HIGHEST, xi.magic.spellFamily.ELEGY, 60)
end

profiles[xi.job.RNG] = function(member)
    if canShoot(member) then
        addStance(member, xi.jobAbility.SHARPSHOT, xi.effect.SHARPSHOT)
        addStance(member, xi.jobAbility.VELOCITY_SHOT, xi.effect.VELOCITY_SHOT)
        addStance(member, xi.jobAbility.DOUBLE_SHOT, xi.effect.DOUBLE_SHOT)
        addStance(member, xi.jobAbility.BARRAGE, xi.effect.BARRAGE)
        addStance(member, xi.jobAbility.STEALTH_SHOT, xi.effect.STEALTH_SHOT)
        addStance(member, xi.jobAbility.DECOY_SHOT, xi.effect.DECOY_SHOT)
    end
end

profiles[xi.job.SAM] = function(member)
    local mainWeapon = member:getEquippedItem(xi.slot.MAIN)
    if mainWeapon and mainWeapon:isTwoHanded() then
        addStance(member, xi.jobAbility.HASSO, xi.effect.HASSO)
        addAbility(member, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, xi.jobAbility.BLADE_BASH)
    end

    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.THIRD_EYE)
    addAbility(member, ai.t.TARGET, { ai.c.IS_ECOSYSTEM, xi.ecosystem.DEMON }, xi.jobAbility.WARDING_CIRCLE)
    addAbility(member, ai.t.SELF, { { ai.c.TP_GTE, 1000 }, { ai.c.NOT_STATUS, xi.effect.HAGAKURE } }, xi.jobAbility.HAGAKURE)
    addAbility(member, ai.t.SELF, { { ai.c.TP_GTE, 1000 }, { ai.c.NOT_STATUS, xi.effect.SEKKANOKI } }, xi.jobAbility.SEKKANOKI)
    addAbility(member, ai.t.SELF, { { ai.c.TP_GTE, 1000 }, { ai.c.NOT_STATUS, xi.effect.SENGIKORI } }, xi.jobAbility.SENGIKORI)
    addAbility(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { ai.c.TP_GTE, 1000 }, xi.jobAbility.KONZEN_ITTAI)
    addAbility(member, ai.t.SELF, { ai.c.TP_LT, 1000 }, xi.jobAbility.MEDITATE)
end

-- Never Mijin Gakure, which knocks the ninja out
profiles[xi.job.NIN] = function(member)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.COPY_IMAGE }, ai.s.HIGHEST, xi.magic.spellFamily.UTSUSEMI)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.ISSEKIGAN)
    addStance(member, xi.jobAbility.INNIN, xi.effect.INNIN)
    addAbility(member, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, xi.jobAbility.FUTAE)

    if member:getWeaponSkillType(xi.slot.AMMO) == xi.skill.THROWING then
        addStance(member, xi.jobAbility.SANGE, xi.effect.SANGE)
    end

    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.HOJO, 60)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.BLINDNESS }, ai.s.HIGHEST, xi.magic.spellFamily.KURAYAMI, 60)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, ai.s.HIGHEST, xi.magic.spellFamily.JUBAKU, 60)
    addSpell(member, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, ai.s.MB_ELEMENT, xi.magic.spellFamily.NONE)
end

profiles[xi.job.DRG] = function(member)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.JUMP)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.HIGH_JUMP)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.SPIRIT_JUMP)
    addAbility(member, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.SOUL_JUMP)
    addAbility(member, ai.t.TARGET, { ai.c.IS_ECOSYSTEM, xi.ecosystem.DRAGON }, xi.jobAbility.ANCIENT_CIRCLE)
    addAbility(member, ai.t.TARGET, { ai.c.IS_ECOSYSTEM, xi.ecosystem.DRAGON }, xi.jobAbility.DRAGON_BREAKER)
    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.DEFENSE_DOWN }, xi.jobAbility.ANGON)
    addAbility(member, ai.t.TRIGGER_SELF_ACTION_TARGET, { { ai.c.HAS_TOP_ENMITY, 0 }, { ai.c.HPP_LT, 60 } }, xi.jobAbility.SUPER_JUMP)
end

profiles[xi.job.DNC] = function(member)
    if member:knowsAbility(xi.jobAbility.CURING_WALTZ) then
        addAbility(member, ai.t.PARTY, { ai.c.HPP_LT, 40 }, xi.jobAbility.CONTRADANCE)
        member:addGambit(ai.t.PARTY, { ai.c.HPP_LT, 50 }, { ai.r.JA, ai.s.HIGHEST_WALTZ, xi.jobAbility.CURING_WALTZ })
    end

    if member:knowsAbility(xi.jobAbility.DRAIN_SAMBA) then
        member:addGambit(ai.t.SELF, { ai.c.NO_SAMBA, 0 }, { ai.r.JA, ai.s.BEST_SAMBA, xi.jobAbility.DRAIN_SAMBA })
    end

    addAbility(member, ai.t.PARTY, { ai.c.STATUS_FLAG, xi.effectFlag.WALTZABLE }, xi.jobAbility.HEALING_WALTZ)
    addAbility(member, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.FAN_DANCE)
    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.LETHARGIC_DAZE_5 }, xi.jobAbility.PRESTO)
    addAbility(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.LETHARGIC_DAZE_5 }, xi.jobAbility.QUICKSTEP, 20)
end

profiles[xi.job.SCH] = function(member)
    addCures(member, 25, 60)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.PETRIFICATION }, ai.s.SPECIFIC, xi.magic.spell.STONA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.SILENCE }, ai.s.SPECIFIC, xi.magic.spell.SILENA)
    addSpell(member, ai.t.PARTY, { ai.c.STATUS, xi.effect.PARALYSIS }, ai.s.SPECIFIC, xi.magic.spell.PARALYNA)
    addNukes(member, 45)
end

profiles[xi.job.GEO] = function(member)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.COLURE_ACTIVE }, ai.s.BEST_INDI, xi.magic.spellFamily.NONE)
    addNukes(member, 45)
end

profiles[xi.job.RUN] = function(member)
    if member:knowsAbility(xi.jobAbility.IGNIS) then
        member:addGambit(ai.t.SELF, { ai.c.NO_MAX_RUNE, 0 }, { ai.r.JA, ai.s.RUNE_DAY, xi.jobAbility.IGNIS })
    end

    addAbility(member, ai.t.SELF, { { ai.c.HAS_RUNES, 0 }, { ai.c.HAS_TOP_ENMITY, 0 } }, xi.jobAbility.VALLATION)
    addStance(member, xi.jobAbility.SWORDPLAY, xi.effect.SWORDPLAY)
    addSpell(member, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.FLASH }, ai.s.SPECIFIC, xi.magic.spell.FLASH)
    addSpell(member, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PHALANX }, ai.s.HIGHEST, xi.magic.spellFamily.PHALANX)
end

xi.companion.tactics.backLineJobs = set{ xi.job.WHM, xi.job.BLM, xi.job.SMN, xi.job.SCH, xi.job.GEO }

---@param member CBaseEntity
xi.companion.tactics.set = function(member)
    local mainJob = member:getMainJob()
    local subJob  = member:getSubJob()

    xi.companion.jobs.learn(member)

    -- The main job goes first, so its actions win
    if profiles[mainJob] then
        profiles[mainJob](member)
    end

    if profiles[subJob] then
        profiles[subJob](member)
    end

    member:setAutoAttackEnabled(true)
    member:setCompanionDistance(xi.trust.movementType.MELEE)

    if xi.companion.tactics.backLineJobs[mainJob] then
        member:setAutoAttackEnabled(false)
        member:setCompanionDistance(xi.trust.movementType.NO_MOVE)
    elseif canShoot(member) then
        if mainJob == xi.job.RNG then
            member:addGambit(ai.t.TARGET, { ai.c.ALWAYS, 0 }, { ai.r.RATTACK, 0, 0 })
            member:setAutoAttackEnabled(false)

            -- In the middle of where the weapon has no penalty for the distance
            local sweetSpot = xi.combat.ranged.getSweetSpotByAttacker(member)
            member:setCompanionDistance((sweetSpot[1] + sweetSpot[2]) / 2, (sweetSpot[2] - sweetSpot[1]) / 2)
        elseif mainJob == xi.job.COR then
            addStance(member, xi.jobAbility.TRIPLE_SHOT, xi.effect.TRIPLE_SHOT)
            member:addGambit(ai.t.TARGET, { ai.c.ALWAYS, 0 }, { ai.r.RATTACK, 0, 0 }, 10)
        end
    end

    -- Waits a little for a skillchain to close
    member:setTrustTPSkillSettings(ai.tp.CLOSER_UNTIL_TP, ai.s.HIGHEST, 1500)
end
