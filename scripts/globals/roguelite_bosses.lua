-----------------------------------
-- Roguelite bosses: who waits in the arena, and how each of them fights
-- The arenas and the numbers of each room are in scripts/globals/roguelite_rooms.lua
-----------------------------------
require('scripts/globals/roguelite_rooms')

xi = xi or {}
xi.roguelite = xi.roguelite or {}

local cureIIILevel = 20
local roomType     = xi.roguelite.roomType

-- Retail bosses are made for long fights of six players. Here an effect from a boss lasts at most this many seconds.
-- It counts for what they do to the party and to themselves.
local longestEffects =
{
    [xi.effect.ACCURACY_DOWN ] = 45,
    [xi.effect.ARROW_SHIELD  ] = 20,
    [xi.effect.ATTACK_DOWN   ] = 45,
    [xi.effect.BIND          ] = 15,
    [xi.effect.BLINDNESS     ] = 45,
    [xi.effect.CHAINSPELL    ] = 10,
    [xi.effect.CURSE_I       ] = 45,
    [xi.effect.DEFENSE_BOOST ] = 45,
    [xi.effect.DEFENSE_DOWN  ] = 45,
    [xi.effect.EVASION_BOOST ] = 45,
    [xi.effect.EVASION_DOWN  ] = 45,
    [xi.effect.FROST         ] = 30,
    [xi.effect.INVINCIBLE    ] = 15,
    [xi.effect.MAGIC_SHIELD  ] = 20,
    [xi.effect.PARALYSIS     ] = 30,
    [xi.effect.PERFECT_DODGE ] = 15,
    [xi.effect.PETRIFICATION ] = 8,
    [xi.effect.PLAGUE        ] = 30,
    [xi.effect.POISON        ] = 30,
    [xi.effect.SILENCE       ] = 20,
    [xi.effect.SLEEP_I       ] = 15,
    [xi.effect.SLOW          ] = 45,
    [xi.effect.STUN          ] = 5,
    [xi.effect.WARCRY        ] = 45,
}

local function shortenEffects(mob, target)
    for effectId, seconds in pairs(longestEffects) do
        local effect = target:getStatusEffect(effectId)
        if
            effect and
            effect:getOriginID() == mob:getID() and
            effect:getDuration() > seconds * 1000
        then
            effect:setDuration(seconds * 1000)
        end
    end
end

-- For every boss that is not made for the run already
---@param mob CBaseEntity
local function limitEffects(mob)
    mob:addListener('WEAPONSKILL_USE', 'ROGUELITE_LIMIT', function(user, target)
        shortenEffects(user, target)
    end)

    -- This tells only the first target of a spell
    mob:addListener('MAGIC_USE', 'ROGUELITE_LIMIT_MAGIC', function(caster, target)
        if target:getID() == caster:getID() then
            return
        end

        for _, member in ipairs(target:getPartyWithTrusts()) do
            shortenEffects(caster, member)
        end
    end)
end

-----------------------------------
-- Avatars
-----------------------------------

local avatarImmunities =
{
    xi.immunity.BLIND, xi.immunity.SLOW, xi.immunity.PARALYZE, xi.immunity.GRAVITY, xi.immunity.BIND,
    xi.immunity.SILENCE, xi.immunity.LIGHT_SLEEP, xi.immunity.DARK_SLEEP, xi.immunity.TERROR,
}

local elementNames =
{
    [xi.element.FIRE   ] = 'Fire',
    [xi.element.ICE    ] = 'Ice',
    [xi.element.WIND   ] = 'Wind',
    [xi.element.EARTH  ] = 'Earth',
    [xi.element.THUNDER] = 'Lightning',
    [xi.element.WATER  ] = 'Water',
}

-- Like in the Trial Size quests, but not as hard on a party without mages. bigAttack is used once at around half HP.
local function makeAvatar(name, zone, template, element, bigAttack, absorb)
    return
    {
        element = element,
        text    = string.format('Defeat %s', name),
        name    = name,
        fight   = string.format('Trial-size Trial by %s', elementNames[element]),

        enemies =
        {
            {
                zone     = zone,
                template = template,
                name     = name,
                mixins   = { require('scripts/mixins/job_special') },

                onMobEngage = function(mob)
                    mob:setTP(3000)
                end,

                onAdditionalEffect = function(mob, target, damage)
                    local params =
                    {
                        chance         = 100,
                        attackType     = xi.attackType.MAGICAL,
                        magicalElement = element,
                        basePower      = math.floor(damage / 2),
                        actorStat      = xi.mod.INT,
                    }

                    return xi.combat.action.executeAddEffectDamage(mob, target, params)
                end,

                setup = function(mob)
                    xi.mix.jobSpecial.config(mob, { specials = { { id = bigAttack, hpp = math.randomInt(40, 55) } } })
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_RANGE, 40)
                    mob:setMobMod(xi.mobMod.ADD_EFFECT, 1)
                    mob:setMod(absorb, 100)
                    mob:setMod(xi.mod.UDMGPHYS, -2500)
                    mob:setMod(xi.mod.UDMGRANGE, -2500)
                    mob:addMod(xi.mod.MATT, -35) -- The big attack is made for level 20

                    for _, immunity in ipairs(avatarImmunities) do
                        mob:addImmunity(immunity)
                    end
                end,
            },
        },
    }
end

-----------------------------------
-- The dragon and the ahriman of mission 2-3
-----------------------------------

local function makeDragonPair(dragon, ahriman, zone, dragonImmunities)
    return
    {
        {
            zone     = zone,
            template = dragon,
            hp       = 60,
            damage   = 85,

            setup = function(mob)
                for _, immunity in ipairs(dragonImmunities) do
                    mob:addImmunity(immunity)
                end
            end,
        },
        {
            zone     = zone,
            template = ahriman,
            hp       = 40,
            damage   = 70,

            setup = function(mob)
                mob:setMobMod(xi.mobMod.MAGIC_COOL, 30)
                mob:addMod(xi.mod.MATT, -30) -- Its gaze and its spells would knock out a mage
            end,
        },
    }
end

-----------------------------------
-- The Waughroon Kid
-----------------------------------

local kidCounterHPP = 40

local function setupKid(mob)
    mob:setMobMod(xi.mobMod.ADD_EFFECT, 1)
    mob:setMod(xi.mod.REGEN, math.max(1, math.floor(mob:getMaxHP() / 400))) -- 2% on retail

    -- Blow and Blank Gaze come twice in a row
    mob:addListener('WEAPONSKILL_STATE_EXIT', 'ROGUELITE_KID_REPEAT', function(kid, skillId, wasExecuted)
        if
            not wasExecuted or
            (skillId ~= xi.mobSkill.BLOW and skillId ~= xi.mobSkill.BLANK_GAZE)
        then
            return
        end

        kid:setLocalVar('repeatMove', kid:getLocalVar('repeatMove') == 0 and skillId or 0)
    end)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_KID_TICK', function(kid)
        if xi.combat.behavior.isEntityBusy(kid) then
            return
        end

        local repeatMove = kid:getLocalVar('repeatMove')
        if repeatMove ~= 0 then
            kid:useMobAbility(repeatMove)
        elseif kid:getHPP() <= kidCounterHPP and kid:getLocalVar('counterstanceUsed') == 0 then
            -- Retail uses COUNTERSTANCE_3, which has no script. This one does the same.
            kid:setLocalVar('counterstanceUsed', 1)
            kid:useMobAbility(xi.mobSkill.COUNTERSTANCE_1)
        end
    end)
end

-----------------------------------
-- Snoll Tzar
-----------------------------------

