-----------------------------------
-- What companions do with pets, rolls, blue magic and arts, which is too involved for gambits
-- The companion controller calls act every two seconds, in fights and while it stands by, and
-- xi.companion.tactics.set calls learn whenever jobs, levels or weapons change.
-----------------------------------
require('scripts/globals/job_utils/corsair')
require('scripts/globals/job_utils/summoner')
require('scripts/globals/companion_orders')
require('scripts/globals/companion_roles')
-----------------------------------
xi = xi or {}
xi.companion = xi.companion or {}
xi.companion.jobs = xi.companion.jobs or {}

local retryDelay = 3 -- Calls of act before a refused action is tried again

-----------------------------------
-- Data
-----------------------------------

-- The best first
local blueCures =
{
    { level = 58, spell = xi.magic.spell.MAGIC_FRUIT    },
    { level = 30, spell = xi.magic.spell.WILD_CARROT    },
    { level = 16, spell = xi.magic.spell.HEALING_BREEZE }, -- Around the caster
    { level =  1, spell = xi.magic.spell.POLLEN         }, -- Only the caster
}

local blueBuffs =
{
    { spell = xi.magic.spell.REFUELING, effect = xi.effect.HASTE         },
    { spell = xi.magic.spell.COCOON,    effect = xi.effect.DEFENSE_BOOST },
}

local blueAttacks =
{
    xi.magic.spell.DISSEVERMENT,
    xi.magic.spell.HYSTERIC_BARRAGE,
    xi.magic.spell.FRENETIC_RIP,
    xi.magic.spell.DEATH_SCISSORS,
    xi.magic.spell.SICKLE_SLASH,
    xi.magic.spell.MANDIBULAR_BITE,
    xi.magic.spell.UPPERCUT,
    xi.magic.spell.SMITE_OF_RAGE,
    xi.magic.spell.SCREWDRIVER,
    xi.magic.spell.BLUDGEON,
    xi.magic.spell.HELLDIVE,
    xi.magic.spell.HEAD_BUTT,
    xi.magic.spell.SPROUT_SMACK,
    xi.magic.spell.POWER_ATTACK,
    xi.magic.spell.FOOT_KICK,
}

-- What the pet of each jug does with Ready. Sleep is left out, because the party would wake the enemy at once.
local readyMoves =
{
    [xi.petId.HARE_FAMILIAR   ] = { xi.jobAbility.FOOT_KICK, xi.jobAbility.WHIRL_CLAWS },
    [xi.petId.KEENEARED_STEFFI] = { xi.jobAbility.FOOT_KICK, xi.jobAbility.WHIRL_CLAWS },
    [xi.petId.SHEEP_FAMILIAR  ] = { xi.jobAbility.LAMB_CHOP, xi.jobAbility.SHEEP_CHARGE },
    [xi.petId.LULLABY_MELODIA ] = { xi.jobAbility.LAMB_CHOP, xi.jobAbility.SHEEP_CHARGE },
    [xi.petId.FLOWERPOT_BILL  ] = { xi.jobAbility.HEAD_BUTT, xi.jobAbility.LEAF_DAGGER },
    [xi.petId.HOMUNCULUS      ] = { xi.jobAbility.HEAD_BUTT, xi.jobAbility.LEAF_DAGGER },
    [xi.petId.FLOWERPOT_BEN   ] = { xi.jobAbility.HEAD_BUTT, xi.jobAbility.LEAF_DAGGER },
    [xi.petId.FUNGUAR_FAMILIAR] = { xi.jobAbility.QUEASYSHROOM, xi.jobAbility.FROGKICK },
    [xi.petId.CRAB_FAMILIAR   ] = { xi.jobAbility.BIG_SCISSORS },
    [xi.petId.COURIER_CARRIE  ] = { xi.jobAbility.BIG_SCISSORS },
    [xi.petId.TIGER_FAMILIAR  ] = { xi.jobAbility.RAZOR_FANG, xi.jobAbility.CLAW_CYCLONE },
    [xi.petId.SABER_SIRAVARDE ] = { xi.jobAbility.RAZOR_FANG, xi.jobAbility.CLAW_CYCLONE },
    [xi.petId.FLYTRAP_FAMILIAR] = { xi.jobAbility.GLOEOSUCCUS, xi.jobAbility.PALSY_POLLEN },
    [xi.petId.VORACIOUS_AUDREY] = { xi.jobAbility.GLOEOSUCCUS, xi.jobAbility.PALSY_POLLEN },
    [xi.petId.EFT_FAMILIAR    ] = { xi.jobAbility.NIMBLE_SNAP, xi.jobAbility.CYCLOTAIL },
    [xi.petId.AMBUSHER_ALLIE  ] = { xi.jobAbility.NIMBLE_SNAP, xi.jobAbility.CYCLOTAIL },
    [xi.petId.LIZARD_FAMILIAR ] = { xi.jobAbility.BRAIN_CRUSH, xi.jobAbility.TAIL_BLOW },
    [xi.petId.COLDBLOOD_COMO  ] = { xi.jobAbility.BRAIN_CRUSH, xi.jobAbility.TAIL_BLOW },
    [xi.petId.MAYFLY_FAMILIAR ] = { xi.jobAbility.CURSED_SPHERE, xi.jobAbility.VENOM },
    [xi.petId.SHELLBUSTER_OROB] = { xi.jobAbility.CURSED_SPHERE, xi.jobAbility.VENOM },
    [xi.petId.BEETLE_FAMILIAR ] = { xi.jobAbility.POWER_ATTACK, xi.jobAbility.RHINO_ATTACK },
    [xi.petId.PANZER_GALAHAD  ] = { xi.jobAbility.POWER_ATTACK, xi.jobAbility.RHINO_ATTACK },
    [xi.petId.ANTLION_FAMILIAR] = { xi.jobAbility.MANDIBULAR_BITE },
    [xi.petId.CHOPSUEY_CHUCKY ] = { xi.jobAbility.MANDIBULAR_BITE },
    [xi.petId.MITE_FAMILIAR   ] = { xi.jobAbility.DOUBLE_CLAW, xi.jobAbility.SPINNING_TOP },
    [xi.petId.LIFEDRINKER_LARS] = { xi.jobAbility.DOUBLE_CLAW, xi.jobAbility.SPINNING_TOP },
    [xi.petId.AMIGO_SABOTENDER] = { xi.jobAbility.NEEDLESHOT },
}

