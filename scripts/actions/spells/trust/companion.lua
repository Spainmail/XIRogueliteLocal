-----------------------------------
-- Companion
-- How player-made companions fight. Spawned by companionutils::Spawn, not by a spell.
-- Spells they can not cast are skipped by the gambit system. Job abilities are only added
-- if their jobs and levels allow them.
-----------------------------------
---@type TSpellTrust
local spellObject = {}

local rollInterval = 60 -- Seconds between tries for the same roll

-- Whether an ability comes with the main or support job at its current level
local function knowsAbility(mob, abilityId)
    local ability = GetAbility(abilityId)
    if not ability then
        return false
    end

    if ability:getJob() == mob:getMainJob() then
        return mob:getMainLvl() >= ability:getLevel()
    end

    return ability:getJob() == mob:getSubJob() and mob:getSubLvl() >= ability:getLevel()
end

local function addAbility(mob, target, conditions, abilityId, retryDelay)
    if knowsAbility(mob, abilityId) then
        mob:addGambit(target, conditions, { ai.r.JA, ai.s.SPECIFIC, abilityId }, retryDelay)
    end
end

-- Keeps an ability's own effect up while fighting
local function addStance(mob, abilityId, effectId)
    addAbility(mob, ai.t.SELF, { ai.c.NOT_STATUS, effectId }, abilityId)
end

local function addSpell(mob, target, conditions, selector, spell, retryDelay)
    mob:addGambit(target, conditions, { ai.r.MA, selector, spell }, retryDelay)
end

-- Raises come between, once nobody left standing is in danger
local function addCures(mob, emergencyPercent, normalPercent)
    addSpell(mob, ai.t.PARTY, { ai.c.HPP_LT, emergencyPercent }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.SLEEP_I }, ai.s.SPECIFIC, xi.magic.spell.CURE)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.SLEEP_II }, ai.s.SPECIFIC, xi.magic.spell.CURE)
    addSpell(mob, ai.t.PARTY, { ai.c.HPP_LT, 50 }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    addSpell(mob, ai.t.PARTY_DEAD, { ai.c.ALWAYS, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.RAISE)
    addSpell(mob, ai.t.PARTY, { ai.c.HPP_LT, normalPercent }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
end

local function addNukes(mob, delay)
    addSpell(mob, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, ai.s.MB_ELEMENT, xi.magic.spellFamily.NONE)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_SC_AVAILABLE, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.NONE, delay)
end

local function canShoot(mob)
    local weapon = mob:getEquippedItem(xi.slot.RANGED)
    local ammo   = mob:getEquippedItem(xi.slot.AMMO)
    if not weapon then
        return ammo ~= nil and ammo:getSkillType() == xi.skill.THROWING
    end

    local skill = weapon:getSkillType()
    if skill == xi.skill.THROWING then
        return true
    end

    return ammo ~= nil and (skill == xi.skill.ARCHERY or skill == xi.skill.MARKSMANSHIP)
end

local profiles = {}

profiles[xi.job.WAR] = function(mob)
    addAbility(mob, ai.t.TARGET, { ai.c.NOT_PT_HAS_TANK, 0 }, xi.jobAbility.PROVOKE)
    addStance(mob, xi.jobAbility.BERSERK, xi.effect.BERSERK)
    addStance(mob, xi.jobAbility.AGGRESSOR, xi.effect.AGGRESSOR)
    addStance(mob, xi.jobAbility.WARCRY, xi.effect.WARCRY)
    addStance(mob, xi.jobAbility.RETALIATION, xi.effect.RETALIATION)
end

profiles[xi.job.MNK] = function(mob)
    addAbility(mob, ai.t.SELF, { ai.c.HPP_LT, 50 }, xi.jobAbility.CHAKRA)
    addStance(mob, xi.jobAbility.FOCUS, xi.effect.FOCUS)
    addAbility(mob, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.DODGE)
    addStance(mob, xi.jobAbility.IMPETUS, xi.effect.IMPETUS)
end

profiles[xi.job.WHM] = function(mob)
    addAbility(mob, ai.t.PARTY, { ai.c.HPP_LT, 25 }, xi.jobAbility.DIVINE_SEAL)
    addCures(mob, 25, 75)

    addStance(mob, xi.jobAbility.AFFLATUS_SOLACE, xi.effect.AFFLATUS_SOLACE)

    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.PETRIFICATION }, ai.s.SPECIFIC, xi.magic.spell.STONA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.SILENCE }, ai.s.SPECIFIC, xi.magic.spell.SILENA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.PARALYSIS }, ai.s.SPECIFIC, xi.magic.spell.PARALYNA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.CURSE_I }, ai.s.SPECIFIC, xi.magic.spell.CURSNA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.BLINDNESS }, ai.s.SPECIFIC, xi.magic.spell.BLINDNA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.POISON }, ai.s.SPECIFIC, xi.magic.spell.POISONA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS, xi.effect.DISEASE }, ai.s.SPECIFIC, xi.magic.spell.VIRUNA)
    addSpell(mob, ai.t.PARTY, { ai.c.STATUS_FLAG, xi.effectFlag.ERASABLE }, ai.s.SPECIFIC, xi.magic.spell.ERASE)

    addSpell(mob, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.PROTECT }, ai.s.HIGHEST, xi.magic.spellFamily.PROTECTRA)
    addSpell(mob, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.SHELL }, ai.s.HIGHEST, xi.magic.spellFamily.SHELLRA)
    addSpell(mob, ai.t.MELEE, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)

    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, ai.s.HIGHEST, xi.magic.spellFamily.PARALYZE, 60)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.SLOW, 60)