-- It grows on a clock like on retail, a little slower. The biggest one explodes, and it starts small again.
local tzarSmallest  = 4 -- The animation sub
local tzarBiggest   = 7
local tzarDamage    = { [4] = 100, [5] = 108, [6] = 116, [7] = 124 } -- In percent of its own damage
local tzarFirstTime = 25
local tzarLastTime  = 20

local function resizeTzar(mob, size)
    mob:setAnimationSub(size)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, math.floor(mob:getLocalVar('baseDamage') * tzarDamage[size] / 100))
    mob:setLocalVar('changeTime', mob:getBattleTime() + (size == tzarBiggest and tzarLastTime or math.randomInt(25, 30)))
end

local function setupTzar(mob)
    mob:setLocalVar('baseDamage', mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER))
    mob:setLocalVar('combustionShare', 33) -- See scripts/actions/mobskills/hypothermal_combustion_tzar.lua
    mob:setAnimationSub(tzarSmallest)

    mob:addListener('ENGAGE', 'ROGUELITE_TZAR_ENGAGE', function(tzar)
        tzar:setLocalVar('changeTime', tzarFirstTime)
    end)

    mob:addListener('WEAPONSKILL_STATE_EXIT', 'ROGUELITE_TZAR_EXPLOSION', function(tzar, skillId, wasExecuted)
        if skillId == xi.mobSkill.HYPOTHERMAL_COMBUSTION_2 and wasExecuted then
            resizeTzar(tzar, tzarSmallest)
        end
    end)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_TZAR_TICK', function(tzar)
        if
            tzar:getBattleTime() < tzar:getLocalVar('changeTime') or
            xi.combat.behavior.isEntityBusy(tzar)
        then
            return
        end

        local size = tzar:getAnimationSub()
        if size >= tzarBiggest then
            tzar:useMobAbility(xi.mobSkill.HYPOTHERMAL_COMBUSTION_2)
        else
            resizeTzar(tzar, size + 1)
        end
    end)
end

-----------------------------------
-- Apis
-----------------------------------

-- Retail has a fourth stance, without any damage taken. Damage is in percent of its own.
local apisStances =
{
    { physical =     0, magical =     0, damage = 100, delay = 260, doubleAttack =  0, animation = 438 },
    { physical =  5000, magical =  5000, damage = 160, delay = 200, doubleAttack = 25, animation = 432 },
    { physical = -5000, magical = 10000, damage = 100, delay = 200, doubleAttack = 25, animation = 439 },
}

local function setApisStance(mob, number)
    local stance = apisStances[number]
    mob:setMod(xi.mod.UDMGPHYS, stance.physical)
    mob:setMod(xi.mod.UDMGRANGE, stance.physical)
    mob:setMod(xi.mod.UDMGMAGIC, stance.magical)
    mob:setMod(xi.mod.UDMGBREATH, stance.magical)
    mob:setMod(xi.mod.DOUBLE_ATTACK, stance.doubleAttack)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, math.floor(mob:getLocalVar('baseDamage') * stance.damage / 100))
    mob:setDelay(stance.delay)
    mob:setLocalVar('stance', number)
    mob:setLocalVar('changeTime', mob:getBattleTime() + math.randomInt(20, 30)) -- 60 to 90 on retail
end

local function setupApis(mob)
    mob:setLocalVar('baseDamage', mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER))
    setApisStance(mob, 1)

    mob:addListener('ENGAGE', 'ROGUELITE_APIS_ENGAGE', function(apis)
        apis:setLocalVar('changeTime', 20)
    end)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_APIS_TICK', function(apis)
        if
            apis:getBattleTime() < apis:getLocalVar('changeTime') or
            xi.combat.behavior.isEntityBusy(apis)
        then
            return
        end

        -- Always another one
        local number = (apis:getLocalVar('stance') + math.randomInt(0, 1)) % #apisStances + 1
        setApisStance(apis, number)
        apis:injectActionPacket(apis:getID(), 11, apisStances[number].animation, 0, 0x18, 0, 0, 0)
    end)
end

-- A large party gives a boss TP much faster, but it doesn't hit everyone more often for it
local skillPause = 15

local function pauseSkills(mob)
    mob:addListener('WEAPONSKILL_STATE_EXIT', 'ROGUELITE_PAUSE', function(boss)
        boss:setMobAbilityEnabled(false)
        boss:setLocalVar('skillTime', boss:getBattleTime() + skillPause)
    end)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_PAUSE_TICK', function(boss)
        if boss:getBattleTime() >= boss:getLocalVar('skillTime') then
            boss:setMobAbilityEnabled(true)
        end
    end)
end

-----------------------------------
-- The Shadow Lord
-----------------------------------

-- Below half of his HP he ignores either magic or weapons. On retail he changes after losing 1000 HP or 5 minutes,
-- which would leave a party without mages waiting for too long.
local lordStance      = { FIRST = 0, MAGIC = 1, WEAPON = 2 } -- The animation sub
local lordStanceHPP   = 10
local lordStanceTime  = 30
local lordImplodeTime = 9
local lordFallTime    = 12 -- As long as his last animation

local function setLordStance(mob, stance)
    mob:setAnimationSub(stance)
    mob:setAutoAttackEnabled(stance == lordStance.WEAPON)
    mob:setMagicCastingEnabled(stance == lordStance.MAGIC)
    mob:setMobMod(xi.mobMod.MAGIC_COOL, 15) -- 8 on retail

    mob:delStatusEffectSilent(xi.effect.PHYSICAL_SHIELD)
    mob:delStatusEffectSilent(xi.effect.ARROW_SHIELD)
    mob:delStatusEffectSilent(xi.effect.MAGIC_SHIELD)

    if stance == lordStance.WEAPON then
        mob:addStatusEffect(xi.effect.PHYSICAL_SHIELD, { power = 1, origin = mob, icon = 0 })
        mob:addStatusEffect(xi.effect.ARROW_SHIELD, { power = 1, origin = mob, icon = 0 })
    else
        mob:addStatusEffect(xi.effect.MAGIC_SHIELD, { power = 1, origin = mob, icon = 0 })
    end

    mob:setLocalVar('changeTime', mob:getBattleTime() + lordStanceTime)
    mob:setLocalVar('changeHPP', math.max(0, mob:getHPP() - lordStanceHPP))
end

local function addLordImmunities(mob)
    mob:addImmunity(xi.immunity.DARK_SLEEP)
    mob:addImmunity(xi.immunity.LIGHT_SLEEP)
    mob:addImmunity(xi.immunity.SILENCE)
end

local function setupLord(mob)
    addLordImmunities(mob)
    mob:setAnimationSub(lordStance.FIRST)
    mob:setMod(xi.mod.DESPAWN_TIME_REDUCTION, 14) -- As on retail, so he is gone once his last form rises
    mob:setMobMod(xi.mobMod.MAGIC_COOL, 35) -- 20 on retail
    mob:setMobMod(xi.mobMod.NO_SPELL_COST, 1)
    mob:addMod(xi.mod.MATT, -8) -- Nearly all of his spells hit everyone

    -- Whoever hits him while he casts is blinded
    mob:addListener('TAKE_DAMAGE', 'ROGUELITE_LORD_BLIND', function(lord, amount, attacker)
        if
            attacker and
            lord:getAnimationSub() == lordStance.MAGIC and
            not xi.combat.behavior.isEntityBusy(lord) and
            not attacker:hasStatusEffect(xi.effect.BLINDNESS)
        then
            lord:castSpell(xi.magic.spell.BLIND, attacker)
        end
    end)

    pauseSkills(mob)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_LORD_TICK', function(lord)
        local stance = lord:getAnimationSub()
        if stance == lordStance.FIRST then
            if lord:getHPP() <= 50 then
                setLordStance(lord, lordStance.MAGIC)
            end

            return
        end

        if
            lord:getHPP() > lord:getLocalVar('changeHPP') and
            lord:getBattleTime() < lord:getLocalVar('changeTime')
        then
            return
        end

        if stance == lordStance.MAGIC then
            setLordStance(lord, lordStance.WEAPON)
            return
        end

        lord:useMobAbility(xi.mobSkill.DARK_NOVA)
        setLordStance(lord, lordStance.MAGIC)
    end)