-- Flow: with Astral Flow. Rage: by level, the best first. Ward: what helps the whole party, with the effect it leaves.
local avatars =
{
    {
        spell   = xi.magic.spell.GARUDA,
        petId   = xi.petId.GARUDA,
        flow    = xi.jobAbility.AERIAL_BLAST,
        resist  = xi.mod.WIND_RES_RANK,
        rage    = { xi.jobAbility.PREDATOR_CLAWS, xi.jobAbility.AERO_IV, xi.jobAbility.AERO_II, xi.jobAbility.CLAW },
        cure    = xi.jobAbility.WHISPERING_WIND,
        cureAll = true,
        ward    =
        {
            { ability = xi.jobAbility.HASTEGA,      effect = xi.effect.HASTE },
            { ability = xi.jobAbility.AERIAL_ARMOR, effect = xi.effect.BLINK },
        },
    },
    {
        spell  = xi.magic.spell.IFRIT,
        petId  = xi.petId.IFRIT,
        flow   = xi.jobAbility.INFERNO,
        resist = xi.mod.FIRE_RES_RANK,
        rage   = { xi.jobAbility.FLAMING_CRUSH, xi.jobAbility.FIRE_IV, xi.jobAbility.DOUBLE_PUNCH, xi.jobAbility.BURNING_STRIKE, xi.jobAbility.FIRE_II, xi.jobAbility.PUNCH },
        ward   = { { ability = xi.jobAbility.CRIMSON_HOWL, effect = xi.effect.WARCRY } },
    },
    {
        spell  = xi.magic.spell.SHIVA,
        petId  = xi.petId.SHIVA,
        flow   = xi.jobAbility.DIAMOND_DUST,
        resist = xi.mod.ICE_RES_RANK,
        rage   = { xi.jobAbility.RUSH, xi.jobAbility.BLIZZARD_IV, xi.jobAbility.DOUBLE_SLAP, xi.jobAbility.BLIZZARD_II, xi.jobAbility.AXE_KICK },
        ward   = { { ability = xi.jobAbility.FROST_ARMOR, effect = xi.effect.ICE_SPIKES } },
    },
    {
        spell  = xi.magic.spell.RAMUH,
        petId  = xi.petId.RAMUH,
        flow   = xi.jobAbility.JUDGMENT_BOLT,
        resist = xi.mod.THUNDER_RES_RANK,
        rage   = { xi.jobAbility.CHAOTIC_STRIKE, xi.jobAbility.THUNDER_IV, xi.jobAbility.THUNDERSPARK, xi.jobAbility.THUNDER_II, xi.jobAbility.SHOCK_STRIKE },
        ward   = { { ability = xi.jobAbility.ROLLING_THUNDER, effect = xi.effect.ENTHUNDER } },
    },
    {
        spell  = xi.magic.spell.TITAN,
        petId  = xi.petId.TITAN,
        flow   = xi.jobAbility.EARTHEN_FURY,
        resist = xi.mod.EARTH_RES_RANK,
        rage   = { xi.jobAbility.MOUNTAIN_BUSTER, xi.jobAbility.STONE_IV, xi.jobAbility.MEGALITH_THROW, xi.jobAbility.ROCK_BUSTER, xi.jobAbility.STONE_II, xi.jobAbility.ROCK_THROW },
        ward   = { { ability = xi.jobAbility.EARTHEN_WARD, effect = xi.effect.STONESKIN } },
    },
    {
        spell   = xi.magic.spell.LEVIATHAN,
        petId   = xi.petId.LEVIATHAN,
        flow    = xi.jobAbility.TIDAL_WAVE,
        resist  = xi.mod.WATER_RES_RANK,
        rage    = { xi.jobAbility.SPINNING_DIVE, xi.jobAbility.WATER_IV, xi.jobAbility.TAIL_WHIP, xi.jobAbility.WATER_II, xi.jobAbility.BARRACUDA_DIVE },
        cure    = xi.jobAbility.SPRING_WATER,
        cureAll = true,
        ward    = {},
    },
    {
        spell  = xi.magic.spell.FENRIR,
        petId  = xi.petId.FENRIR,
        flow   = xi.jobAbility.HOWLING_MOON,
        resist = xi.mod.DARK_RES_RANK,
        rage   = { xi.jobAbility.ECLIPSE_BITE, xi.jobAbility.CRESCENT_FANG, xi.jobAbility.MOONLIT_CHARGE },
        ward   =
        {
            { ability = xi.jobAbility.ECLIPTIC_HOWL,  effect = xi.effect.ACCURACY_BOOST },
            { ability = xi.jobAbility.ECLIPTIC_GROWL, effect = xi.effect.STR_BOOST      },
        },
    },
    {
        spell  = xi.magic.spell.DIABOLOS,
        petId  = xi.petId.DIABOLOS,
        flow   = xi.jobAbility.RUINOUS_OMEN,
        resist = xi.mod.DARK_RES_RANK,
        rage   = { xi.jobAbility.NETHER_BLAST, xi.jobAbility.CAMISADO },
        ward   = { { ability = xi.jobAbility.NOCTOSHIELD, effect = xi.effect.PHALANX } },
    },
}