end

profiles[xi.job.BLM] = function(mob)
    addAbility(mob, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, xi.jobAbility.ELEMENTAL_SEAL)
    addNukes(mob, 30)
end

profiles[xi.job.RDM] = function(mob)
    addAbility(mob, ai.t.SELF, { { ai.c.MPP_LT, 20 }, { ai.c.HPP_GTE, 60 } }, xi.jobAbility.CONVERT)
    addCures(mob, 25, 60)

    addStance(mob, xi.jobAbility.COMPOSURE, xi.effect.COMPOSURE)

    addSpell(mob, ai.t.MASTER, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)
    addSpell(mob, ai.t.MELEE, { ai.c.NOT_STATUS, xi.effect.HASTE }, ai.s.HIGHEST, xi.magic.spellFamily.HASTE)
    addSpell(mob, ai.t.CASTER, { ai.c.NOT_STATUS, xi.effect.REFRESH }, ai.s.HIGHEST, xi.magic.spellFamily.REFRESH)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.REFRESH }, ai.s.HIGHEST, xi.magic.spellFamily.REFRESH)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PHALANX }, ai.s.HIGHEST, xi.magic.spellFamily.PHALANX)

    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.PARALYSIS }, ai.s.HIGHEST, xi.magic.spellFamily.PARALYZE, 60)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.SLOW, 60)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.DIA }, ai.s.HIGHEST, xi.magic.spellFamily.DIA, 60)
    addSpell(mob, ai.t.TARGET, { ai.c.MB_AVAILABLE, 0 }, ai.s.MB_ELEMENT, xi.magic.spellFamily.NONE)
end

profiles[xi.job.THF] = function(mob)
    addAbility(mob, ai.t.SELF, { ai.c.NOT_HAS_TOP_ENMITY, 0 }, xi.jobAbility.SNEAK_ATTACK)
    addAbility(mob, ai.t.SELF, { ai.c.NOT_HAS_TOP_ENMITY, 0 }, xi.jobAbility.TRICK_ATTACK)
end