end

-- He only uses Implosion. At 1 HP he falls by himself.
local function setupLastLord(mob)
    addLordImmunities(mob)
    mob:setUnkillable(true)
    mob:setAutoAttackEnabled(false)
    mob:setMagicCastingEnabled(false)
    mob:setMobAbilityEnabled(false)

    mob:addListener('COMBAT_TICK', 'ROGUELITE_LORD_TICK', function(lord)
        local fallTime = lord:getLocalVar('fallTime')
        if fallTime > 0 then
            if lord:getBattleTime() >= fallTime then
                lord:setUnkillable(false)
                lord:setHP(0)
            end

            return
        end

        if xi.combat.behavior.isEntityBusy(lord) then
            return
        end

        if lord:getHP() <= 1 then
            lord:setLocalVar('fallTime', lord:getBattleTime() + lordFallTime)
            lord:useMobAbility(xi.mobSkill.SHADOW_LORD_DEATH, lord)
        elseif lord:getBattleTime() >= lord:getLocalVar('implodeTime') then
            lord:setLocalVar('implodeTime', lord:getBattleTime() + lordImplodeTime)
            lord:useMobAbility(xi.mobSkill.IMPLOSION)
        end
    end)
end

-----------------------------------
-- Masters
-----------------------------------

local petVar      = 'RoguelitePet'
local givesUpAt   = 20 -- Of Maat too, HP in percent
local maatLook    = 762
local moveChance  = 50 -- For Maat to use a move of the job, in percent. The others are his own punches.
local masterCures = 40 -- After Hundred Fists, or else a cure could keep it away

-- They use the two-hour ability of their job once, at around half HP. onUse adds what the ability itself doesn't do.
local function setupMaster(ability, onUse)
    return function(mob)
        xi.mix.jobSpecial.config(mob, { specials = { { id = ability, hpp = math.randomInt(45, 60), endCode = onUse } } })
    end
end

-- For the two-hour abilities that need a pet
local function withPet(order)
    return function(mob)
        local pet = GetMobByID(mob:getLocalVar(petVar), mob:getInstance())
        if pet and pet:isAlive() then
            order(pet)
        end
    end
end