-- It costs the least to keep, and it cures. Its Meteorite is light damage.
local carbuncle =
{
    spell  = xi.magic.spell.CARBUNCLE,
    petId  = xi.petId.CARBUNCLE,
    flow   = xi.jobAbility.SEARING_LIGHT,
    resist = xi.mod.LIGHT_RES_RANK,
    rage   = { xi.jobAbility.METEORITE, xi.jobAbility.POISON_NAILS },
    cure   = xi.jobAbility.HEALING_RUBY,
    ward   = {},
}

local rollsForMages    = { xi.jobAbility.EVOKERS_ROLL, xi.jobAbility.WIZARDS_ROLL, xi.jobAbility.CHAOS_ROLL, xi.jobAbility.CORSAIRS_ROLL }
local rollsForFighters = { xi.jobAbility.CHAOS_ROLL, xi.jobAbility.FIGHTERS_ROLL, xi.jobAbility.HUNTERS_ROLL, xi.jobAbility.CORSAIRS_ROLL }

local quickDraws =
{
    { ability = xi.jobAbility.FIRE_SHOT,    resist = xi.mod.FIRE_RES_RANK    },
    { ability = xi.jobAbility.ICE_SHOT,     resist = xi.mod.ICE_RES_RANK     },
    { ability = xi.jobAbility.WIND_SHOT,    resist = xi.mod.WIND_RES_RANK    },
    { ability = xi.jobAbility.EARTH_SHOT,   resist = xi.mod.EARTH_RES_RANK   },
    { ability = xi.jobAbility.THUNDER_SHOT, resist = xi.mod.THUNDER_RES_RANK },
    { ability = xi.jobAbility.WATER_SHOT,   resist = xi.mod.WATER_RES_RANK   },
}

-- Parts by level. The attachments go in as far as they fit.
local automatons =
{
    {
        level       = 30,
        forHealer   = true,
        frame       = xi.automaton.frame.STORMWAKER,
        head        = xi.automaton.head.STORMWAKER,
        items       = { xi.item.STORMWAKER_FRAME, xi.item.STORMWAKER_HEAD },
        attachments = { xi.item.LOUDSPEAKER_ATTACHMENT, xi.item.MANA_BOOSTER_ATTACHMENT, xi.item.TRANQUILIZER_ATTACHMENT },
        maneuvers   = { xi.jobAbility.LIGHT_MANEUVER, xi.jobAbility.ICE_MANEUVER, xi.jobAbility.DARK_MANEUVER },
    },
    {
        level       = 10,
        forTank     = true,
        frame       = xi.automaton.frame.VALOREDGE,
        head        = xi.automaton.head.VALOREDGE,
        items       = { xi.item.VALOREDGE_FRAME, xi.item.VALOREDGE_HEAD },
        attachments = { xi.item.STROBE_ATTACHMENT, xi.item.SHOCK_ABSORBER_ATTACHMENT, xi.item.ARMOR_PLATE_ATTACHMENT },
        maneuvers   = { xi.jobAbility.FIRE_MANEUVER, xi.jobAbility.EARTH_MANEUVER, xi.jobAbility.LIGHT_MANEUVER },
    },
    {
        level       = 20,
        frame       = xi.automaton.frame.SHARPSHOT,
        head        = xi.automaton.head.SHARPSHOT,
        items       = { xi.item.SHARPSHOT_FRAME, xi.item.SHARPSHOT_HEAD },
        attachments = { xi.item.TENSION_SPRING_ATTACHMENT, xi.item.ACCELERATOR_ATTACHMENT, xi.item.SCOPE_ATTACHMENT },
        maneuvers   = { xi.jobAbility.WIND_MANEUVER, xi.jobAbility.FIRE_MANEUVER, xi.jobAbility.THUNDER_MANEUVER },
    },
}

local harlequinManeuvers = { xi.jobAbility.LIGHT_MANEUVER, xi.jobAbility.FIRE_MANEUVER, xi.jobAbility.THUNDER_MANEUVER }

local maneuverEffects =
{
    [xi.jobAbility.FIRE_MANEUVER   ] = xi.effect.FIRE_MANEUVER,
    [xi.jobAbility.ICE_MANEUVER    ] = xi.effect.ICE_MANEUVER,
    [xi.jobAbility.WIND_MANEUVER   ] = xi.effect.WIND_MANEUVER,
    [xi.jobAbility.EARTH_MANEUVER  ] = xi.effect.EARTH_MANEUVER,
    [xi.jobAbility.THUNDER_MANEUVER] = xi.effect.THUNDER_MANEUVER,
    [xi.jobAbility.WATER_MANEUVER  ] = xi.effect.WATER_MANEUVER,
    [xi.jobAbility.LIGHT_MANEUVER  ] = xi.effect.LIGHT_MANEUVER,
    [xi.jobAbility.DARK_MANEUVER   ] = xi.effect.DARK_MANEUVER,
}