profiles[xi.job.PLD] = function(mob)
    addAbility(mob, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.SENTINEL)
    addAbility(mob, ai.t.SELF, { ai.c.HPP_LT, 50 }, xi.jobAbility.RAMPART)
    addStance(mob, xi.jobAbility.MAJESTY, xi.effect.MAJESTY)

    if mob:getShieldSize() > 0 then
        addAbility(mob, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, xi.jobAbility.SHIELD_BASH)
    end

    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.FLASH }, ai.s.SPECIFIC, xi.magic.spell.FLASH)
    addSpell(mob, ai.t.PARTY, { ai.c.HPP_LT, 50 }, ai.s.HIGHEST, xi.magic.spellFamily.CURE)
    addSpell(mob, ai.t.PARTY_DEAD, { ai.c.ALWAYS, 0 }, ai.s.HIGHEST, xi.magic.spellFamily.RAISE)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PROTECT }, ai.s.HIGHEST, xi.magic.spellFamily.PROTECT)
end

profiles[xi.job.DRK] = function(mob)
    addStance(mob, xi.jobAbility.LAST_RESORT, xi.effect.LAST_RESORT)
    addAbility(mob, ai.t.SELF, { { ai.c.NOT_STATUS, xi.effect.SOULEATER }, { ai.c.HPP_GTE, 75 } }, xi.jobAbility.SOULEATER)
    addAbility(mob, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, xi.jobAbility.WEAPON_BASH)
    addSpell(mob, ai.t.TARGET, { ai.c.CASTING_MA, 0 }, ai.s.SPECIFIC, xi.magic.spell.STUN)
    addSpell(mob, ai.t.SELF, { ai.c.HPP_LT, 60 }, ai.s.HIGHEST, xi.magic.spellFamily.DRAIN, 60)
end

profiles[xi.job.BRD] = function(mob)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.MARCH }, ai.s.HIGHEST, xi.magic.spellFamily.MARCH)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.MINUET }, ai.s.HIGHEST, xi.magic.spellFamily.VALOR_MINUET)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.ELEGY }, ai.s.HIGHEST, xi.magic.spellFamily.ELEGY, 60)
end

profiles[xi.job.RNG] = function(mob)
    if canShoot(mob) then
        addStance(mob, xi.jobAbility.SHARPSHOT, xi.effect.SHARPSHOT)
        addStance(mob, xi.jobAbility.VELOCITY_SHOT, xi.effect.VELOCITY_SHOT)
        addStance(mob, xi.jobAbility.DOUBLE_SHOT, xi.effect.DOUBLE_SHOT)
        addStance(mob, xi.jobAbility.BARRAGE, xi.effect.BARRAGE)
    end
end

profiles[xi.job.SAM] = function(mob)
    local mainWeapon = mob:getEquippedItem(xi.slot.MAIN)
    if mainWeapon and mainWeapon:isTwoHanded() then
        addStance(mob, xi.jobAbility.HASSO, xi.effect.HASSO)
    end

    addAbility(mob, ai.t.SELF, { ai.c.HAS_TOP_ENMITY, 0 }, xi.jobAbility.THIRD_EYE)
    addAbility(mob, ai.t.SELF, { ai.c.TP_LT, 1000 }, xi.jobAbility.MEDITATE)
end

profiles[xi.job.NIN] = function(mob)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.COPY_IMAGE }, ai.s.HIGHEST, xi.magic.spellFamily.UTSUSEMI)
    addStance(mob, xi.jobAbility.INNIN, xi.effect.INNIN)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.SLOW }, ai.s.HIGHEST, xi.magic.spellFamily.HOJO, 60)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.BLINDNESS }, ai.s.HIGHEST, xi.magic.spellFamily.KURAYAMI, 60)
end

profiles[xi.job.DRG] = function(mob)
    addAbility(mob, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.JUMP)
    addAbility(mob, ai.t.TARGET, { ai.c.ALWAYS, 0 }, xi.jobAbility.HIGH_JUMP)
end

profiles[xi.job.COR] = function(mob)
    addAbility(mob, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.CORSAIRS_ROLL }, xi.jobAbility.CORSAIRS_ROLL, rollInterval)
    addAbility(mob, ai.t.PARTY, { ai.c.NOT_STATUS, xi.effect.CHAOS_ROLL }, xi.jobAbility.CHAOS_ROLL, rollInterval)
end