local function chooseFrom(moves)
    return function()
        return moves[math.randomInt(1, #moves)]
    end
end

-- The cure is for low HP. Before the fight they cast what the game chooses, or else they get stuck on a spell without
-- a target.
local function chooseSpell(spells, cure)
    return function(mob)
        if not mob:isEngaged() then
            return
        end

        if cure and mob:getHPP() <= masterCures then
            return cure
        end

        return spells[math.randomInt(1, #spells)]
    end
end

-----------------------------------
-- The gods of Tu'Lia
-----------------------------------

-- Each is fought where it is on retail. Their spells are two tiers lower, and their breaths are left out, because these
-- take a part of a boss's HP. god.ability is that of their job, used once at around half HP. god.lines are what they
-- say before and after the fight, counted from the text in the IDs.lua of their zone.
local function makeGod(god)
    return
    {
        name  = god.name,
        text  = string.format('Defeat %s', god.name),
        rooms = { 10 },

        enemies =
        {
            {
                zone     = god.zone,
                template = god.name,
                hp       = god.hp,
                damage   = god.damage,
                mixins   = god.ability and { require('scripts/mixins/job_special') } or nil,

                onMobEngage = function(mob)
                    mob:messageText(mob, zones[god.zone].text[god.lines[1]] + god.lines[2])
                end,

                onAdditionalEffect = function(mob, target, damage)
                    local params =
                    {
                        chance         = 100,
                        attackType     = xi.attackType.MAGICAL,
                        magicalElement = god.element,
                        basePower      = math.floor(damage / 2),
                        actorStat      = xi.mod.INT,
                    }

                    return xi.combat.action.executeAddEffectDamage(mob, target, params)
                end,

                onMobSpellChoose    = chooseSpell(god.spells),
                onMobMobskillChoose = chooseFrom(god.moves),

                setup = function(mob)
                    if god.ability then
                        setupMaster(god.ability)(mob)
                    end

                    for _, immunity in ipairs({ xi.immunity.DARK_SLEEP, xi.immunity.LIGHT_SLEEP, xi.immunity.TERROR, xi.immunity.PLAGUE, xi.immunity.SILENCE }) do
                        mob:addImmunity(immunity)
                    end

                    mob:setMobMod(xi.mobMod.ADD_EFFECT, 1)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.NO_SPELL_COST, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 35)
                    pauseSkills(mob)

                    mob:addListener('DEATH', 'ROGUELITE_GOD_LINE', function(fallen)
                        fallen:messageText(fallen, zones[god.zone].text[god.lines[1]] + god.lines[3])
                    end)

                    if god.setup then
                        god.setup(mob)
                    end
                end,
            },
        },
    }
end

-- Hits harder the less HP it has left, as on retail
local function setupGenbu(mob)
    mob:setMod(xi.mod.COUNTER, 10) -- 20 on retail
    mob:addListener('COMBAT_TICK', 'ROGUELITE_GENBU_TICK', function(genbu)
        genbu:setMod(xi.mod.ATTP, math.floor((100 - genbu:getHPP()) / 4))
    end)
end

-----------------------------------
-- The list
-----------------------------------

-- A run draws from these, each at most once. rooms are those it can wait in, without it any with a mini-boss.
-- The enemies of a boss share the HP of the room, hp is the part of each in percent. damage is in percent of what the
-- room gives its enemies. Magic doesn't go by it, so setup can add to MATT, but never set it.
-- Functions other than setup are bound to the zone and the template, so they can't depend on the run.
-- versions replaces enemies: the one of the arena, or else a random one.
-- look replaces the model of the template, and key its name, when several enemies come from one template.
-- givesUp is the HP in percent at which a boss stops the fight. HP comes on top for it.
-- master is the job that a boss teaches, see roguelite_masters.lua. These are drawn on their own, and can wait in any
-- room with a mini-boss. look is that of the template, for the character who stays after the fight.
-- isPet is for those who fight for a master. They don't have to be defeated, and leave with the master.
-- fight is the battlefield of the game that a boss comes from, for the list of !run nextboss.
-- nextForm takes the place of a boss that fell, and attacks at once.
---@type table[]
xi.roguelite.bosses =
{
    makeAvatar('Ifrit',     xi.zone.CLOISTER_OF_FLAMES,  'Ifrit_Prime_TSTBF',     xi.element.FIRE,    xi.mobSkill.INFERNO_1,       xi.mod.FIRE_ABSORB),
    makeAvatar('Shiva',     xi.zone.CLOISTER_OF_FROST,   'Shiva_Prime_TSTBI',     xi.element.ICE,     xi.mobSkill.DIAMOND_DUST_1,  xi.mod.ICE_ABSORB),
    makeAvatar('Garuda',    xi.zone.CLOISTER_OF_GALES,   'Garuda_Prime_TSTBW',    xi.element.WIND,    xi.mobSkill.AERIAL_BLAST_1,  xi.mod.WIND_ABSORB),
    makeAvatar('Titan',     xi.zone.CLOISTER_OF_TREMORS, 'Titan_Prime_TSTBE',     xi.element.EARTH,   xi.mobSkill.EARTHEN_FURY_1,  xi.mod.EARTH_ABSORB),
    makeAvatar('Ramuh',     xi.zone.CLOISTER_OF_STORMS,  'Ramuh_Prime_TSTBL',     xi.element.THUNDER, xi.mobSkill.JUDGMENT_BOLT_1, xi.mod.LTNG_ABSORB),
    makeAvatar('Leviathan', xi.zone.CLOISTER_OF_TIDES,   'Leviathan_Prime_TSTBW', xi.element.WATER,   xi.mobSkill.TIDAL_WAVE_1,    xi.mod.WATER_ABSORB),

    -- He can't be defeated, and stops the fight. enemies depend on the player's job.
    {
        name     = 'Maat',
        fight    = 'Shattering Stars',
        text     = 'Defeat Maat',
        farewell = 'That\'s enough! You\'ve grown strong.',
        givesUp  = givesUpAt,
    },

    {
        name  = 'Dragon',
        text  = 'Defeat the dragon and the ahriman',
        rooms = { 8 },

        versions =
        {
            [xi.zone.HORLAIS_PEAK    ] = makeDragonPair('Dread_Dragon', 'Spotter',  xi.zone.HORLAIS_PEAK,     { xi.immunity.PARALYZE }),
            [xi.zone.BALGAS_DAIS     ] = makeDragonPair('Black_Dragon', 'Searcher', xi.zone.BALGAS_DAIS,      { xi.immunity.PARALYZE, xi.immunity.POISON, xi.immunity.SLOW }),
            [xi.zone.WAUGHROON_SHRINE] = makeDragonPair('Dark_Dragon',  'Seeker',   xi.zone.WAUGHROON_SHRINE, { xi.immunity.GRAVITY, xi.immunity.PARALYZE, xi.immunity.SILENCE }),
        },
    },

    -- BCNM Wings of Fury
    {
        name  = 'Colo-colo',
        fight = 'Wings of Fury',
        text  = 'Defeat Colo-colo and its Furies',
        rooms = { 5 },

        enemies =
        {
            {
                zone     = xi.zone.GHELSBA_OUTPOST,
                template = 'Colo-colo',
                hp       = 50,
                damage   = 40,

                onMobSpellChoose = function()
                    return math.randomInt(1, 2) == 1 and xi.magic.spell.DRAIN or xi.magic.spell.POISONGA
                end,

                setup = function(mob)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 40)
                    mob:addMod(xi.mod.ENH_DRAIN_ASPIR, -40)
                end,
            },
            {
                zone     = xi.zone.GHELSBA_OUTPOST,
                template = 'Furies',
                name     = 'Fury',
                count    = 2,
                hp       = 25,
                damage   = 20,

                onMobSpellChoose = function()
                    return xi.magic.spell.DRAIN
                end,

                setup = function(mob)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 40)
                    mob:addMod(xi.mod.ENH_DRAIN_ASPIR, -40)
                end,
            },
        },
    },

    -- BCNM The Final Bout
    {
        name  = 'The Waughroon Kid',
        fight = 'The Final Bout',
        text  = 'Defeat the Waughroon Kid',
        rooms = { 5 },

        enemies =
        {
            {
                zone     = xi.zone.WAUGHROON_SHRINE,
                template = 'The_Waughroon_Kid',
                name     = 'Waughroon Kid',
                damage   = 110,
                setup    = setupKid,

                onAdditionalEffect = function(mob, target, damage)
                    return xi.mob.onAddEffect(mob, target, damage, xi.mob.ae.WEIGHT, { chance = 20, power = 50, duration = 15 })
                end,
            },
        },
    },

    -- BCNM Creeping Doom
    {
        name  = 'Bitoso',
        fight = 'Creeping Doom',
        text  = 'Defeat Bitoso',
        rooms = { 5, 8 },

        enemies =
        {
            {
                zone     = xi.zone.BALGAS_DAIS,
                template = 'Bitoso',
                damage   = 85,

                onMobSpellChoose = function(mob)
                    if mob:getHPP() > 50 or math.randomInt(1, 3) > 1 then
                        return xi.magic.spell.PARALYGA
                    end

                    return mob:getMainLvl() < cureIIILevel and xi.magic.spell.CURE_II or xi.magic.spell.CURE_III
                end,

                setup = function(mob)
                    mob:addImmunity(xi.immunity.SILENCE)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 25)
                end,
            },
        },
    },

    -- ENM Snoll Tzar. Without Hiemal Storm, which deals a third of its HP to everyone.
    {
        name  = 'Snoll Tzar',
        fight = 'When Hell Freezes Over',
        text  = 'Defeat Snoll Tzar before it explodes',
        rooms = { 8 },

        enemies =
        {
            {
                zone     = xi.zone.BEARCLAW_PINNACLE,
                template = 'Snoll_Tzar',
                damage   = 85,
                setup    = setupTzar,

                -- COLD_WAVE_2 is made for level 65, this one goes by the level
                onMobMobskillChoose = function(mob)
                    if mob:getAnimationSub() == tzarBiggest and math.randomInt(1, 100) <= 75 then
                        return xi.mobSkill.HYPOTHERMAL_COMBUSTION_2
                    end

                    return math.randomInt(1, 2) == 1 and xi.mobSkill.ARCTIC_IMPACT or xi.mobSkill.COLD_WAVE_1
                end,
            },
        },
    },

    -- ENM Holy Cow
    {
        name  = 'Apis',
        fight = 'Holy Cow',
        text  = 'Defeat Apis',
        rooms = { 8 },

        enemies =
        {
            { zone = xi.zone.BEARCLAW_PINNACLE, template = 'Apis', setup = setupApis },
        },
    },

    -- Mission 9-2 of Bastok, only his first half
    {
        name     = 'Zeid',
        text     = 'Defeat Zeid',
        farewell = 'Enough. You know what the darkness is for.',
        givesUp  = givesUpAt,
        master   = xi.job.DRK,
        jobName  = 'Dark Knight',
        look     = 771,

        enemies =
        {
            {
                zone     = xi.zone.THRONE_ROOM,
                template = 'Zeid',
                damage   = 88,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.BLOOD_WEAPON_1),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.POWER_SLASH, xi.mobSkill.FREEZE_BITE, xi.mobSkill.ABYSSAL_DRAIN, xi.mobSkill.ABYSSAL_STRIKE }),
            },
        },
    },

    -- An ally on retail. Invincible would only make a party without mages wait.
    {
        name     = 'Trion',
        text     = 'Defeat Trion',
        farewell = 'Well fought! San d\'Oria could use a knight like you.',
        givesUp  = givesUpAt,
        master   = xi.job.PLD,
        jobName  = 'Paladin',
        look     = 774,

        enemies =
        {
            {
                zone     = xi.zone.STELLAR_FULCRUM,
                template = 'Trion',
                damage   = 200,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.TRION_RED_LOTUS_BLADE, xi.mobSkill.TRION_FLAT_BLADE, xi.mobSkill.TRION_SAVAGE_BLADE, xi.mobSkill.ROYAL_BASH }),
            },
        },
    },

    -- The Warrior's Path, without his bow and his friends
    {
        name     = 'Tenzen',
        text     = 'Defeat Tenzen',
        farewell = 'Splendid! There is no doubt in your blade.',
        givesUp  = givesUpAt,
        master   = xi.job.SAM,
        jobName  = 'Samurai',
        look     = 1182,

        enemies =
        {
            {
                zone     = xi.zone.SEALIONS_DEN,
                template = 'Tenzen',
                damage   = 118,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.MEIKYO_SHISUI_1)(mob) -- Three moves in a row
                    mob:setAnimationSub(4) -- With his sword drawn
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.AMATSU_YUKIARASHI, xi.mobSkill.AMATSU_TSUKIOBORO, xi.mobSkill.AMATSU_HANAIKUSA }),
            },
        },
    },

    -- An ally on retail
    {
        name     = 'Prishe',
        text     = 'Defeat Prishe',
        farewell = 'Not bad! You can really throw a punch.',
        givesUp  = givesUpAt,
        master   = xi.job.MNK,
        jobName  = 'Monk',
        look     = 1207,

        enemies =
        {
            {
                zone     = xi.zone.STELLAR_FULCRUM,
                template = 'Prishe',
                damage   = 145,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.HUNDRED_FISTS_1)(mob)
                    mob:setMobFlags(155) -- Those of the other masters. Hers are of an ally.
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 25)
                end,

                onMobSpellChoose = chooseSpell({ xi.magic.spell.BANISH }, xi.magic.spell.CURE_II),

                -- Without the dropkick, which only takes shields away
                onMobMobskillChoose = chooseFrom({ xi.mobSkill.AURORAL_UPPERCUT_1, xi.mobSkill.COMBO_MAAT, xi.mobSkill.BACKHAND_BLOW_MAAT, xi.mobSkill.HOWLING_FIST_MAAT }),
            },
        },
    },

    -- Without the copies of himself. Mijin Gakure would end the fight.
    {
        name     = 'Gessho',
        text     = 'Defeat Gessho',
        farewell = 'You are quick. I have seen enough.',
        givesUp  = givesUpAt,
        master   = xi.job.NIN,
        jobName  = 'Ninja',
        look     = 1083,

        enemies =
        {
            { zone = xi.zone.TALACCA_COVE, template = 'Gessho', damage = 150 },
        },
    },

    -- An ally on retail
    {
        name     = 'Volker',
        text     = 'Defeat Volker',
        farewell = 'Well done! Bastok could use fighters like you.',
        givesUp  = givesUpAt,
        master   = xi.job.WAR,
        jobName  = 'Warrior',
        look     = 773,

        enemies =
        {
            {
                zone     = xi.zone.STELLAR_FULCRUM,
                template = 'Volker',
                damage   = 112,
                hp       = 108,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.MIGHTY_STRIKES_1),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.VOLKER_RED_LOTUS_BLADE, xi.mobSkill.VOLKER_SPIRITS_WITHIN, xi.mobSkill.VOLKER_VORPAL_BLADE, xi.mobSkill.BERSERK_VOLKER }),
            },
        },
    },

    -- Never fought on retail, so she is Maat with another look, like the next three. Benediction would start the fight over.
    {
        name     = 'Kupipi',
        text     = 'Defeat Kupipi',
        farewell = 'Kupipi yields! Do take good care of your friends.',
        givesUp  = givesUpAt,
        master   = xi.job.WHM,
        jobName  = 'White Mage',
        look     = 3002,

        enemies =
        {
            {
                zone     = xi.zone.BALGAS_DAIS,
                template = 'Maat_whm',
                key      = 'Kupipi',
                name     = 'Kupipi',
                look     = 3002,
                damage   = 100,

                setup = function(mob)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 20)
                end,

                onMobSpellChoose = chooseSpell({ xi.magic.spell.BANISH, xi.magic.spell.BANISHGA, xi.magic.spell.PARALYZE, xi.magic.spell.SLOW }, xi.magic.spell.CURE_II),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.SHINING_STRIKE_1, xi.mobSkill.SERAPH_STRIKE_1, xi.mobSkill.BRAINSHAKER_1 }),
            },
        },
    },

    {
        name     = 'Shantotto',
        text     = 'Defeat Shantotto',
        farewell = 'Ohohoho! You may borrow my art, so do play your part.',
        givesUp  = givesUpAt,
        master   = xi.job.BLM,
        jobName  = 'Black Mage',
        look     = 3000,

        enemies =
        {
            {
                zone     = xi.zone.HORLAIS_PEAK,
                template = 'Maat_blm',
                key      = 'Shantotto',
                name     = 'Shantotto',
                look     = 3000,
                damage   = 100,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.MANAFONT_1)(mob)
                    mob:addMod(xi.mod.MATT, -20)
                    mob:addImmunity(xi.immunity.SILENCE)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 20)
                end,

                onMobSpellChoose = chooseSpell({ xi.magic.spell.FIRE, xi.magic.spell.BLIZZARD, xi.magic.spell.THUNDER, xi.magic.spell.STONEGA, xi.magic.spell.WATERGA }),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.EARTH_CRUSHER, xi.mobSkill.SHELL_CRUSHER, xi.mobSkill.FULL_SWING }),
            },
        },
    },

    {
        name     = 'Nanaa Mihgo',
        text     = 'Defeat Nanaa Mihgo',
        farewell = 'Fine, you win! Hands off my purse, though.',
        givesUp  = givesUpAt,
        master   = xi.job.THF,
        jobName  = 'Thief',
        look     = 3005,

        enemies =
        {
            {
                zone     = xi.zone.WAUGHROON_SHRINE,
                template = 'Maat_thf',
                key      = 'Nanaa_Mihgo',
                name     = 'Nanaa Mihgo',
                look     = 3005,
                damage   = 155,
                hp       = 115,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.PERFECT_DODGE_1),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.WASP_STING_1, xi.mobSkill.DANCING_EDGE, xi.mobSkill.KING_COBRA_CLAMP }),
            },
        },
    },

    {
        name     = 'Semih Lafihna',
        text     = 'Defeat Semih Lafihna',
        farewell = 'Your aim is true. The Sibyl was right about you.',
        givesUp  = givesUpAt,
        master   = xi.job.RNG,
        jobName  = 'Ranger',
        look     = 3044,

        enemies =
        {
            {
                zone     = xi.zone.HORLAIS_PEAK,
                template = 'Maat_rng',
                key      = 'Semih_Lafihna',
                name     = 'Semih Lafihna',
                look     = 3044,
                damage   = 170,
                hp       = 115,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.EES_MAAT)(mob) -- The usual one hits twice as hard
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.SIDEWINDER, xi.mobSkill.ARCHING_ARROW_3488, xi.mobSkill.STELLAR_ARROW, xi.mobSkill.LUX_ARROW }),
            },
        },
    },

    -- Of the Campaign battles, where he is an ally. So is the next one.
    {
        name     = 'Rainemard',
        text     = 'Defeat Rainemard',
        farewell = 'A fine duel. My blade has nothing left to teach you.',
        givesUp  = givesUpAt,
        master   = xi.job.RDM,
        jobName  = 'Red Mage',
        look     = '0x0100090348104820483048404850166100700000',

        enemies =
        {
            {
                zone     = xi.zone.BASTOK_MARKETS_S,
                template = 'Rainemard',
                damage   = 105,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.CHAINSPELL_1)(mob)
                    mob:setAllegiance(xi.allegiance.MOB)
                    mob:setMobMod(xi.mobMod.SKILL_LIST, xi.mobSkillList.RAUBAHN) -- Without any list he wouldn't choose a move
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 20)
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.BURNING_BLADE_1, xi.mobSkill.RED_LOTUS_BLADE_1, xi.mobSkill.VORPAL_BLADE_1 }),
            },
        },
    },

    {
        name     = 'Lewenhart',
        text     = 'Defeat Lewenhart',
        farewell = 'Bravo! That deserves a song of its own.',
        givesUp  = givesUpAt,
        master   = xi.job.BRD,
        jobName  = 'Bard',
        look     = '0x01000D0100100B20063003400850A46000700080',

        enemies =
        {
            {
                zone     = xi.zone.BASTOK_MARKETS_S,
                template = 'Lewenhart',
                damage   = 150,
                hp       = 115,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.SOUL_VOICE_1)(mob)
                    mob:setAllegiance(xi.allegiance.MOB)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.SHINING_STRIKE_1, xi.mobSkill.SERAPH_STRIKE_1, xi.mobSkill.BRAINSHAKER_1, xi.mobSkill.TRUE_STRIKE_1 }),
            },
        },
    },

    -- The Beast Within, with the blue magic of low levels
    {
        name     = 'Raubahn',
        text     = 'Defeat Raubahn',
        farewell = 'Your soul is strong. Take care that no beast devours it.',
        givesUp  = givesUpAt,
        master   = xi.job.BLU,
        jobName  = 'Blue Mage',
        look     = '0x0500710500000000000000000000000000000000',

        enemies =
        {
            {
                zone     = xi.zone.JADE_SEPULCHER,
                template = 'Raubahn',
                damage   = 100,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.AZURE_LORE_RAUBAHN)(mob)
                    mob:addImmunity(xi.immunity.SILENCE)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 18)
                end,

                onMobSpellChoose = chooseSpell({
                    xi.magic.spell.POWER_ATTACK,
                    xi.magic.spell.SANDSPIN,
                    xi.magic.spell.QUEASYSHROOM,
                    xi.magic.spell.HEAD_BUTT,
                    xi.magic.spell.FEATHER_STORM,
                    xi.magic.spell.BATTLE_DANCE,
                }, xi.magic.spell.POLLEN),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.FAST_BLADE_1, xi.mobSkill.RED_LOTUS_BLADE_1, xi.mobSkill.FLAT_BLADE_1, xi.mobSkill.SERAPH_BLADE_1, xi.mobSkill.SPIRITS_WITHIN_1 }),
            },
        },
    },

    -- Breaking the Bonds of Fate, without his rolls
    {
        name     = 'Qultada',
        text     = 'Defeat Qultada',
        farewell = 'Ha! Lady Luck was on your side today.',
        givesUp  = givesUpAt,
        master   = xi.job.COR,
        jobName  = 'Corsair',
        look     = '0x0500720500000000000000000000000000000000',

        enemies =
        {
            {
                zone     = xi.zone.TALACCA_COVE,
                template = 'Qultada',
                damage   = 145,
                hp       = 115,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.WILD_CARD), -- Fills his TP. The one of his own does nothing.

                onMobMobskillChoose = chooseFrom({
                    xi.mobSkill.BURNING_BLADE_1,
                    xi.mobSkill.SAVAGE_BLADE_1,
                    xi.mobSkill.SNIPER_SHOT_1,
                    xi.mobSkill.DETONATOR_1,
                    xi.mobSkill.FIRE_SHOT,
                    xi.mobSkill.ICE_SHOT,
                    xi.mobSkill.THUNDER_SHOT,
                }),
            },
        },
    },

    -- An ally on retail. The server doesn't have her own moves yet, only how they look.
    {
        name     = 'Lilisette',
        text     = 'Defeat Lilisette',
        farewell = 'You dance well! Shall we do it again some time?',
        givesUp  = givesUpAt,
        master   = xi.job.DNC,
        jobName  = 'Dancer',
        look     = 2191,

        enemies =
        {
            {
                zone     = xi.zone.RUHOTZ_SILVERMINES,
                template = 'Lilisette',
                damage   = 140,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    xi.mix.jobSpecial.config(mob,
                    {
                        specials =
                        {
                            {
                                id      = xi.mobSkill.VIVIFYING_WALTZ,
                                hpp     = 50,
                                endCode = function(dancer)
                                    dancer:addHP(dancer:getMaxHP() * 0.15)
                                end,
                            },
                        },
                    })
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.WASP_STING_1, xi.mobSkill.GUST_SLASH, xi.mobSkill.CYCLONE, xi.mobSkill.DANCING_EDGE }),
            },
        },
    },

    -- Of the chocobo stables in Upper Jeuno, and never fought on retail
    {
        name     = 'Brutus',
        text     = 'Defeat Brutus',
        farewell = 'Ha! The beasts like you, and so do I.',
        givesUp  = givesUpAt,
        master   = xi.job.BST,
        jobName  = 'Beastmaster',
        look     = 100,

        enemies =
        {
            {
                zone     = xi.zone.WAUGHROON_SHRINE,
                template = 'Maat_bst',
                key      = 'Brutus',
                name     = 'Brutus',
                look     = 100,
                damage   = 145,
                hp       = 100,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.FAMILIAR_1, withPet(function(pet)
                    pet:addHP(pet:getMaxHP() * 0.5)
                end)),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.RAGING_AXE, xi.mobSkill.SMASH_AXE, xi.mobSkill.GALE_AXE, xi.mobSkill.AVALANCHE_AXE }),
            },
            {
                zone     = xi.zone.BONEYARD_GULLY,
                template = 'Shikaree_Xs_Rabbit',
                key      = 'Brutus_Pet',
                name     = 'Hare Familiar',
                isPet    = true,
                damage   = 70,
                hp       = 35,
            },
        },
    },

    -- Requiem of Sin, without her sisters
    {
        name     = 'Shikaree Z',
        text     = 'Defeat Shikaree Z',
        farewell = 'You hunt well. Mithra honor their word.',
        givesUp  = givesUpAt,
        master   = xi.job.DRG,
        jobName  = 'Dragoon',
        look     = '0x0500690100000000000000000000000000000000',

        enemies =
        {
            {
                zone     = xi.zone.BONEYARD_GULLY,
                template = 'Shikaree_Z',
                damage   = 100,
                hp       = 80,
                mixins   = { require('scripts/mixins/job_special') },

                -- Her wyvern is there already, so she jumps in place of calling it
                setup = function(mob)
                    xi.mix.jobSpecial.config(mob, { specials = { { id = xi.mobSkill.JUMP_1, hpp = 95, cooldown = 45 } } })
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.DOUBLE_THRUST, xi.mobSkill.THUNDER_THRUST, xi.mobSkill.LEG_SWEEP, xi.mobSkill.PENTA_THRUST }),
            },
            {
                zone     = xi.zone.BONEYARD_GULLY,
                template = 'Shikaree_Zs_Wyvern',
                name     = 'Wyvern',
                isPet    = true,
                damage   = 70,
                hp       = 35,
            },
        },
    },

    -- Never fought on retail
    {
        name     = 'Karaha-Baruha',
        text     = 'Defeat Karaha-Baruha',
        farewell = 'The star sprites will guide you, as they have guided me.',
        givesUp  = givesUpAt,
        master   = xi.job.SMN,
        jobName  = 'Summoner',
        look     = 3040,

        enemies =
        {
            {
                zone     = xi.zone.BALGAS_DAIS,
                template = 'Maat_smn',
                key      = 'Karaha_Baruha',
                name     = 'Karaha-Baruha',
                look     = 3040,
                damage   = 150,
                hp       = 105,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.ASTRAL_FLOW_MAAT, withPet(function(pet)
                        pet:useMobAbility(xi.mobSkill.SEARING_LIGHT_1)
                    end))(mob)

                    mob:setSpellList(xi.mobSpellList.BEASTMEN_WHM)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 25)
                end,

                onMobSpellChoose    = chooseSpell({ xi.magic.spell.DIA, xi.magic.spell.SLOW, xi.magic.spell.PARALYZE }, xi.magic.spell.CURE_II),
                onMobMobskillChoose = chooseFrom({ xi.mobSkill.HEAVY_SWING, xi.mobSkill.ROCK_CRUSHER, xi.mobSkill.STARBURST }),
            },
            {
                zone     = xi.zone.BALGAS_DAIS,
                template = 'Maats_Avatar',
                key      = 'Karaha_Baruha_Pet',
                name     = 'Carbuncle',
                isPet    = true,
                damage   = 70,
                hp       = 35,

                -- Searing Light is made for higher levels
                setup = function(mob)
                    mob:addMod(xi.mod.MATT, -35)
                end,

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.POISON_NAILS, xi.mobSkill.METEORITE }),
            },
        },
    },

    -- Puppetmaster Blues, without maneuvers
    {
        name     = 'Shamarhaan',
        text     = 'Defeat Shamarhaan',
        farewell = 'Magnificent! Even Valkeng could learn from you.',
        givesUp  = givesUpAt,
        master   = xi.job.PUP,
        jobName  = 'Puppetmaster',
        look     = '0x0500730500000000000000000000000000000000',

        enemies =
        {
            {
                zone     = xi.zone.NAVUKGO_EXECUTION_CHAMBER,
                template = 'Shamarhaan',
                damage   = 125,
                hp       = 100,
                mixins   = { require('scripts/mixins/job_special') },
                setup    = setupMaster(xi.mobSkill.OVERDRIVE_SHAMARHAAN, withPet(function(pet)
                    pet:addMod(xi.mod.HASTE_ABILITY, 2500)
                end)),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.COMBO_1, xi.mobSkill.SHOULDER_TACKLE_1, xi.mobSkill.ONE_INCH_PUNCH_1, xi.mobSkill.BACKHAND_BLOW_1 }),
            },
            {
                zone     = xi.zone.NAVUKGO_EXECUTION_CHAMBER,
                template = 'Valkeng',
                isPet    = true,
                damage   = 70,
                hp       = 35,

                setup = function(mob)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 23)
                end,

                onMobSpellChoose    = chooseSpell({ xi.magic.spell.BLIND, xi.magic.spell.DIA, xi.magic.spell.PARALYZE, xi.magic.spell.SLOW, xi.magic.spell.WATER }),
                onMobMobskillChoose = chooseFrom({ xi.mobSkill.SLAPSTICK_AUTOMATON }),
            },
        },
    },

    -- Never fought on retail
    {
        name     = 'Adelheid',
        text     = 'Defeat Adelheid',
        farewell = 'Excellent marks! I shall write that down at once.',
        givesUp  = givesUpAt,
        master   = xi.job.SCH,
        jobName  = 'Scholar',
        look     = '0x01000002D610D620D630D640D650676100700080',

        enemies =
        {
            {
                zone     = xi.zone.BASTOK_MARKETS_S,
                template = 'Adelheid',
                damage   = 100,
                mixins   = { require('scripts/mixins/job_special') },

                setup = function(mob)
                    setupMaster(xi.mobSkill.TABULA_RASA, function(scholar)
                        scholar:setMobMod(xi.mobMod.MAGIC_COOL, 10)
                    end)(mob)

                    mob:setMobFlags(155) -- Those of the other masters
                    mob:setSpellList(xi.mobSpellList.BEASTMEN_BLM)
                    mob:setMobMod(xi.mobMod.NO_STANDBACK, 1)
                    mob:setMobMod(xi.mobMod.MAGIC_COOL, 18)
                end,

                onMobSpellChoose = chooseSpell({
                    xi.magic.spell.STONE,
                    xi.magic.spell.WATER,
                    xi.magic.spell.AERO,
                    xi.magic.spell.FIRE,
                    xi.magic.spell.BLIZZARD,
                    xi.magic.spell.THUNDER,
                }, xi.magic.spell.CURE_II),

                onMobMobskillChoose = chooseFrom({ xi.mobSkill.SHINING_STRIKE_1, xi.mobSkill.SERAPH_STRIKE_1, xi.mobSkill.BRAINSHAKER_1 }),
            },
        },
    },

    -- Mission 5-2, with weaker spells
    {
        name  = 'Shadow Lord',
        text  = 'Defeat the Shadow Lord',
        rooms = { 10 },

        enemies =
        {
            {
                zone     = xi.zone.THRONE_ROOM,
                template = 'Shadow_Lord_1',
                name     = 'Shadow Lord',
                setup    = setupLord,

                onMobMobskillChoose = function(mob)
                    local roll = math.randomInt(1, 100)
                    if roll <= 25 then
                        return xi.mobSkill.KICK_BACK
                    elseif roll <= 60 then
                        return xi.mobSkill.UMBRA_SMASH
                    elseif roll <= 85 then
                        return xi.mobSkill.GIGA_SLASH
                    end

                    return xi.mobSkill.DARK_NOVA
                end,

                onMobSpellChoose = function(mob, target)
                    local spells =
                    {
                        { xi.magic.spell.AEROGA,     target, false, xi.action.type.DAMAGE_TARGET,        nil,                  0, 100 },
                        { xi.magic.spell.BLIZZAGA,   target, false, xi.action.type.DAMAGE_TARGET,        nil,                  0, 100 },
                        { xi.magic.spell.FIRAGA,     target, false, xi.action.type.DAMAGE_TARGET,        nil,                  0, 100 },
                        { xi.magic.spell.STONEGA,    target, false, xi.action.type.DAMAGE_TARGET,        nil,                  0, 100 },
                        { xi.magic.spell.WATERGA,    target, false, xi.action.type.DAMAGE_TARGET,        nil,                  0, 100 },
                        { xi.magic.spell.DRAIN,      target, false, xi.action.type.DRAIN_HP,             nil,                  0, 100 },
                        { xi.magic.spell.BLIND,      target, false, xi.action.type.ENFEEBLING_TARGET,    xi.effect.BLINDNESS,  0, 100 },
                        { xi.magic.spell.DROWN,      target, false, xi.action.type.ENFEEBLING_TARGET,    xi.effect.DROWN,      0, 100 },
                        { xi.magic.spell.FROST,      target, false, xi.action.type.ENFEEBLING_TARGET,    xi.effect.FROST,      0, 100 },
                        { xi.magic.spell.RASP,       target, false, xi.action.type.ENFEEBLING_TARGET,    xi.effect.RASP,       0, 100 },
                        { xi.magic.spell.ICE_SPIKES, mob,    false, xi.action.type.ENHANCING_FORCE_SELF, xi.effect.ICE_SPIKES, 0, 100 },
                    }

                    return xi.combat.behavior.chooseAction(mob, target, nil, spells)
                end,
            },
        },

        nextForm =
        {
            text    = 'Defeat the Shadow Lord\'s last form',
            message = 'The Shadow Lord rises again!',
            isForm  = true,

            enemies =
            {
                { zone = xi.zone.THRONE_ROOM, template = 'Shadow_Lord_2', name = 'Shadow Lord', hp = 28, setup = setupLastLord },
            },
        },
    },

    makeGod({
        name    = 'Genbu',
        zone    = xi.zone.RUAUN_GARDENS,
        damage  = 75,
        hp      = 85,
        element = xi.element.WATER,
        lines   = { 'SKY_GOD_OFFSET', 5, 6 },
        ability = xi.mobSkill.INVINCIBLE_1,
        setup   = setupGenbu,
        spells  = { xi.magic.spell.WATER_II, xi.magic.spell.WATERGA, xi.magic.spell.POISONGA, xi.magic.spell.DROWN },
        moves   = { xi.mobSkill.HEAD_BUTT_TURTLE_1, xi.mobSkill.TORTOISE_STOMP_1, xi.mobSkill.HARDEN_SHELL_1 },
    }),

    makeGod({
        name    = 'Suzaku',
        zone    = xi.zone.RUAUN_GARDENS,
        damage  = 110,
        hp      = 105,
        element = xi.element.FIRE,
        lines   = { 'SKY_GOD_OFFSET', 7, 8 },
        ability = xi.mobSkill.CHAINSPELL_1,
        spells  = { xi.magic.spell.FIRE_II, xi.magic.spell.FIRAGA, xi.magic.spell.BURN },
        moves   = { xi.mobSkill.BLIND_VORTEX, xi.mobSkill.GIGA_SCREAM, xi.mobSkill.DREAD_DIVE, xi.mobSkill.FEATHER_BARRIER, xi.mobSkill.STORMWIND_403 },
    }),

    -- Without Wind Wall, which weapons of low levels can't get through
    makeGod({
        name    = 'Seiryu',
        zone    = xi.zone.RUAUN_GARDENS,
        damage  = 110,
        hp      = 105,
        element = xi.element.WIND,
        lines   = { 'SKY_GOD_OFFSET', 9, 10 },
        ability = xi.mobSkill.HUNDRED_FISTS_1,
        spells  = { xi.magic.spell.AERO_II, xi.magic.spell.AEROGA, xi.magic.spell.GRAVITY, xi.magic.spell.CHOKE },
        moves   = { xi.mobSkill.DISPELLING_WIND, xi.mobSkill.DEADLY_DRIVE, xi.mobSkill.FANG_RUSH, xi.mobSkill.TAIL_CRUSH },
    }),

    makeGod({
        name    = 'Byakko',
        zone    = xi.zone.RUAUN_GARDENS,
        damage  = 115,
        hp      = 110,
        element = xi.element.LIGHT,
        lines   = { 'SKY_GOD_OFFSET', 11, 12 },
        ability = xi.mobSkill.PERFECT_DODGE_1,
        spells  = { xi.magic.spell.BANISH_II, xi.magic.spell.BANISHGA, xi.magic.spell.DIA_II, xi.magic.spell.DIAGA },
        moves   = { xi.mobSkill.ROAR_1, xi.mobSkill.RAZOR_FANG_1, xi.mobSkill.CLAW_CYCLONE_1 },

        setup = function(mob)
            mob:setMod(xi.mod.TRIPLE_ATTACK, 25) -- 45 on retail
        end,
    }),

    -- Without the other gods, whom he calls on retail
    makeGod({
        name    = 'Kirin',
        zone    = xi.zone.THE_SHRINE_OF_RUAVITAU,
        damage  = 340,
        hp      = 130,
        element = xi.element.EARTH,
        lines   = { 'KIRIN_OFFSET', 0, 1 },
        spells  = { xi.magic.spell.STONE_II, xi.magic.spell.STONEGA, xi.magic.spell.RASP, xi.magic.spell.SLEEPGA },
        moves   = { xi.mobSkill.DEADLY_HOLD_1, xi.mobSkill.TAIL_SWING_1, xi.mobSkill.TAIL_SMASH_1, xi.mobSkill.GREAT_SANDSTORM_1, xi.mobSkill.GREAT_WHIRLWIND_1 },
    }),
}