local healerJobs = set{ xi.job.WHM, xi.job.RDM, xi.job.SCH }
-- These also do it as a support job. The pets of the others belong to a main job.
local supportJobs = set{ xi.job.THF, xi.job.COR, xi.job.DNC, xi.job.SCH }

local mageJobs   = set{ xi.job.WHM, xi.job.BLM, xi.job.RDM, xi.job.SMN, xi.job.SCH, xi.job.GEO }

-----------------------------------
-- Helpers
-----------------------------------

-- Whether it is worth trying now. An action that was refused waits, so that others get their turn.
local function mayTry(member, key)
    local now = member:getLocalVar('[Companion]JobTicks')
    if now < member:getLocalVar(key) then
        return false
    end

    member:setLocalVar(key, now + retryDelay)
    return true
end

-- Of the job that the ability belongs to
local function getLevelFor(member, ability)
    local isSupport = ability:getJob() == member:getSubJob() and ability:getJob() ~= member:getMainJob()

    return isSupport and member:getSubLvl() or member:getMainLvl()
end

-- Abilities that need a pet or arts are not in the list of what the member knows, but bought ones are, below their level
local function useAbility(member, abilityId, target)
    local ability = GetAbility(abilityId)
    if not ability then
        return false
    end

    -- The moves of a jug pet come with Ready
    local ready  = GetAbility(xi.jobAbility.READY)
    local source = ability:getRecastID() == ready:getRecastID() and xi.jobAbility.READY or abilityId
    if
        (ability:getLevel() > getLevelFor(member, ability) and not member:knowsAbility(source)) or
        member:hasRecast(xi.recast.ABILITY, ability:getRecastID(), ability:getRecast()) or
        not mayTry(member, string.format('[Companion]Ability%d', abilityId))
    then
        return false
    end

    member:useJobAbility(abilityId, target)
    return true
end

-- For abilities that a level alone does not give
local function useBought(member, abilityId, target)
    return member:knowsAbility(abilityId) and useAbility(member, abilityId, target)
end

local function castSpell(member, spellId, target)
    if
        not member:hasSpell(spellId) or
        member:getMP() < GetSpell(spellId):getMPCost() or
        member:hasRecast(xi.recast.MAGIC, spellId) or
        member:hasStatusEffect(xi.effect.SILENCE) or
        not mayTry(member, string.format('[Companion]Spell%d', spellId))
    then
        return false
    end

    member:castSpell(spellId, target)
    return true
end

-- Everyone in reach, with the member itself
local function getHelpable(member)
    local helpable = {}
    for _, other in pairs(member:getPartyWithTrusts()) do
        if
            other:isAlive() and
            other:getZoneID() == member:getZoneID() and
            member:checkDistance(other) <= 15
        then
            table.insert(helpable, other)
        end
    end

    return helpable
end

-- The one with the least HP left, if anyone is below the limit, and how many are
local function getHurt(member, percent)
    local worst = nil
    local count = 0
    for _, other in ipairs(getHelpable(member)) do
        if other:getHPP() < percent then
            count = count + 1

            if not worst or other:getHPP() < worst:getHPP() then
                worst = other
            end
        end
    end

    return worst, count
end

local function partyHas(member, jobs)
    for _, other in pairs(member:getPartyWithTrusts()) do
        if other:getID() ~= member:getID() and jobs[other:getMainJob()] then
            return true
        end
    end

    return false
end

-- Of the entries, the one whose element the target resists least. The first wins a tie.
local function getWeakness(entries, target)
    local best = nil
    for _, entry in ipairs(entries) do
        if not best or target:getMod(entry.resist) < target:getMod(best.resist) then
            best = entry
        end
    end

    return best
end

-- Heals a pet, and sends it at what the member fights
local function commandPet(member, target, attackId, healId)
    local pet = member:getPet()
    if pet:getHPP() < 50 and useAbility(member, healId, member) then
        return true
    end

    if not target then
        return false
    end

    local petTarget = pet:getTarget()
    return (not petTarget or petTarget:getID() ~= target:getID()) and useAbility(member, attackId, target)
end

-----------------------------------
-- What to do, by job. They return whether they did something. Without a target there is no fight.
-----------------------------------

local actions = {}

actions[xi.job.BST] = function(member, target)
    local pet = member:getPet()
    if not pet then
        return member:canUseMisc(xi.zoneMisc.PET) and
            (useAbility(member, xi.jobAbility.CALL_BEAST, member) or
            useBought(member, xi.jobAbility.BESTIAL_LOYALTY, member))
    end

    if commandPet(member, target, xi.jobAbility.FIGHT, xi.jobAbility.REWARD) then
        return true
    end

    if
        not target or
        not pet:getTarget() or
        pet:checkDistance(target) > math.max(5, pet:getMeleeRange(target))
    then
        return false
    end

    local enemy = target:getTarget()
    if
        (enemy and enemy:getID() == member:getID() and useAbility(member, xi.jobAbility.SNARL, member)) or
        (target:getCurrentAction() == xi.action.category.MAGIC_START and useBought(member, xi.jobAbility.FERAL_HOWL, target)) or
        (not member:hasStatusEffect(xi.effect.KILLER_INSTINCT) and useBought(member, xi.jobAbility.KILLER_INSTINCT, member)) or
        useBought(member, xi.jobAbility.SPUR, member)
    then
        return true
    end

    for _, abilityId in ipairs(readyMoves[pet:getPetID()] or {}) do
        if useAbility(member, abilityId, member) then
            return true
        end
    end

    return false