profiles[xi.job.DNC] = function(mob)
    -- These pick a rank by main level, so they are for a main dancer
    if mob:getMainJob() == xi.job.DNC then
        if mob:getMainLvl() >= GetAbility(xi.jobAbility.CURING_WALTZ):getLevel() then
            mob:addGambit(ai.t.PARTY, { ai.c.HPP_LT, 50 }, { ai.r.JA, ai.s.HIGHEST_WALTZ, xi.jobAbility.CURING_WALTZ })
        end

        if mob:getMainLvl() >= GetAbility(xi.jobAbility.DRAIN_SAMBA):getLevel() then
            mob:addGambit(ai.t.SELF, { ai.c.NO_SAMBA, 0 }, { ai.r.JA, ai.s.BEST_SAMBA, xi.jobAbility.DRAIN_SAMBA })
        end
    end

    addAbility(mob, ai.t.SELF, { ai.c.STATUS_FLAG, xi.effectFlag.WALTZABLE }, xi.jobAbility.HEALING_WALTZ)
    addAbility(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.LETHARGIC_DAZE_5 }, xi.jobAbility.QUICKSTEP, 20)
end

profiles[xi.job.SCH] = function(mob)
    addStance(mob, xi.jobAbility.LIGHT_ARTS, xi.effect.LIGHT_ARTS)
    addCures(mob, 25, 60)
    addNukes(mob, 45)
end

profiles[xi.job.GEO] = function(mob)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.COLURE_ACTIVE }, ai.s.BEST_INDI, xi.magic.spellFamily.NONE)
    addNukes(mob, 45)
end

profiles[xi.job.RUN] = function(mob)
    if knowsAbility(mob, xi.jobAbility.IGNIS) then
        mob:addGambit(ai.t.SELF, { ai.c.NO_MAX_RUNE, 0 }, { ai.r.JA, ai.s.RUNE_DAY, xi.jobAbility.IGNIS })
    end

    addAbility(mob, ai.t.SELF, { { ai.c.HAS_RUNES, 0 }, { ai.c.HAS_TOP_ENMITY, 0 } }, xi.jobAbility.VALLATION)
    addStance(mob, xi.jobAbility.SWORDPLAY, xi.effect.SWORDPLAY)
    addSpell(mob, ai.t.TARGET, { ai.c.NOT_STATUS, xi.effect.FLASH }, ai.s.SPECIFIC, xi.magic.spell.FLASH)
    addSpell(mob, ai.t.SELF, { ai.c.NOT_STATUS, xi.effect.PHALANX }, ai.s.HIGHEST, xi.magic.spellFamily.PHALANX)
end

local backLineJobs = set{ xi.job.WHM, xi.job.BLM, xi.job.SCH, xi.job.GEO }

spellObject.onMobSpawn = function(mob)
    local mainJob = mob:getMainJob()
    local subJob  = mob:getSubJob()

    -- The main job goes first, so its actions win
    if profiles[mainJob] then
        profiles[mainJob](mob)
    end

    if profiles[subJob] then
        profiles[subJob](mob)
    end

    if backLineJobs[mainJob] then
        mob:setAutoAttackEnabled(false)
        mob:setMobMod(xi.mobMod.TRUST_DISTANCE, xi.trust.movementType.NO_MOVE)
    elseif canShoot(mob) then
        if mainJob == xi.job.RNG then
            mob:addGambit(ai.t.TARGET, { ai.c.ALWAYS, 0 }, { ai.r.RATTACK, 0, 0 })
            mob:setAutoAttackEnabled(false)
            mob:setMobMod(xi.mobMod.TRUST_DISTANCE, xi.trust.movementType.LONG_RANGE)
        elseif mainJob == xi.job.COR then
            mob:addGambit(ai.t.TARGET, { ai.c.ALWAYS, 0 }, { ai.r.RATTACK, 0, 0 }, 10)
        end
    end

    -- Waits a little for a skillchain to close
    mob:setTrustTPSkillSettings(ai.tp.CLOSER_UNTIL_TP, ai.s.HIGHEST, 1500)
end

return spellObject