-----------------------------------
-- For the run
-----------------------------------

-- The bosses that can wait in a room, as numbers of the list, without those in taken
---@param room integer
---@param taken table<integer, boolean>
---@return integer[]
xi.roguelite.listBosses = function(room, taken)
    local isLast  = xi.roguelite.rooms[room].type == roomType.BOSS
    local numbers = {}
    for number, boss in ipairs(xi.roguelite.bosses) do
        if
            not taken[number] and
            not boss.master and
            (boss.rooms and utils.contains(room, boss.rooms) or not boss.rooms and not isLast)
        then
            table.insert(numbers, number)
        end
    end

    return numbers
end

-- Without Asuran Fists, which is for those who take too long
local maatPunches =
{
    xi.mobSkill.COMBO_MAAT,
    xi.mobSkill.TACKLE_MAAT,
    xi.mobSkill.ONE_ILM_PUNCH_MAAT,
    xi.mobSkill.BACKHAND_BLOW_MAAT,
    xi.mobSkill.SPINNING_ATTACK_MAAT,
    xi.mobSkill.HOWLING_FIST_MAAT,
    xi.mobSkill.DRAGON_KICK_MAAT,
}

-- Maat takes the job of the player. Where he has no version of it, he fights like the master of the job, with the same pet.
local function getMaat(player)
    local job     = player:getMainJob()
    local maat    = xi.roguelite.maats[job]
    local enemies = {}
    if maat.template then
        enemies[1] =
        {
            zone     = maat.zone,
            template = maat.template,
            mixins   = maat.ability and { require('scripts/mixins/job_special') } or nil,
            setup    = maat.ability and setupMaster(maat.ability) or nil,
        }
    else
        for _, boss in ipairs(xi.roguelite.bosses) do
            if boss.master == job then
                enemies    = { unpack(boss.enemies) }
                enemies[1] = {}
                for key, value in pairs(boss.enemies[1]) do
                    enemies[1][key] = value
                end
            end
        end
    end

    local kind  = enemies[1]
    kind.key    = string.format('Maat_%d', job) -- Each has functions of his own
    kind.name   = 'Maat'
    kind.look   = maatLook
    kind.damage = maat.damage or 205
    kind.hp     = 125

    kind.onMobMobskillChoose = function()
        local moves = maat.moves and math.randomInt(1, 100) <= moveChance and maat.moves or maatPunches
        return moves[math.randomInt(1, #moves)]
    end

    return enemies
end

-- Every single enemy of a boss, in the arena of this zone
---@param player CBaseEntity
---@param boss table
---@param zoneId xi.zone
---@return table[]
xi.roguelite.listBossEnemies = function(player, boss, zoneId)
    if boss.name == 'Maat' then
        return getMaat(player)
    end

    local kinds = boss.enemies
    if boss.versions then
        local others = {}
        for _, version in pairs(boss.versions) do
            table.insert(others, version)
        end

        kinds = boss.versions[zoneId] or others[math.randomInt(1, #others)]
    end

    local enemies = {}
    for _, kind in ipairs(kinds) do
        for _ = 1, kind.count or 1 do
            table.insert(enemies, kind)
        end
    end

    return enemies
end

-- What a boss gets once it stands in the arena
---@param mob CBaseEntity
---@param boss table
---@param kind table Of listBossEnemies
---@param hp number Of the whole boss
xi.roguelite.prepareBoss = function(mob, boss, kind, hp)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, math.floor(mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER) * (kind.damage or 100) / 100))
    mob:setMaxHP(math.floor(hp * (kind.hp or 100) / 100 / (1 - (not kind.isPet and boss.givesUp or 0) / 100)))
    mob:setHP(mob:getMaxHP())

    if kind.setup then
        kind.setup(mob)
    end

    if boss.givesUp and not kind.isPet then
        mob:setUnkillable(true)
    end

    if not boss.element then
        limitEffects(mob)
    end
end

-- Without any enmity against each of them, a boss would go back to waiting once its only target falls
---@param mob CBaseEntity
---@param target CBaseEntity
xi.roguelite.sendBoss = function(mob, target)
    for _, member in ipairs(target:getPartyWithTrusts()) do
        mob:addEnmity(member, 1, 0)
    end

    mob:updateClaim(target)
    mob:updateEnmity(target)
end

-- Their two-hour abilities need to know the pet
---@param master CBaseEntity
---@param pet CBaseEntity
xi.roguelite.givePet = function(master, pet)
    master:setLocalVar(petVar, pet:getID())
end

-- Whoever attacks one of them has to fight all, until the whole party is down
---@param mobs CBaseEntity[]
xi.roguelite.linkBosses = function(mobs)
    local ids = {}
    for _, mob in ipairs(mobs) do
        table.insert(ids, mob:getID())
    end

    local function callOthers(caller)
        local target = caller:getTarget()
        if not target then
            return
        end

        for _, id in ipairs(ids) do
            local other = GetMobByID(id, caller:getInstance())
            if other and other:isAlive() and not other:isEngaged() then
                xi.roguelite.sendBoss(other, target)
            end
        end
    end

    for _, mob in ipairs(mobs) do
        mob:addListener('COMBAT_TICK', 'ROGUELITE_LINK', callOthers)
    end
end