end

actions[xi.job.DRG] = function(member, target)
    local pet = member:getPet()
    if not pet then
        return member:canUseMisc(xi.zoneMisc.PET) and useAbility(member, xi.jobAbility.CALL_WYVERN, member)
    end

    -- The wyvern follows its master's target by itself
    if pet:getHPP() < 50 and member:getHPP() > 60 then
        return useAbility(member, xi.jobAbility.SPIRIT_LINK, member)
    end

    return target ~= nil and useBought(member, xi.jobAbility.DEEP_BREATHING, member)
end

-- The avatar whose element the enemy resists least, or Carbuncle for cures
local function callAvatar(member, target)
    local known = {}
    for _, avatar in ipairs(avatars) do
        if member:hasSpell(avatar.spell) then
            table.insert(known, avatar)
        end
    end

    -- At low levels the others use up the MP two to five times as fast as Carbuncle
    local wanted = getWeakness(known, target)
    if
        wanted and
        member:getMainLvl() >= 20 and
        (partyHas(member, healerJobs) or not getHurt(member, 60)) and
        castSpell(member, wanted.spell, member)
    then
        return true
    end

    return castSpell(member, carbuncle.spell, member)
end

actions[xi.job.SMN] = function(member, target)
    local pet = member:getPet()
    if not target then
        -- An avatar costs MP all the time
        return pet ~= nil and useAbility(member, xi.jobAbility.RELEASE, member)
    end

    if not pet then
        if not member:canUseMisc(xi.zoneMisc.PET) then
            return false
        end

        return callAvatar(member, target)
    end

    local avatar = carbuncle
    for _, other in ipairs(avatars) do
        if other.petId == pet:getPetID() then
            avatar = other
        end
    end

    if
        not pet:getTarget() and
        useAbility(member, xi.jobAbility.ASSAULT, target)
    then
        return true
    end

    -- Both cost MP, which only a rested summoner can spare
    if
        (member:getMPP() > 50 and not member:hasStatusEffect(xi.effect.AVATARS_FAVOR) and useAbility(member, xi.jobAbility.AVATARS_FAVOR, member)) or
        (member:getMPP() > 70 and not member:hasStatusEffect(xi.effect.APOGEE) and useBought(member, xi.jobAbility.APOGEE, member))
    then
        return true
    end

    local flow = GetAbility(avatar.flow)
    if
        member:hasStatusEffect(xi.effect.ASTRAL_FLOW) and
        member:getMP() >= xi.job_utils.summoner.getBaseMPCost(member, flow) and
        useAbility(member, avatar.flow, target)
    then
        return true
    end

    -- With both kinds at hand the cure goes first, then what helps the party, then the damage
    local pacts        = {}
    local hurt, amount = getHurt(member, 60)
    if hurt and avatar.cure and (amount > 1 or not avatar.cureAll) then
        table.insert(pacts, { ability = avatar.cure, target = avatar.cureAll and member or hurt })
    end

    for _, ward in ipairs(avatar.ward) do
        if not member:hasStatusEffect(ward.effect) then
            table.insert(pacts, { ability = ward.ability, target = member })
        end
    end

    for _, abilityId in ipairs(avatar.rage) do
        table.insert(pacts, { ability = abilityId, target = target })
    end

    for _, pact in ipairs(pacts) do
        if
            member:getMP() >= xi.job_utils.summoner.getBaseMPCost(member, GetAbility(pact.ability)) and
            useAbility(member, pact.ability, pact.target)
        then
            return true
        end
    end

    return false
end

actions[xi.job.BLU] = function(member, target)
    if not target then
        return false
    end

    local isSet = set(member:getSetBlueSpells())
    local hurt  = getHurt(member, partyHas(member, healerJobs) and 35 or 60)
    if hurt then
        for _, cure in ipairs(blueCures) do
            local cureTarget = cure.level < 30 and member or hurt
            if
                isSet[cure.spell] and
                (cure.spell ~= xi.magic.spell.POLLEN or hurt:getID() == member:getID()) and
                castSpell(member, cure.spell, cureTarget)
            then
                return true
            end
        end
    end

    for _, buff in ipairs(blueBuffs) do
        if
            isSet[buff.spell] and
            not member:hasStatusEffect(buff.effect) and
            (useBought(member, xi.jobAbility.DIFFUSION, member) or castSpell(member, buff.spell, member))
        then
            return true
        end
    end

    -- The rest of the MP is for cures
    if
        member:getMPP() < 35 or
        member:checkDistance(target) > math.max(5, member:getMeleeRange(target))
    then
        return false
    end

    if
        useBought(member, xi.jobAbility.EFFLUX, member) or
        (member:getTP() >= 1000 and useAbility(member, xi.jobAbility.CHAIN_AFFINITY, member))
    then
        return true
    end

    for _, spellId in ipairs(blueAttacks) do
        if isSet[spellId] and castSpell(member, spellId, target) then
            return true
        end
    end

    return false
end

