-----------------------------------
-- Boons of roguelite runs that need more than a modifier, see xi.roguelite.chestUpgrades
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_chests')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

local getBoonValue = xi.roguelite.getBoonValue

-- Read by the server when someone shoots, in percent
local volleyVar = '[Run]Volley'

local raiseLevel = 3 -- Loses the least EXP

-- What the boons give right now. It depends on the enemies.
---@param run table
---@param fighting integer How many enemies fight the party
---@return table<xi.mod, integer>
local function getFightMods(run, fighting)
    local copies = run.copies
    local mods   = {}

    if copies.close_ranks then
        local perEnemy, most = getBoonValue('close_ranks', copies.close_ranks)
        mods[xi.mod.DMG]     = -100 * math.min(perEnemy * fighting, most)
    end

    if copies.bloodlust then
        local perKill, most = getBoonValue('bloodlust', copies.bloodlust)
        local bonus         = math.min(perKill * run.roomKills, most)
        mods[xi.mod.ATTP]   = bonus
        mods[xi.mod.RATTP]  = bonus
        mods[xi.mod.MATT]   = bonus
    end

    if
        copies.economizer and
        run.fightStarted and
        GetSystemTime() - run.fightStarted < getBoonValue('economizer', copies.economizer)
    then
        mods[xi.mod.NO_SPELL_MP_DEPLETION] = 100
    end

    return mods
end

-- The first ones to fall in a room get up by themselves
---@param player CBaseEntity
---@param run table
local function giveSecondWind(player, run)
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if
            run.secondWinds < (run.copies.second_wind or 0) and
            member:isDead() and
            member:getHP() <= 0
        then
            run.secondWinds = run.secondWinds + 1
            member:sendReraise(raiseLevel)
            member:acceptRaise()
            member:delStatusEffectSilent(xi.effect.WEAKNESS)
            member:setHP(math.ceil(member:getMaxHP() / 2))
            player:printToPlayer(string.format('%s gets a second wind!', member:getName()), xi.msg.channel.SYSTEM_3)
        end
    end
end

-- Once each second during a fight
---@param player CBaseEntity
---@param run table
---@param left table<integer, CBaseEntity[]> The enemies of each group
xi.roguelite.updateBoons = function(player, run, left)
    local fighting = 0
    for _, enemies in pairs(left) do
        for _, mob in ipairs(enemies) do
            fighting = fighting + (mob:isEngaged() and 1 or 0)
        end
    end

    run.fightStarted = fighting > 0 and (run.fightStarted or GetSystemTime()) or nil

    if run.state == xi.roguelite.state.FIGHT then
        giveSecondWind(player, run)
    end

    local mods   = getFightMods(run, fighting)
    local volley = run.copies.volley and getBoonValue('volley', run.copies.volley) or 0
    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        local given = run.boonMods[member:getID()] or {}
        for _, mod in ipairs({ xi.mod.DMG, xi.mod.ATTP, xi.mod.RATTP, xi.mod.MATT, xi.mod.NO_SPELL_MP_DEPLETION }) do
            local change = (mods[mod] or 0) - (given[mod] or 0)
            if change ~= 0 then
                member:addMod(mod, change)
            end
        end

        run.boonMods[member:getID()] = mods
        member:setLocalVar(volleyVar, volley)
    end
end

-- Endless Chain
---@param player CBaseEntity
---@param run table
xi.roguelite.rewardSkillchain = function(player, run)
    if not run.copies.endless_chain then
        return
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:isAlive() then
            member:addTP(getBoonValue('endless_chain', run.copies.endless_chain))
        end
    end
end

-- Mana Echo. A spell on several enemies counts once.
---@param run table
---@param target CBaseEntity
---@param caster CBaseEntity
---@param spell CSpell
---@param action CAction
xi.roguelite.rewardMagicBurst = function(run, target, caster, spell, action)
    if
        not run.copies.mana_echo or
        not caster:isPC() or
        spell:getPrimaryTargetID() ~= target:getID() or
        spell:getMPCost() == 0 or
        xi.combat.magicBurst.getMagicBurstTier(target, spell:getElement()) == 0
    then
        return
    end

    local percentMP, percentRecast = getBoonValue('mana_echo', run.copies.mana_echo)
    local wasFree                  = caster:getMod(xi.mod.NO_SPELL_MP_DEPLETION) >= 100 or caster:hasStatusEffect(xi.effect.MANAFONT)
    if not wasFree then
        caster:addMP(math.floor(spell:getMPCost() * percentMP / 100))
    end

    -- The server and the game both count the recast
    caster:shortenRecast(xi.recast.MAGIC, spell:getID(), percentRecast)
    action:setRecast(math.ceil(action:getRecast() * (100 - percentRecast) / 100))
end