actions[xi.job.COR] = function(member, target)
    if not target then
        return false
    end

    if
        member:numBustEffects() > 0 and
        useBought(member, xi.jobAbility.FOLD, member)
    then
        return true
    end

    -- Below 6 it can't bust. Stops at the lucky number. Snake Eye makes the next step 1.
    local rolling = member:getStatusEffect(xi.effect.DOUBLE_UP_CHANCE)
    if rolling then
        local powers = xi.job_utils.corsair.rollData[rolling:getSourceTypeParam()].powers
        local total  = member:getLocalVar('corsairRollTotal')
        local lucky  = math.max(unpack(powers, 1, 10))
        local isOneShort = total < 11 and powers[total] < lucky and (total == 10 or powers[total + 1] == lucky)
        if isOneShort and useBought(member, xi.jobAbility.SNAKE_EYE, member) then
            return true
        end

        if
            (total < 6 or (isOneShort and member:hasStatusEffect(xi.effect.SNAKE_EYE))) and
            powers[total] < lucky and
            useAbility(member, xi.jobAbility.DOUBLE_UP, member)
        then
            return true
        end
    end

    local mages = 0
    for _, other in ipairs(getHelpable(member)) do
        if mageJobs[other:getMainJob()] then
            mages = mages + 1
        end
    end

    local known = {}
    for _, abilityId in ipairs(mages > 2 and rollsForMages or rollsForFighters) do
        if #known < 2 and member:knowsAbility(abilityId) then
            table.insert(known, abilityId)
        end
    end

    for _, abilityId in ipairs(known) do
        if
            not member:hasStatusEffect(xi.job_utils.corsair.rollData[abilityId].effect) and
            useAbility(member, abilityId, member)
        then
            return true
        end
    end

    if
        member:getWeaponSkillType(xi.slot.AMMO) == xi.skill.MARKSMANSHIP and
        useAbility(member, getWeakness(quickDraws, target).ability, target)
    then
        return true
    end

    return useAbility(member, xi.jobAbility.RANDOM_DEAL, member)
end

actions[xi.job.PUP] = function(member, target)
    local pet = member:getPet()
    if not pet then
        return member:canUseMisc(xi.zoneMisc.PET) and
            (useAbility(member, xi.jobAbility.ACTIVATE, member) or
            (member:hasRecast(xi.recast.ABILITY, GetAbility(xi.jobAbility.ACTIVATE):getRecastID()) and
            useAbility(member, xi.jobAbility.DEUS_EX_AUTOMATA, member)))
    end

    if commandPet(member, target, xi.jobAbility.DEPLOY, xi.jobAbility.REPAIR) then
        return true
    end

    if
        not target or
        pet:hasStatusEffect(xi.effect.OVERLOAD) or
        member:hasStatusEffect(xi.effect.OVERLOAD)
    then
        return false
    end

    local enemy = target:getTarget()
    if
        (member:getHPP() < 40 and pet:getHP() > member:getHP() * 1.5 and useBought(member, xi.jobAbility.ROLE_REVERSAL, member)) or
        (member:getHPP() < 60 and enemy and enemy:getID() == member:getID() and useBought(member, xi.jobAbility.VENTRILOQUY, target)) or
        (member:getTP() < 500 and pet:getTP() >= 1500 and useBought(member, xi.jobAbility.TACTICAL_SWITCH, member)) or
        (pet:hasStatusEffectByFlag(xi.effectFlag.ERASABLE) and useBought(member, xi.jobAbility.MAINTENANCE, member))
    then
        return true
    end

    local maneuvers = harlequinManeuvers
    for _, automaton in ipairs(automatons) do
        if automaton.frame == member:getAutomatonFrame() then
            maneuvers = automaton.maneuvers
        end
    end

    -- Waits while the element is so burdened that the automaton could overload already
    for _, abilityId in ipairs(maneuvers) do
        if
            not member:hasStatusEffect(maneuverEffects[abilityId]) and
            member:getOverloadChance(abilityId - xi.jobAbility.FIRE_MANEUVER) == 0 and
            useAbility(member, abilityId, member)
        then
            return true
        end
    end

    return false
end

-- The strongest first, with what they cost in TP
local waltzes =
{
    { ability = xi.jobAbility.CURING_WALTZ_V,   cost = 800 },
    { ability = xi.jobAbility.CURING_WALTZ_IV,  cost = 650 },
    { ability = xi.jobAbility.CURING_WALTZ_III, cost = 500 },
    { ability = xi.jobAbility.CURING_WALTZ_II,  cost = 350 },
    { ability = xi.jobAbility.CURING_WALTZ,     cost = 200 },
}

local sambas =
{
    { ability = xi.jobAbility.HASTE_SAMBA,     cost = 350, needsHealer = true },
    { ability = xi.jobAbility.DRAIN_SAMBA_III, cost = 400 },
    { ability = xi.jobAbility.DRAIN_SAMBA_II,  cost = 250 },
    { ability = xi.jobAbility.DRAIN_SAMBA,     cost = 100 },
}

local sambaEffects = { xi.effect.DRAIN_SAMBA, xi.effect.ASPIR_SAMBA, xi.effect.HASTE_SAMBA }

-- In the order of the dancers, so that each weakens the enemy in another way
local steps =
{
    { ability = xi.jobAbility.QUICKSTEP,    effect = xi.effect.LETHARGIC_DAZE_5 },
    { ability = xi.jobAbility.BOX_STEP,     effect = xi.effect.SLUGGISH_DAZE_5  },
    { ability = xi.jobAbility.STUTTER_STEP, effect = xi.effect.WEAKENED_DAZE_5  },
}

local stepCost         = 100
local healingWaltzCost = 200
local stepPause        = 10 -- Calls of act, like the next one
local sambaPatience    = 7  -- How long everyone waits for a dancer who could start one

local function hasSamba(member)
    for _, effectId in ipairs(sambaEffects) do
        if member:hasStatusEffect(effectId) then
            return true
        end
    end

    return false
end

-- How many dancers in the fight choose before the member, and whether any other dances a samba.
-- Those with the main job go first, the player too, and then the support jobs, each in the order of the party.
local function countDancers(member, target)
    local isMain    = member:getMainJob() == xi.job.DNC
    local isBefore  = true
    local before    = 0
    local sambaIsUp = false
    for _, other in ipairs(member:getPartyWithTrusts()) do
        local enemy = other:getTarget()
        if other:getID() == member:getID() then
            isBefore = false
        elseif other:isAlive() and enemy and enemy:getID() == target:getID() then
            local otherIsMain = other:getMainJob() == xi.job.DNC
            sambaIsUp         = sambaIsUp or hasSamba(other)

            if
                (otherIsMain and (not isMain or isBefore)) or
                (not otherIsMain and not isMain and isBefore and other:getSubJob() == xi.job.DNC)
            then
                before = before + 1
            end
        end
    end

    return before, sambaIsUp
end

-- Whether something has been left to the others for long enough. It counts while it is needed.
local function waitTurn(member, key, isNeeded, turns)
    if not isNeeded then
        member:setLocalVar(key, 0)
        return false
    end

    member:setLocalVar(key, member:getLocalVar(key) + 1)
    return member:getLocalVar(key) > turns
end

local function canPay(member, cost)
    return member:getTP() >= cost or member:hasStatusEffect(xi.effect.TRANCE)
end

-- The next dancer only helps if the one before did not, or at once if someone is about to fall
local function danceWaltz(member, before)
    local canWaltz = not member:hasStatusEffect(xi.effect.SABER_DANCE)
    local hurt     = canWaltz and getHurt(member, 50)
    local turns    = hurt and hurt:getHPP() < 25 and 0 or before
    if waitTurn(member, '[Companion]WaltzTurn', hurt, turns) then
        for _, waltz in ipairs(waltzes) do
            if
                canPay(member, waltz.cost) and
                useAbility(member, waltz.ability, hurt)
            then
                return true
            end
        end
    end

    local ailing = nil
    for _, other in ipairs(getHelpable(member)) do
        if other:hasStatusEffectByFlag(xi.effectFlag.WALTZABLE) then
            ailing = other
        end
    end

    return waitTurn(member, '[Companion]HealingWaltzTurn', ailing and canWaltz, before) and
        canPay(member, healingWaltzCost) and
        useAbility(member, xi.jobAbility.HEALING_WALTZ, ailing)
end

-- An enemy only keeps the samba of whoever hit it last, so a second one would be wasted
local function danceSamba(member, before, sambaIsUp)
    local needsSamba = not sambaIsUp and not hasSamba(member) and not member:hasStatusEffect(xi.effect.FAN_DANCE)
    if not waitTurn(member, '[Companion]SambaTurn', needsSamba, before * sambaPatience) then
        return false
    end

    for _, samba in ipairs(sambas) do
        local ability = GetAbility(samba.ability)
        if
            ability and
            (ability:getLevel() <= getLevelFor(member, ability) or member:knowsAbility(samba.ability)) and
            (not samba.needsHealer or partyHas(member, healerJobs))
        then
            -- Saves up for the best one
            return canPay(member, samba.cost) and useAbility(member, samba.ability, member)
        end
    end

    return false
end

local function danceStep(member, target, before)
    local step = steps[before + 1]
    local now  = member:getLocalVar('[Companion]JobTicks')
    if
        step and
        now >= member:getLocalVar('[Companion]NextStep') and
        not target:hasStatusEffect(step.effect) and
        canPay(member, stepCost) and
        useAbility(member, step.ability, target)
    then
        member:setLocalVar('[Companion]NextStep', now + stepPause)
        return true
    end

    return false
end

actions[xi.job.DNC] = function(member, target)
    if not target then
        return false
    end

    if
        target:getCurrentAction() == xi.action.category.MAGIC_START and
        useAbility(member, xi.jobAbility.VIOLENT_FLOURISH, target)
    then
        return true
    end

    local before, sambaIsUp = countDancers(member, target)
    if
        danceWaltz(member, before) or
        danceSamba(member, before, sambaIsUp) or
        danceStep(member, target, before)
    then
        return true
    end

    -- No waltzes during Saber Dance
    if
        partyHas(member, healerJobs) and
        not member:hasStatusEffect(xi.effect.SABER_DANCE) and
        not member:hasStatusEffect(xi.effect.FAN_DANCE) and
        useBought(member, xi.jobAbility.SABER_DANCE, member)
    then
        return true
    end

    local finishing = member:getStatusEffect(xi.effect.FINISHING_MOVE_1)
    if not finishing then
        return useBought(member, xi.jobAbility.NO_FOOT_RISE, member)
    end

    if
        member:getTP() >= 1000 and
        not member:hasStatusEffect(xi.effect.BUILDING_FLOURISH) and
        useAbility(member, xi.jobAbility.BUILDING_FLOURISH, member)
    then
        return true
    end

    return finishing:getPower() >= 4 and member:getTP() < 1000 and useAbility(member, xi.jobAbility.REVERSE_FLOURISH, member)
end

-- Each only from the place where it works. The thief goes there by itself, see scripts/globals/companion_roles.lua
actions[xi.job.THF] = function(member, target)
    local enemy = target and target:getTarget()
    if
        not enemy or
        enemy:getID() == member:getID() or
        member:hasStatusEffect(xi.effect.SNEAK_ATTACK) or
        member:hasStatusEffect(xi.effect.TRICK_ATTACK)
    then
        return false
    end

    local tank = xi.companion.roles.getTank(member)
    if
        tank and
        tank:getID() ~= member:getID() and
        xi.companion.roles.isInLine(member, tank, target) and
        useBought(member, xi.jobAbility.TRICK_ATTACK, member)
    then
        return true
    end

    return member:isBehind(target) and useBought(member, xi.jobAbility.SNEAK_ATTACK, member)
end

-- Cures with Light Arts, unless someone else in the party does
actions[xi.job.SCH] = function(member, target)
    local arts, addendum, artsEffect, addendumEffect = xi.jobAbility.LIGHT_ARTS, xi.jobAbility.ADDENDUM_WHITE, xi.effect.LIGHT_ARTS, xi.effect.ADDENDUM_WHITE
    local mainJob   = member:getMainJob()
    local wantsDark = mainJob == xi.job.SCH and xi.companion.roles.get(member) == xi.companion.role.CASTER or mainJob == xi.job.BLM or mainJob == xi.job.DRK
    if wantsDark then
        arts, addendum, artsEffect, addendumEffect = xi.jobAbility.DARK_ARTS, xi.jobAbility.ADDENDUM_BLACK, xi.effect.DARK_ARTS, xi.effect.ADDENDUM_BLACK
    end

    if not member:hasStatusEffect(addendumEffect) then
        if not member:hasStatusEffect(artsEffect) then
            return useAbility(member, arts, member)
        elseif useAbility(member, addendum, member) then
            return true
        end
    end

    -- For the cure or the nuke that comes next
    local hurt = getHurt(member, 60)
    if member:hasStatusEffect(xi.effect.ADDENDUM_WHITE) then
        if
            hurt and
            hurt:getHPP() > 25 and
            not member:hasStatusEffect(xi.effect.RAPTURE) and
            useAbility(member, xi.jobAbility.RAPTURE, member)
        then
            return true
        end
    elseif
        target and
        member:getMPP() > 40 and
        member:hasStatusEffect(xi.effect.ADDENDUM_BLACK) and
        not member:hasStatusEffect(xi.effect.EBULLIENCE) and
        not member:hasStatusEffect(xi.effect.FOCALIZATION) and
        (useAbility(member, xi.jobAbility.EBULLIENCE, member) or useBought(member, xi.jobAbility.FOCALIZATION, member))
    then
        return true
    end

    -- Once it is complete it gives back more MP than it took HP
    if member:hasStatusEffect(xi.effect.SUBLIMATION_COMPLETE) then
        return member:getMPP() < 60 and useAbility(member, xi.jobAbility.SUBLIMATION, member)
    end

    return target ~= nil and
        member:getHPP() > 75 and
        not member:hasStatusEffect(xi.effect.SUBLIMATION_ACTIVATED) and
        not member:hasStatusEffect(xi.effect.REFRESH) and
        useAbility(member, xi.jobAbility.SUBLIMATION, member)
end

---@param member CBaseEntity
---@param target CBaseEntity?
---@return boolean
xi.companion.jobs.act = function(member, target)
    member:setLocalVar('[Companion]JobTicks', member:getLocalVar('[Companion]JobTicks') + 1)

    if xi.companion.orders.act(member, target) then
        return true
    end

    -- Another enemy than the tank's is for the off-tank
    local role, tank = xi.companion.roles.update(member, target)
    local enemy      = target and target:getTarget()
    local held       = tank and tank:getTarget()
    if
        role == xi.companion.role.OFFTANK and
        target and
        held and
        held:getID() ~= target:getID() and
        (not enemy or enemy:getID() ~= member:getID()) and
        (useBought(member, xi.jobAbility.PROVOKE, target) or castSpell(member, xi.magic.spell.FLASH, target))
    then
        return true
    end

    local action = actions[member:getMainJob()]
    if action and action(member, target) then
        return true
    end

    local supportAction = supportJobs[member:getSubJob()] and actions[member:getSubJob()]
    return supportAction and supportAction(member, target) == true or false
end

---@param member CBaseEntity
xi.companion.jobs.learn = function(member)
    local mainJob = member:getMainJob()

    if mainJob == xi.job.BLU then
        -- One cure and the enhancements first, then the strongest attacks, then what still fits
        local wanted = {}
        for _, cure in ipairs(blueCures) do
            if #wanted == 0 and member:getMainLvl() >= cure.level then
                table.insert(wanted, cure.spell)
            end
        end

        for _, buff in ipairs(blueBuffs) do
            table.insert(wanted, buff.spell)
        end

        for _, spellId in ipairs(blueAttacks) do
            table.insert(wanted, spellId)
        end

        member:setBlueSpells(wanted)
    end

    if mainJob == xi.job.PUP and not member:getPet() then
        for _, automaton in ipairs(automatons) do
            local fits = not (automaton.forHealer and partyHas(member, healerJobs)) and
                not (automaton.forTank and member:getMainLvl() >= 20 and partyHas(member, set{ xi.job.PLD, xi.job.WAR }))
            if member:getMainLvl() >= automaton.level and fits then
                for _, itemId in ipairs(automaton.items) do
                    member:unlockAttachment(itemId)
                end

                member:setAutomatonFrame(automaton.frame)
                member:setAutomatonHead(automaton.head)

                for slot, itemId in ipairs(automaton.attachments) do
                    member:unlockAttachment(itemId)
                    member:setAttachment(itemId, slot - 1)
                end

                return
            end
        end
    end
end
