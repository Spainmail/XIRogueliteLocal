-----------------------------------
-- Roguelite runs
-- A run is a fixed row of rooms for one player and their companions. The rooms are in roguelite_rooms.lua.
-- See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_armor')
require('scripts/globals/roguelite_job_bonuses')
require('scripts/globals/roguelite_gear')
require('scripts/globals/roguelite_learning')
require('scripts/globals/roguelite_rooms')
require('scripts/globals/roguelite_bosses')
require('scripts/globals/roguelite_masters')
require('scripts/globals/roguelite_sides')
require('scripts/globals/roguelite_chests')
require('scripts/globals/roguelite_shop')
require('scripts/globals/roguelite_ui')
require('scripts/globals/roguelite_bonus')
require('scripts/globals/roguelite_boons')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

-- Runs in progress by player id. A server restart ends them, and roomVar still tells which players had one.
---@type table<integer, table>
xi.roguelite.runs = xi.roguelite.runs or {}

-- Players who start a run or are asked to once they are ready, by id. Tells whether they come from the login or a run.
---@type table<integer, 'login'|'again'>
xi.roguelite.offers = xi.roguelite.offers or {}

xi.roguelite.startVar = '[Run]Start' -- Character variable: the launcher sets it, so that PLAY goes straight into a run

xi.roguelite.startOverVar = '[Run]StartOver' -- Character variable: the bags have to be emptied, also if the player left during the results

xi.roguelite.mijinVar = '[Run]Mijin' -- On whoever used Mijin Gakure in the last second

local roomVar     = '[Run]Room'     -- Character variable: the room, 0 without a run
local closedVar   = 'RogueliteRoom' -- Keeps the zone lines closed. The server reads it in 0x05e_maprect.cpp
local runVar      = 'RogueliteRun'  -- On an enemy: the player whose run it belongs to
local groupVar    = 'RogueliteGroup'
local preparedVar = 'RoguelitePrepared'

local basePartySize    = 3 -- With the player
local firstRunMerits   = 10
local tickMs           = 1000
local halfTickMs       = 500 -- The run window shows new distances twice a second
local sideObjectives   = 3
local packDistance     = 12 -- Of a pack from its spot, so that two at the same spot are fought one after the other
local wallDistance     = 2 -- Of an enemy from walls and ledges, so that it can be reached with a sword
local spotHeight       = 1 -- Most between an enemy and its spot
local roamDistance     = 4
local calmDistance     = 20 -- From the start of an open area. Beyond it, enemies attack first
local wideRoamDistance = 8 -- Of ordinary enemies in areas without open passages
local roamPause        = 10 -- Seconds between two walks of an ordinary enemy
local bossDistance     = 5 -- Of bosses that fight together from the center of the arena
local offerMs          = 5000 -- After entering a zone, so that the game has loaded and the companions are there
local arrivalTicks     = 4 -- Companions follow a little after the player. Less once all of them are there.
local crystalLook      = 51 -- A home point
local chestLook        = 965 -- A blue treasure casket
local gearChestLook    = 966 -- A treasure coffer
local sellerLook       = 82 -- A moogle
local barrierLook      = 1056 -- A statue from Dynamis. Many objects, such as Campaign fortifications, have no model of their own
local barrierDistance  = 3 -- Between two in a row
local damageOffset     = 2 -- As in the original regions
local smithLook        = '0x01000B081B107620763000400F50006000700000' -- Ghemp, the smith of the Metalworks
local campDistance     = 4 -- Of the crystal and the chest from the player, or from the middle of a boss arena
local renewalTicks     = 15
local resultsBind      = 24 * 60 * 60 -- Seconds, much longer than anyone reads
local homeTicks        = 10 -- Until all companions are there after a run
local resultsTicks     = 6 -- Until the results open as a menu, for a game without the run window
local maxTP            = 3000
local longestName      = 15
local longestFullName  = 23 -- The game has room for more letters than its packets

-- Enemies are in the first group, or in one of the groups that are an objective
xi.roguelite.group =
{
    OTHERS    = 0,
    MAIN      = 1,
    SIDE      = 2, -- The first of sideObjectives in a row
    BONUS     = 5, -- An objective without enemies, see roguelite_bonus.lua
    COFFER    = 6, -- The first of the coffers, in the order of the side objectives
}

-- The run window knows these numbers too
xi.roguelite.state =
{
    TRAVEL  = 1,
    FIGHT   = 2,
    CLEARED = 3,
    RESULTS = 4, -- It is over, but still shown
}

local group = xi.roguelite.group
local state = xi.roguelite.state

local quietZones = {} -- What wakeZone has to undo, by player id

-- From data/experience.yaml
local expToNextLevel =
{
    500, 750, 1000, 1250, 1500, 1750, 2000, 2200, 2400, 2600,
    2800, 3000, 3200, 3400, 3600, 3800, 4000, 4200, 4400, 4600,
    4800, 5000, 5100, 5200, 5300, 5400, 5500, 5600, 5700, 5800,
}

local compass = { 'north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west' }

-- The party members in this room, with the player
---@param player CBaseEntity
---@return CBaseEntity[]
xi.roguelite.getMembers = function(player)
    local members = {}
    for _, member in ipairs(player:getPartyWithTrusts()) do
        if
            member:getID() == player:getID() or
            (member:isCompanion() and member:getZoneID() == player:getZoneID())
        then
            table.insert(members, member)
        end
    end

    return members
end

local getMembers = xi.roguelite.getMembers

-- Everyone who takes part earns points for their job, also while knocked out
local function payPoints(player, run, points)
    local jobs = { [player:getMainJob()] = true }
    for _, companion in ipairs(player:getCompanions()) do
        if run.companions[companion.id] then
            jobs[companion.mainJob] = true
        end
    end

    for job in pairs(jobs) do
        player:addRogueliteJobPoints(job, points)
    end

    run.points = run.points + points
end

-----------------------------------
-- Planning
-----------------------------------

-- Areas and bosses that players saw, by their number in the list. They outlive a server restart.
local seenAreasVar  = '[Run]SeenArea%d_%%d' -- By type of room
local seenBossesVar = '[Run]SeenBoss%d'

-- Chance alone often brings the same one several runs in a row, so all others come first. Where the last new one is always
-- left for the same room of a run, isLater mixes it with the others.
local function pickNew(varName, numbers, isLater)
    local new = {}
    for _, number in ipairs(numbers) do
        if GetServerVariable(string.format(varName, number)) == 0 then
            table.insert(new, number)
        end
    end

    local pool = #new > (isLater and 1 or 0) and new or numbers

    return pool[math.randomInt(1, #pool)]
end

-- After the last new one all of them can come again, but not this one right away
local function setSeen(varName, number, numbers)
    SetServerVariable(string.format(varName, number), 1)
    for _, other in ipairs(numbers) do
        if GetServerVariable(string.format(varName, other)) == 0 then
            return
        end
    end

    for _, other in ipairs(numbers) do
        SetServerVariable(string.format(varName, other), other == number and 1 or 0)
    end
end

-- Numbers of the areas that this run has not used
local function listAreas(type, used)
    local numbers = {}
    for number, area in ipairs(xi.roguelite.areas[type]) do
        if not used[area] then
            table.insert(numbers, number)
        end
    end

    return numbers
end

-- Those that are not close to the start, in random order
local function getFarPlaces(plan, places)
    local far = {}
    for _, place in ipairs(utils.shuffle(places)) do
        local distance = math.sqrt((place[1] - plan.start[1]) ^ 2 + (place[3] - plan.start[3]) ^ 2)
        if distance >= xi.roguelite.startDistance then
            table.insert(far, place)
        end
    end

    return far
end

-- Where a small room starts, and where its enemies and its hidden chest can be
---@param plan table
xi.roguelite.planSmallRoom = function(plan)
    plan.start   = plan.area.starts[math.randomInt(1, #plan.area.starts)]
    plan.secrets = getFarPlaces(plan, plan.area.secrets)
    plan.spots   = { unpack(getFarPlaces(plan, plan.area.spots), 1, xi.roguelite.smallSpots) }
end

-- Decides everything random about where the run goes, so that it can be told in advance
local function planRooms(player)
    local types    = xi.roguelite.roomType
    local plans    = {}
    local used     = {} -- Areas and types of earlier rooms
    local bosses   = {}
    local upgrades = player:getRogueliteUpgrades()
    local jobs     = player:getRogueliteJobs()

    for number, room in ipairs(xi.roguelite.rooms) do
        local areaNumber = pickNew(string.format(seenAreasVar, room.type), listAreas(room.type, used), used[room.type])
        local plan       = { room = room, area = xi.roguelite.areas[room.type][areaNumber] }
        used[plan.area]  = true
        used[room.type]  = true

        if room.type == types.OPEN then
            local entrances = { unpack(plan.area.entrances) }
            plan.start     = table.remove(entrances, math.randomInt(1, #entrances)).start
            plan.objective = table.remove(entrances, math.randomInt(1, #entrances)).objective
        elseif room.type == types.SMALL then
            xi.roguelite.planSmallRoom(plan)
        else
            plan.start = plan.area.start
        end

        if room.type == types.MINI_BOSS or room.type == types.BOSS then
            local choices = xi.roguelite.listBosses(number, bosses)
            local masters = xi.roguelite.listMasters(upgrades, jobs, bosses)
            if
                room.type == types.MINI_BOSS and
                #masters > 0 and
                math.randomInt(1, 100) <= xi.roguelite.masterChance
            then
                choices = masters
            end

            plan.boss = pickNew(seenBossesVar, choices)
            for _, choice in ipairs(choices) do
                if xi.roguelite.bosses[choice].name == plan.area.boss then
                    plan.boss = choice
                end
            end

            bosses[plan.boss] = true
        end

        table.insert(plans, plan)
    end

    return plans
end

-----------------------------------
-- Enemies
-----------------------------------

-- Passages out of a room have no door
local function isInPassage(area, pos, margin)
    for _, passage in ipairs(area.blocked or {}) do
        if math.sqrt((pos.x - passage[1]) ^ 2 + (pos.z - passage[2]) ^ 2) <= passage[3] + margin then
            return true
        end
    end

    return false
end

-- The names in mobs.yaml with a suffix, such as Wight_war, are shown without it
local function getDisplayName(template)
    local name = string.gsub(template, '_LTP.*$', '')
    name       = string.gsub(name, '_NI$', '')
    name       = string.gsub(name, '_%l+$', '')
    name       = string.gsub(name, '_', ' ')

    return name
end

-- The packets have room for 15 letters, so the first word of a longer name is cut, or its end if that isn't enough
---@param name string
---@param limit integer?
---@return string
xi.roguelite.shortenName = function(name, limit)
    limit = limit or longestName

    local first, rest = string.match(name, '^(%S+)( .+)$')
    if #name <= limit then
        return name
    elseif not first or #rest > limit - 2 then
        return (string.gsub(string.sub(name, 1, limit), ' $', ''))
    end

    return string.format('%s.%s', string.gsub(string.sub(first, 1, limit - 1 - #rest), '%-$', ''), rest)
end

-- Some steps from its spot, but only on level ground that is not beside a wall
local function findPlace(mob, enemy)
    local x, y, z = unpack(enemy.spot)

    for _, share in ipairs(enemy.distance and { 1, 0.75, 0.5, 0.25 } or {}) do
        local reach = enemy.distance * share
        local edge  = GetFurthestValidPosition(mob, reach + wallDistance, enemy.angle)
        local place = GetFurthestValidPosition(mob, reach, enemy.angle)
        if
            edge and
            place and
            math.sqrt((edge.x - x) ^ 2 + (edge.z - z) ^ 2) > reach + wallDistance - 0.5 and
            math.abs(place.y - y) <= spotHeight and
            not isInPassage(enemy.area, place, roamDistance)
        then
            return place
        end
    end

    return { x = x, y = y, z = z }
end

-- What the party has and what waits in a chest, because each accessory is found once
local function getKnownGear(run)
    local known = { unpack(run.found) }
    for _, chest in ipairs(run.gearChests) do
        for _, entry in ipairs(chest.visit == run.visit and not chest.taken and chest.pieces or {}) do
            table.insert(known, entry)
        end
    end

    for _, entry in ipairs(run.shop and run.shop.visit == run.visit and run.shop.stock or {}) do
        table.insert(known, entry)
    end

    return known
end

-- Everyone gets it with the next tick, or after the fight
---@param player CBaseEntity
---@param run table
---@param entry table
xi.roguelite.findGear = function(player, run, entry)
    entry.visit = run.visit
    table.insert(run.found, entry)
    xi.roguelite.allowGear(player, entry.item)

    -- The game only shows a name in green in its own messages
    player:messageSpecial(zones[player:getZoneID()].text.ITEM_OBTAINED, entry.item)
    player:printToPlayer(xi.roguelite.describeFound(entry), xi.msg.channel.SYSTEM_3)
end

local function spawnEnemy(player, enemy)
    local room    = player:getInstance() or player:getZone()
    local x, y, z = unpack(enemy.spot)
    local name    = enemy.name or getDisplayName(enemy.template)

    local mob = room:insertDynamicEntity({
        objtype              = xi.objType.MOB,
        name                 = string.format('Run_%s', enemy.key or enemy.template),
        packetName           = xi.roguelite.shortenName(name),
        template             = enemy.template,
        templateZone         = enemy.zone,
        look                 = enemy.look,
        x                    = x,
        y                    = y,
        z                    = z,
        rotation             = math.randomInt(0, 255),
        minLevel             = enemy.levels[1],
        maxLevel             = enemy.levels[2],
        releaseIdOnDisappear = true,
        spawnType            = xi.spawnType.SCRIPTED, -- Undead stay by day
        mixins               = enemy.mixins,
        onMobEngage          = enemy.onMobEngage,
        onAdditionalEffect   = enemy.onAdditionalEffect,
        onMobSpellChoose     = enemy.onMobSpellChoose,
        onMobMobskillChoose  = enemy.onMobMobskillChoose,
    })

    if not mob then
        printf('[roguelite] Could not make %s', enemy.template)
        return
    end

    -- With the run window, the game shows the whole name
    local current = xi.roguelite.runs[player:getID()]
    local short   = mob:getPacketName()
    current.longNames[mob:getTargID()] = #name > #short and { short = short, long = xi.roguelite.shortenName(name, longestFullName) } or nil

    local place = findPlace(mob, enemy)
    mob:setSpawn(place.x, place.y, place.z, math.randomInt(0, 255))
    mob:spawn() -- Resets everything that is set before
    mob:removeListener('DEATH_SPAWN_CASKET') -- The mixins of some zones leave a treasure casket
    mob:setLocalVar(runVar, player:getID())
    mob:setLocalVar(groupVar, enemy.group)
    mob:setMobMod(xi.mobMod.NO_DROPS, 1)
    mob:setMobMod(xi.mobMod.GIL_MAX, -1)
    mob:setMobMod(xi.mobMod.MUG_GIL, xi.roguelite.gil.mug)
    mob:setMobMod(xi.mobMod.NO_DESPAWN, 1)
    mob:setMobMod(xi.mobMod.NO_LINK, 1)
    mob:setMobMod(xi.mobMod.ROAM_DISTANCE, roamDistance)

    -- The multiplier is only for weapons, so magic needs its own. Some templates have a multiplier already.
    local share      = current.plans[current.room].room.enemyDamage
    local multiplier = mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER)
    mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, math.floor((multiplier == 0 and 100 or multiplier) * share / 100))
    mob:addMod(xi.mod.MATT, share - 100)

    -- The game adds this to the damage of every hit. Later regions have up to 11, which is far too much for low levels.
    mob:setMobMod(xi.mobMod.DAMAGE_OFFSET, damageOffset)
    mob:setMobMod(xi.mobMod.RANGED_DAMAGE_OFFSET, damageOffset + 2)

    if enemy.area then
        mob:setMobMod(xi.mobMod.ROAM_COOL, roamPause)
        if not enemy.area.blocked then
            mob:setMobMod(xi.mobMod.ROAM_DISTANCE, wideRoamDistance)
        end
    end

    -- Worms stay above ground, or else nobody can find the last one
    if bit.band(mob:getRoamFlags(), xi.roamFlag.WORM) ~= 0 then
        mob:setMobMod(xi.mobMod.NO_MOVE, 1)
    end

    local playerId = player:getID()
    mob:addListener('DEATH', 'ROGUELITE_DEATH', function()
        local run   = xi.roguelite.runs[playerId]
        local owner = GetPlayerByID(playerId)
        if not run or not owner then
            return
        end

        run.kills     = run.kills + 1
        run.roomKills = run.roomKills + 1
        payPoints(owner, run, xi.roguelite.pointsPerKill)
        owner:printToPlayer(string.format('You obtain %d gil.', xi.roguelite.earnEnemyGil(owner, run)), xi.msg.channel.SYSTEM_3)
        if enemy.canDrop and math.randomInt(1, 100) <= xi.roguelite.gil.foodChance then
            xi.roguelite.dropFood(owner)
        end

        local isLucky = enemy.canDrop and math.randomInt(1, 100) <= xi.roguelite.enemyAccessoryChance
        local dropped = isLucky and xi.roguelite.rollAccessory(getMembers(owner), getKnownGear(run))
        if dropped then
            xi.roguelite.findGear(owner, run, dropped)
        end

        if enemy.canDrop then
            xi.roguelite.dropAttachment(owner, run, xi.roguelite.attachmentOdds.enemy)
        end

        local jug = math.randomInt(1, 100) <= xi.roguelite.jugChance and xi.roguelite.rollFamilyJug(getMembers(owner), getKnownGear(run), mob:getFamily())
        if jug then
            xi.roguelite.findGear(owner, run, jug)
        end

        local objective = run.objectives[enemy.group]
        if objective and objective.needed then
            objective.needed = objective.needed - 1
        end
    end)

    mob:addListener('WEAPONSKILL_TAKE', 'ROGUELITE_WEAPONSKILL', function(user, target)
        local run = xi.roguelite.runs[playerId]
        if run then
            xi.roguelite.checkWeaponskill(run, target)
        end
    end)

    -- With pets and some spells the damage of a skillchain comes after everything else
    mob:addListener('SKILLCHAIN_TAKE', 'ROGUELITE_SKILLCHAIN', function(attacker, target)
        local run = xi.roguelite.runs[playerId]
        if run then
            xi.roguelite.checkFinish(run, target)
            xi.roguelite.rewardSkillchain(GetPlayerByID(playerId), run)
        end
    end)

    mob:addListener('MAGIC_TAKE', 'ROGUELITE_MAGIC', function(target, caster, spell, action)
        local run = xi.roguelite.runs[playerId]
        if run then
            xi.roguelite.checkSpell(run, target, caster, spell)
            xi.roguelite.rewardMagicBurst(run, target, caster, spell, action)
        end
    end)

    return mob
end

-- An ordinary enemy of the zone, some steps away from a spot
local function spawnOrdinary(player, plan, spot, distance, angle, enemyGroup, changes)
    local area  = plan.area
    local names = changes and changes.names or area.easy

    if
        names == area.easy and
        plan.room.hard and
        math.randomInt(1, #area.easy + #area.hard) > #area.easy
    then
        names = area.hard
    end

    local kind = names[math.randomInt(1, #names)]
    if type(kind) == 'string' then
        kind = { template = kind }
    end

    return spawnEnemy(player,
    {
        canDrop  = true,
        area     = area,
        zone     = kind.zone or area.zone,
        template = kind.template,
        name     = changes and changes.name,
        spot     = spot,
        distance = distance,
        angle    = angle,
        levels   = changes and changes.levels or plan.room.levels,
        group    = enemyGroup,
    })
end

xi.roguelite.spawnOrdinary = spawnOrdinary

-- A stronger enemy with a name, for a bonus objective. It waits until someone attacks it.
---@param player CBaseEntity
---@param plan table
---@param name string
---@param levelsAbove integer
---@param hpFactor number
---@return CBaseEntity?
xi.roguelite.spawnBounty = function(player, plan, name, levelsAbove, hpFactor)
    local level   = plan.room.levels[2] + levelsAbove
    local spots   = plan.spots or plan.area.spots
    local spot    = spots[math.randomInt(1, #spots)]
    local changes = { name = name, levels = { level, level } }
    local mob     = spawnOrdinary(player, plan, spot, packDistance, math.randomFloat(0, 2 * math.pi), group.BONUS, changes)
    if mob then
        mob:setMobMod(xi.mobMod.NO_AGGRO, 1)
        mob:setMaxHP(math.floor(mob:getBaseHP() * hpFactor))
        mob:setHP(mob:getMaxHP())
    end

    return mob
end

-- Enemies give less EXP to each member of a larger party. An objective is worth the same for all, as for a party of three.
local function shareObjectiveExp(player, mob)
    local size  = math.max(basePartySize, #getMembers(player))
    local ratio = xi.experiencePoints.getExperienceShare(basePartySize, false) / xi.experiencePoints.getExperienceShare(size, false)
    mob:setMobMod(xi.mobMod.EXP_BONUS, math.floor((100 + mob:getMobMod(xi.mobMod.EXP_BONUS)) * ratio + 0.5) - 100)
end

-- The main objective of an open area, or a side objective
local function makeNotorious(player, run, room, enemy, id, spot)
    local isMain = id == group.MAIN
    local name   = enemy.name or getDisplayName(enemy.template)
    local mob    = spawnEnemy(player,
    {
        zone     = enemy.zone,
        template = enemy.template,
        name     = enemy.name,
        spot     = spot,
        levels   = isMain and { room.mainLevel, room.mainLevel } or room.sideLevels,
        group    = id,
    })

    if not mob then
        return
    end

    mob:setMaxHP(isMain and room.mainHP or room.sideHP)
    mob:setHP(mob:getMaxHP())
    shareObjectiveExp(player, mob)

    local objective = { text = string.format('Defeat %s', name) }
    if isMain then
        mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, room.mainDamage)
    else
        objective.reward = function(playerArg)
            xi.roguelite.dropCofferKey(playerArg, run, id, name)
        end
    end

    return objective
end

local spawnRoom =
{
    [xi.roguelite.roomType.SMALL] = function(player, run, plan)
        local room  = plan.room
        local spots = plan.spots
        local turn  = math.randomFloat(0, 2 * math.pi)

        for i = 0, room.enemies + xi.roguelite.spareEnemies - 1 do
            local pack  = math.floor(i / room.packSize)
            local round = math.floor(pack / #spots)
            local angle = turn + round * math.pi + (i % room.packSize) * 0.3 -- The next round stands across from the first
            local mob   = spawnOrdinary(player, plan, spots[pack % #spots + 1], packDistance, angle, group.MAIN)

            if mob and room.calm then
                mob:setMobMod(xi.mobMod.NO_AGGRO, 1)
            end

            if mob and room.enemyHP then
                mob:setMaxHP(math.floor(mob:getBaseHP() * room.enemyHP / 100)) -- What the family has more or less comes on top
                mob:setHP(mob:getMaxHP())
                mob:addMod(xi.mod.ATTP, room.enemyAttack)
            end
        end

        run.objectives[group.MAIN] = { text = string.format('Defeat %d enemies', room.enemies), needed = room.enemies }
    end,

    [xi.roguelite.roomType.OPEN] = function(player, run, plan)
        local room      = plan.room
        local area      = plan.area
        local spots     = getFarPlaces(plan, area.spots)
        local notorious = { unpack(area.notorious[room.notorious]) }
        local kinds     = xi.roguelite.planSides()

        for i = 0, sideObjectives do
            local isMain    = i == 0
            local id        = isMain and group.MAIN or group.SIDE + i - 1
            local spot      = isMain and plan.objective or table.remove(spots)
            local make      = not isMain and xi.roguelite.sideMakers[kinds[i]]
            local objective = make and make(player, run, plan, id, spot)
            if not objective then
                objective = makeNotorious(player, run, room, table.remove(notorious, math.randomInt(1, #notorious)), id, spot)
            end

            if objective then
                objective.spot     = spot
                objective.points   = not isMain and room.optional or nil
                objective.exp      = not isMain and room.sideExp or nil
                run.objectives[id] = objective
            end
        end

        xi.roguelite.restoreSides(player, run)

        -- The loners come first, and the wilds would be too close together for them. Not all wilds may get an enemy, but
        -- without one at each spot a corner of the area could be empty.
        for _, spot in ipairs(getFarPlaces(plan, area.wilds or {})) do
            table.insert(spots, spot)
        end

        -- Two guards for the main objective, the others are on the way
        for i = 1, area.enemies or room.enemies do
            if i <= 2 then
                spawnOrdinary(player, plan, plan.objective, 4, i * math.pi, group.OTHERS)
            else
                -- Once every spot has one, more join them
                local round   = math.floor((i - 3) / #spots)
                local changes = area.loners and i - 2 <= area.loners.amount and { names = area.loners.names } or nil
                spawnOrdinary(player, plan, spots[(i - 3) % #spots + 1], round * packDistance, math.randomFloat(0, 2 * math.pi), group.OTHERS, changes)
            end
        end
    end,

    -- run.form is what comes back in place of a boss that fell
    [xi.roguelite.roomType.MINI_BOSS] = function(player, run, plan)
        local room    = plan.room
        local boss    = run.form or xi.roguelite.bosses[plan.boss]
        local hp      = room.bossHP * (1 + (room.hpPerExtra or xi.roguelite.bossHPPerExtra) * math.max(0, #getMembers(player) - basePartySize))
        local enemies = xi.roguelite.listBossEnemies(player, boss, plan.area.zone)
        local mobs    = {}
        local needed  = 0

        run.form = boss.nextForm

        local x, y, z, rotation = unpack(plan.area.spots[1])

        for i, kind in ipairs(enemies) do
            local mob = spawnEnemy(player,
            {
                area                = plan.area,
                zone                = kind.zone,
                template            = kind.template,
                key                 = kind.key,
                look                = kind.look,
                name                = kind.name,
                spot                = plan.area.spots[1],
                distance            = #enemies > 1 and bossDistance or nil, -- One alone stands at the center
                angle               = i / #enemies * 2 * math.pi,
                levels              = room.levels,
                group               = kind.isPet and group.OTHERS or group.MAIN,
                mixins              = kind.mixins,
                onMobEngage         = kind.onMobEngage,
                onAdditionalEffect  = kind.onAdditionalEffect,
                onMobSpellChoose    = kind.onMobSpellChoose,
                onMobMobskillChoose = kind.onMobMobskillChoose,
            })

            if mob then
                -- They wait in the middle of the arena, and look at the entrance
                local isAlone = #enemies == 1 or boss.givesUp and not kind.isPet
                local pos     = isAlone and { x = x, y = y, z = z } or mob:getPos()
                mob:setSpawn(pos.x, pos.y, pos.z, rotation)
                mob:setPos(pos.x, pos.y, pos.z, rotation)
                mob:clearPath() -- Some start to wander as they spawn
                mob:setRoamFlags(xi.roamFlag.SCRIPTED)
                mob:setMobMod(xi.mobMod.ROAM_RESET_FACING, 1)
                mob:setMobMod(xi.mobMod.NO_AGGRO, 1)

                xi.roguelite.prepareBoss(mob, boss, kind, hp)
                xi.companion.roles.markBoss(mob)
                table.insert(mobs, mob)
                if kind.isPet then
                    xi.roguelite.givePet(mobs[1], mob)
                else
                    shareObjectiveExp(player, mob)
                    needed = needed + 1
                end
            end
        end

        if #mobs == 0 then
            return
        end

        run.givesUp = boss.givesUp
        run.objectives[group.MAIN] = { text = boss.text }
        if #mobs > 1 then
            run.objectives[group.MAIN].needed = needed
            xi.roguelite.linkBosses(mobs)
        end

        if boss.isForm then
            xi.roguelite.sendBoss(mobs[1], player)
        end
    end,
}

spawnRoom[xi.roguelite.roomType.BOSS] = spawnRoom[xi.roguelite.roomType.MINI_BOSS]

-- Returns the enemies of each group that are left, and removes the zone's own ones and those of runs that are over
local function sweep(player)
    local place    = player:getInstance() or player:getZone()
    local playerId = player:getID()
    local left     = {}

    for _, mob in pairs(place:getMobs()) do
        if mob:isSpawned() and mob:isAlive() then
            local owner = mob:getLocalVar(runVar)
            if owner == playerId then
                local mobGroup = mob:getLocalVar(groupVar)
                left[mobGroup] = left[mobGroup] or {}
                table.insert(left[mobGroup], mob)
            elseif not xi.roguelite.runs[owner] or not GetPlayerByID(owner) then
                DespawnMob(mob:getID(), player:getInstance())
            end
        end
    end

    return left
end

-- Nothing in an open area attacks first, until the player leaves the start. The bonus enemy never does.
local function setCalm(player, isCalm)
    for id, enemies in pairs(sweep(player)) do
        for _, mob in ipairs(id ~= group.BONUS and enemies or {}) do
            mob:setMobMod(xi.mobMod.NO_AGGRO, isCalm and 1 or 0)
        end
    end
end

-- Leaves nothing to fight
local function removeEnemies(player)
    for _, enemies in pairs(sweep(player)) do
        for _, mob in ipairs(enemies) do
            DespawnMob(mob:getID(), player:getInstance())
        end
    end
end

-----------------------------------
-- The zone's own life
-----------------------------------

-- Nothing of the zone itself is there during a run: no enemies that come back, and nothing to touch. Doors stay,
-- because they are a part of the walls. Private zones have neither.
local function quietZone(player)
    if player:getInstance() then
        return
    end

    local zone  = player:getZone()
    local quiet = quietZones[player:getID()] or { zone = zone, npcs = {} }

    quietZones[player:getID()] = quiet
    zone:pauseRespawns(true)

    for _, npc in pairs(zone:getNPCs()) do
        local name = npc:getName()
        if
            npc:getStatus() == xi.status.NORMAL and
            not string.find(name, '^_') and
            not string.find(name, '^DE_') -- Made by scripts, such as the crystal
        then
            npc:setStatus(xi.status.DISAPPEAR)
            table.insert(quiet.npcs, npc)
        end
    end
end

-- Only once the player is gone, who would see everything come back
---@param playerId integer
xi.roguelite.wakeZone = function(playerId)
    local quiet = quietZones[playerId]
    if not quiet then
        return
    end

    quietZones[playerId] = nil
    quiet.zone:pauseRespawns(false)

    for _, npc in ipairs(quiet.npcs) do
        npc:setStatus(xi.status.NORMAL)
    end
end

-----------------------------------
-- Moving between rooms
-----------------------------------

local function goToRoom(player, run)
    local plan = run.plans[run.room]

    if plan.area.instance then
        -- The server answers with onInstanceCreatedCallback
        player:createInstance(plan.area.zone, plan.area.instance)
        return
    end

    local x, y, z, rotation = unpack(plan.start)
    player:setPos(x, y, z, rotation, plan.area.zone)
end

-- Shared by the instance scripts of the rooms
xi.roguelite.onInstanceCreatedCallback = function(player, instance)
    local run = xi.roguelite.runs[player:getID()]
    if not instance or not run then
        return
    end

    instance:setEntryPos(unpack(run.plans[run.room].start))
    player:setInstance(instance)
    player:setPos(0, 0, 0, 0, instance:getZone():getID())
end

-- Starts a run or opens the start menu, as soon as the player can use it. Leaving the zone stops this, and the next
-- zone tries again.
local function offerRun(player)
    player:timer(offerMs, function(playerArg)
        local playerId = playerArg:getID()
        local offer    = xi.roguelite.offers[playerId]
        if not offer or xi.roguelite.runs[playerId] then
            return
        end

        if playerArg:isDead() or playerArg:hasEnmity() or playerArg:isInEvent() then
            offerRun(playerArg)
            return
        end

        xi.roguelite.offers[playerId] = nil
        if playerArg:getCharVar(xi.roguelite.startVar) == 1 then
            playerArg:setCharVar(xi.roguelite.startVar, 0)
            if xi.roguelite.startWithParty(playerArg) then
                return
            end

            xi.roguelite.updateWindow(playerArg, nil, {})
        end

        xi.roguelite.openStartMenu(playerArg, offer == 'again')
    end)
end

-- From here on nothing can change what the run earned, and leaving the game is safe
local function settleRun(player, run, won)
    if run.firstRun then
        local missing = firstRunMerits - (player:getRogueliteMerits() or 0)
        if missing > 0 then
            player:addRogueliteMerits(missing)
            run.merits = run.merits + missing
        end
    end

    run.state   = state.RESULTS
    run.visit   = run.visit + 1 -- Ends the ticks of this room
    run.results =
    {
        won     = won,
        cleared = run.cleared,
        zones   = #run.plans,
        points  = run.points,
        merits  = run.merits,
        kills   = run.kills,
        seconds = GetSystemTime() - run.started,
    }

    player:setCharVar(roomVar, 0)
    player:printToPlayer(string.format('This run earned %d job points for each job in your party, and %d merits.', run.points, run.merits), xi.msg.channel.SYSTEM_3)
    player:printToPlayer('Spend them on the UPGRADES page of the launcher.', xi.msg.channel.SYSTEM_3)
end

local function setFirstLevel(member)
    member:setLevel(1)
    member:delExp(expToNextLevel[1] - 1) -- setLevel fills the bar
end

-- The levels of a run end with it. The companions arrive a little after the player.
local function resetLevels(player, ticks)
    local run = xi.roguelite.runs[player:getID()]
    if run and run.state ~= state.RESULTS then
        return -- The next one began
    end

    for _, member in ipairs(getMembers(player)) do
        if member:getMainLvl() > 1 then
            setFirstLevel(member)
        end
    end

    if ticks > 0 then
        player:timer(tickMs, function(playerArg)
            resetLevels(playerArg, ticks - 1)
        end)
    end
end

-- Forgets the run. Everyone is left with their starting gear.
local function closeRun(player)
    local run  = xi.roguelite.runs[player:getID()]
    local rank = player:getRogueliteUpgrades().starting_gear
    for _, member in ipairs(getMembers(player)) do
        if run then
            xi.roguelite.returnSupportJob(member, run)
        end

        xi.roguelite.startOver(member, rank)
    end

    player:printToPlayer('Your bag was emptied, and you have your starting gear again.', xi.msg.channel.SYSTEM_3)

    xi.roguelite.runs[player:getID()]   = nil
    xi.roguelite.offers[player:getID()] = 'again'
    player:setCharVar(roomVar, 0)
    player:setLocalVar(closedVar, 0)
    player:setGil(0)
end

-- The run window sends this with its button, and the menu for players without it does the same
---@param player CBaseEntity
---@return boolean success
xi.roguelite.confirmResults = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.state ~= state.RESULTS then
        return false
    end

    closeRun(player)
    player:delStatusEffectSilent(xi.effect.BIND)

    if run.isHome then
        xi.roguelite.updateWindow(player, nil, {})
        offerRun(player)
        return true
    end

    local back = run.back
    player:setPos(back.x, back.y, back.z, back.rot, back.zone)

    return true
end

local jeuno = set{ xi.zone.RULUDE_GARDENS, xi.zone.UPPER_JEUNO, xi.zone.LOWER_JEUNO, xi.zone.PORT_JEUNO }

-- The launcher sets it on the character that it makes for the player. Others can use the towns as in the original game.
local characterVar = '[Run]Character'

-- Nobody prepares for a run in town. The server asks before the player enters a Mog House.
---@param player CBaseEntity
---@return boolean refused
xi.roguelite.refuseMogHouse = function(player)
    if player:getCharVar(characterVar) == 0 then
        return false
    end

    player:printToPlayer('The Mog House is closed. Type !run start to begin a run.', xi.msg.channel.SYSTEM_3)

    return true
end

-- The server asks before the player walks into another zone. A run is the only way out of Jeuno, but not out of other places.
---@param player CBaseEntity
---@param zoneId xi.zone Where the way leads
---@return boolean refused
xi.roguelite.refuseExit = function(player, zoneId)
    if
        not jeuno[player:getZoneID()] or
        jeuno[zoneId] or
        player:getCharVar(characterVar) == 0
    then
        return false
    end

    player:printToPlayer('The way out of Jeuno is closed. Type !run start to begin a run.', xi.msg.channel.SYSTEM_3)

    return true
end

-- The server asks before the player talks or trades to somebody. A few rooms of a run are in cities, with NPCs of their own.
---@param player CBaseEntity
---@return boolean refused
xi.roguelite.refuseNpc = function(player)
    if
        bit.band(player:getZone():getTypeMask(), xi.zoneType.CITY) == 0 or
        xi.roguelite.runs[player:getID()] or
        player:getCharVar(characterVar) == 0
    then
        return false
    end

    player:printToPlayer('The people and shops of the cities are closed. Type !run start to begin a run.', xi.msg.channel.SYSTEM_3)

    return true
end

---@param player CBaseEntity
xi.roguelite.openResultsMenu = function(player)
    local results = xi.roguelite.runs[player:getID()].results

    player:printToPlayer(string.format('%s Zones completed: %d of %d. Enemies defeated: %d. Time: %d:%02d.', results.won and 'You completed the run!' or 'The run is over.', results.cleared, results.zones, results.kills, math.floor(results.seconds / 60), results.seconds % 60), xi.msg.channel.SYSTEM_3)
    player:customMenu({
        title   = 'The run is over',
        options = { { 'Finish', xi.roguelite.confirmResults } },

        onCancelled = function(playerArg)
            playerArg:printToPlayer('Type !run finish when you are ready.', xi.msg.channel.SYSTEM_3)
        end,
    })
end

-- The player stands still and nothing is left to fight, until they are done reading
local function showResults(player, run)
    removeEnemies(player)
    player:disengage()

    -- Zoning brings the music of the zone back
    if run.results.won and not run.isHome then
        for _, slot in ipairs({ xi.musicSlot.ZONE_DAY, xi.musicSlot.ZONE_NIGHT, xi.musicSlot.COMBAT_SOLO, xi.musicSlot.COMBAT_PARTY }) do
            player:changeMusic(slot, xi.roguelite.victoryMusic)
        end
    end

    -- Without a duration, this effect ends after a second
    player:addStatusEffect(xi.effect.BIND, { duration = resultsBind, icon = 0, origin = player, flag = bit.bor(xi.effectFlag.LOGOUT, xi.effectFlag.ON_ZONE), silent = true })

    local visit = run.visit
    local ticks = 0
    local function check(playerArg)
        if xi.roguelite.runs[playerArg:getID()] ~= run or run.visit ~= visit then
            return
        end

        -- The window connects a little after a zone was loaded
        ticks = ticks + 1
        xi.roguelite.updateWindow(playerArg, run, {})
        if ticks == resultsTicks and playerArg:getLocalVar('RogueliteWindow') == 0 then
            xi.roguelite.openResultsMenu(playerArg)
        end

        playerArg:timer(tickMs, check)
    end

    check(player)
end

local function loseRun(player, run)
    player:printToPlayer(string.format('Your party was defeated in zone %d of %d. The run is over.', run.room, #run.plans), xi.msg.channel.SYSTEM_3)
    settleRun(player, run, false)

    -- The companions are somebody new after the way home
    for _, member in ipairs(getMembers(player)) do
        xi.roguelite.takeKit(member)
    end
end

-- Ends the run early, and shows what it earned
---@param player CBaseEntity
xi.roguelite.endRun = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.state == state.RESULTS then
        return
    end

    settleRun(player, run, run.cleared >= #run.plans)

    if player:isDead() then
        player:returnToHomePoint() -- The results are shown there
        return
    end

    showResults(player, run)
end

---@param player CBaseEntity
---@return boolean success
xi.roguelite.nextRoom = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if
        not run or
        run.state ~= state.CLEARED or
        run.expOwed or
        player:isDead()
    then
        return false
    end

    if run.room >= #run.plans then
        xi.roguelite.endRun(player)
        return true
    end

    run.keptHealth = {}
    for _, member in ipairs(getMembers(player)) do
        run.keptHealth[member:getID()] = { hp = member:getHP(), mp = member:getMP() }
    end

    run.room       = run.room + 1
    run.state      = state.TRAVEL
    run.objectives = {}
    run.givesUp    = nil
    run.form       = nil
    run.visit      = run.visit + 1 -- Ends the ticks of this room
    player:setCharVar(roomVar, run.room)
    xi.roguelite.useNextBoss(player, run)
    xi.roguelite.updateWindow(player, run, {}) -- Without the objectives of this room
    goToRoom(player, run)

    return true
end

-----------------------------------
-- In a room
-----------------------------------

-- How far away the nearest of these enemies is, and in which direction
---@param player CBaseEntity
---@param enemies CBaseEntity[]?
---@return integer? distance
---@return string? point
xi.roguelite.findNearest = function(player, enemies)
    local from = player:getPos()
    local nearest, distance
    for _, mob in ipairs(enemies or {}) do
        local mobDistance = player:checkDistance(mob)
        if not distance or mobDistance < distance then
            nearest  = mob:getPos()
            distance = mobDistance
        end
    end

    if not nearest then
        return
    end

    -- x grows to the east and z to the north
    local angle = math.atan2(nearest.x - from.x, nearest.z - from.z)

    return math.floor(distance), compass[math.floor(angle / (math.pi / 4) + 0.5) % 8 + 1]
end

-- Tells how to get to the nearest enemy of an objective
local function describe(player, run, left, id)
    local objective = run.objectives[id]
    local enemies   = xi.roguelite.getGoals(run, left, id)
    if objective.done then
        return string.format('%s: done.', objective.text)
    end

    if objective.failed then
        return string.format('%s: failed.', objective.text)
    end

    local distance, point = xi.roguelite.findNearest(player, enemies)
    if not distance then
        return string.format('%s.', objective.text)
    end

    if objective.isWaiting then
        return string.format('%s: %d yalms to the %s.', objective.text, distance, point)
    end

    return string.format('%s: %d left, the nearest is %d yalms to the %s.', objective.text, objective.needed or #enemies, distance, point)
end

---@param player CBaseEntity
xi.roguelite.printStatus = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if not run then
        player:printToPlayer('You are not in a run. Start one with !run start')
        return
    end

    player:printToPlayer(string.format('Zone %d of %d. This run earned %d job points for each job and %d merits.', run.room, #run.plans, run.points, run.merits), xi.msg.channel.SYSTEM_3)

    local owned = {}
    for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
        if run.copies[upgrade.id] then
            table.insert(owned, string.format('%s x%d', upgrade.name, run.copies[upgrade.id]))
        end
    end

    if #owned > 0 then
        player:printToPlayer(string.format('Upgrades: %s.', table.concat(owned, ', ')), xi.msg.channel.SYSTEM_3)
    end

    if run.state == state.TRAVEL then
        return
    end

    local left = sweep(player)
    for id = group.MAIN, table.maxn(run.objectives) do
        local objective = id ~= group.BONUS and run.objectives[id]
        if objective and objective.points then
            player:printToPlayer(string.format('Bonus objective (%d job points): %s', objective.points, describe(player, run, left, id)), xi.msg.channel.SYSTEM_3)
        elseif objective then
            player:printToPlayer(describe(player, run, left, id), xi.msg.channel.SYSTEM_3)
        end
    end

    local bonus = run.objectives[group.BONUS]
    if bonus then
        player:printToPlayer(string.format('Bonus objective: %s', describe(player, run, left, group.BONUS)), xi.msg.channel.SYSTEM_3)
    end

    if run.state == state.FIGHT then
        player:printToPlayer(string.format('Time: %s of %s for the speed bonus.', xi.roguelite.formatTime(xi.roguelite.getElapsed(run)), xi.roguelite.formatTime(run.clock.limit)), xi.msg.channel.SYSTEM_3)
    end

    if run.state == state.CLEARED then
        player:printToPlayer('This zone is completed. Touch the crystal, or type !run next to go on.', xi.msg.channel.SYSTEM_3)
    end
end

---@param player CBaseEntity
xi.roguelite.openMenu = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.state ~= state.CLEARED then
        return
    end

    local stay =
    {
        'Stay a while',
        function()
        end,
    }

    local options =
    {
        stay,
        { 'Continue to the next zone', xi.roguelite.nextRoom },
        { 'End the run, and keep what it earned', xi.roguelite.endRun },
    }

    if run.room >= #run.plans then
        options =
        {
            stay,
            { 'Finish the run', xi.roguelite.nextRoom },
        }
    end

    if #run.found > 0 then
        table.insert(options, { 'Change companion gear', xi.roguelite.openGear })
    end

    for _, chest in ipairs(run.gearChests) do
        if chest.visit == run.visit and not chest.taken then
            player:printToPlayer('There is still a gear chest here. It is lost when you leave.', xi.msg.channel.SYSTEM_3)
            break
        end
    end

    for _, chest in ipairs(run.chests) do
        if chest.visit == run.visit and not chest.taken then
            player:printToPlayer('There is still a reward to choose here. It is lost when you leave.', xi.msg.channel.SYSTEM_3)
            break
        end
    end

    for _, objective in pairs(run.objectives) do
        if objective.hasKey and objective.isWaiting then
            player:printToPlayer('You still have a coffer key. It is lost when you leave.', xi.msg.channel.SYSTEM_3)
            break
        end
    end

    local captive = run.plans[run.room].captive
    if captive and captive.isFree and not captive.hasTaught then
        player:printToPlayer(string.format('%s can still teach a support job here.', xi.roguelite.bosses[captive.boss].name), xi.msg.channel.SYSTEM_3)
    end

    -- Staying is first, so that nobody leaves by pressing a button too often
    player:customMenu({
        title   = string.format('Zone %d of %d is completed', run.room, #run.plans),
        options = options,
    })
end

local function applyChestUpgrade(member, upgrade, copies)
    for mod, value in pairs(upgrade.mods or {}) do
        member:addMod(mod, value * copies)
    end

    member:updateHealth()
end

-- Purchased merit upgrades, and those from chests. A zone change makes everyone anew, so nothing has to be taken away again.
local function prepareMember(member, run)
    member:setLocalVar(preparedVar, 1)
    xi.roguelite.prepareSupportJob(member, run)

    -- A new entity has no bonuses yet. The kit depends on Dual Wield.
    run.jobBonuses[member:getID()] = nil
    run.boonMods[member:getID()]   = nil
    xi.roguelite.updateJobBonuses(member, run)

    if not run.kits[member:getID()] then
        run.kits[member:getID()] = true
        local isComplete = xi.roguelite.giveKit(member, run.upgrades.starting_gear)
        if not isComplete and not member:isCompanion() then
            member:printToPlayer('Your bag has no room for all of the starting gear.', xi.msg.channel.SYSTEM_3)
        end
    end

    xi.roguelite.teachWeaponSkills(member, run.upgrades)
    member:addMod(xi.mod.RECYCLE, 100) -- Ammunition never runs out

    for upgrade, rank in pairs(run.upgrades) do
        local bonus = xi.roguelite.upgradeMods[upgrade]
        if bonus then
            member:addMod(bonus[1], bonus[2] * rank)
        end
    end

    member:addMod(xi.mod.EXP_BONUS, xi.roguelite.enemyExp + xi.roguelite.expPerRoom * (run.room - 1))

    for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
        applyChestUpgrade(member, upgrade, run.copies[upgrade.id] or 0)
    end

    xi.roguelite.updateJobBonuses(member, run)

    -- Everyone starts a run in full health, and has to rest after that. The game cuts HP and MP to what they would be
    -- without the bonuses when it loads somebody, so those from before the way are given again.
    if member:isAlive() and run.state == state.TRAVEL then
        local kept = run.keptHealth[member:getID()] or {}
        member:setHP(math.min(kept.hp or member:getMaxHP(), member:getMaxHP()))
        member:setMP(math.min(kept.mp or member:getMaxMP(), member:getMaxMP()))

        -- TP is kept between rooms, but not from before the run
        local keptTP = run.room > 1 and member:getTP() or 0
        member:setTP(math.max(keptTP, math.min(maxTP, 1000 * (run.copies.flying_start or 0))))
    end
end

---@param seconds integer
---@return string
xi.roguelite.formatTime = function(seconds)
    return string.format('%d:%02d', math.floor(seconds / 60), seconds % 60)
end

-- How long the party has been busy with this room. The clock stops with the main objective.
---@param run table
---@return integer seconds
xi.roguelite.getElapsed = function(run)
    return (run.clock.stopped or GetSystemTime()) - run.clock.started
end

-- Pays for the time that is left. Being slow costs nothing.
local function stopClock(player, run, room)
    run.clock.stopped = GetSystemTime()

    local limit   = run.clock.limit
    local elapsed = xi.roguelite.getElapsed(run)
    local left    = math.floor(math.max(limit - elapsed, 0) * 100 / limit)
    local points  = math.floor(room.points * math.min(left, xi.roguelite.zoneTime.mostBonus) / 100)
    if points == 0 then
        player:printToPlayer(string.format('Time: %s. The speed bonus was for less than %s.', xi.roguelite.formatTime(elapsed), xi.roguelite.formatTime(limit)), xi.msg.channel.SYSTEM_3)
        return
    end

    payPoints(player, run, points)
    player:printToPlayer(string.format('Time: %s of %s. Speed bonus: %d more job points for each job in your party.', xi.roguelite.formatTime(elapsed), xi.roguelite.formatTime(limit), points), xi.msg.channel.SYSTEM_3)
end

local function clearRoom(player, run)
    local room = run.plans[run.room].room
    local boss = xi.roguelite.bosses[run.plans[run.room].boss]

    run.state   = state.CLEARED
    run.cleared = run.cleared + 1
    run.expOwed = true
    run.expPaid = false
    run.merits  = run.merits + room.merits
    player:addRogueliteMerits(room.merits)
    payPoints(player, run, room.points)

    if
        room.type == xi.roguelite.roomType.BOSS and
        player:addRogueliteUpgrade('chapter_1')
    then
        run.merits = run.merits + xi.roguelite.firstWinMerits
        player:addRogueliteMerits(xi.roguelite.firstWinMerits)
        player:printToPlayer(string.format('Your first win of chapter 1! That is %d more merits, once.', xi.roguelite.firstWinMerits), xi.msg.channel.SYSTEM_3)
    end

    if run.room >= #run.plans then
        xi.roguelite.showBanner(player, 'RUN COMPLETE!')
    else
        player:printToPlayer(string.format('%d gil for completing the zone.', xi.roguelite.earnGil(player, run, xi.roguelite.gil.room[room.type])), xi.msg.channel.SYSTEM_3)
    end

    player:printToPlayer(string.format('Zone %d of %d is completed! %d job points for each job in your party, and %d merits.', run.room, #run.plans, room.points, room.merits), xi.msg.channel.SYSTEM_3)
    stopClock(player, run, room)

    if boss and boss.master then
        xi.roguelite.winSupportJob(player, boss)
    end
end

-----------------------------------
-- After a room
-----------------------------------

-- Places around the player that can be walked to, so nothing ends up in a wall
local function getSpots(player, amount)
    local pos  = player:getPos()
    local open = {}
    for i = 0, 7 do
        local spot = GetFurthestValidPosition(player, campDistance, i * math.pi / 4)
        if
            spot and
            math.abs(spot.y - pos.y) < 2 and
            math.sqrt((spot.x - pos.x) ^ 2 + (spot.z - pos.z) ^ 2) > campDistance - 1
        then
            table.insert(open, spot)
        end
    end

    local spots = {}
    for i = 1, amount do
        table.insert(spots, open[math.floor((i - 1) * #open / amount) + 1] or pos)
    end

    return spots
end

-- What is where after a room. Only a boss arena has places for a master.
local campPlace =
{
    BOON_CHEST = 1,
    CRYSTAL    = 2,
    GEAR_CHEST = 3,
    SELLER     = 4,
    SMITH      = 5,
    MASTER     = 6,
}

-- A ring around the middle of a boss arena, wherever the boss fell
---@param area table From xi.roguelite.areas
---@return table[] spots By campPlace
xi.roguelite.getArenaSpots = function(area)
    local x, y, z = unpack(area.spots[1])
    local spots   = {}
    for i = 0, campPlace.MASTER - 1 do
        local angle = 2 * math.pi * i / campPlace.MASTER
        table.insert(spots,
        {
            x   = x + campDistance * math.cos(angle),
            y   = y,
            z   = z + campDistance * math.sin(angle),
            rot = math.floor(128 - angle * 128 / math.pi) % 256, -- Towards the middle
        })
    end

    return spots
end

-- An NPC that is gone with the player, so that a later run doesn't find it
local function placeNpc(player, npcInfo, spot)
    local place = player:getInstance() or player:getZone()
    local npc   = place:insertDynamicEntity({
        objtype    = xi.objType.NPC,
        name       = npcInfo.name,
        packetName = npcInfo.packetName,
        look       = npcInfo.look,
        x          = spot.x,
        y          = spot.y,
        z          = spot.z,
        rotation   = spot.rot or player:getPos().rot,
        onTrigger  = npcInfo.onTrigger,

        releaseIdOnDisappear = npcInfo.isScenery,
    })

    if not npc then
        return
    end

    local playerId = player:getID()
    local zoneId   = player:getZoneID()
    local visit    = xi.roguelite.runs[playerId].visit
    local function check(npcArg)
        local run   = xi.roguelite.runs[playerId]
        local owner = GetPlayerByID(playerId)
        if run and run.visit == visit and owner and owner:getZoneID() == zoneId then
            npcArg:timer(5000, check)
        else
            npcArg:setStatus(xi.status.DISAPPEAR)
        end
    end

    npc:timer(5000, check)

    return npc
end

xi.roguelite.placeNpc = placeNpc

local function rollRarity(odds)
    local roll = math.randomInt(1, 100)
    if roll <= odds.legendary then
        return xi.roguelite.rarity.LEGENDARY
    elseif roll <= odds.legendary + odds.rare then
        return xi.roguelite.rarity.RARE
    end

    return xi.roguelite.rarity.COMMON
end

-- Different upgrades that the party has a use for
---@param player CBaseEntity
---@param run table
---@param odds table From xi.roguelite.chestOdds
---@return table[]
xi.roguelite.rollChest = function(player, run, odds)
    local hasMP      = false
    local hasShooter = false
    for _, member in ipairs(getMembers(player)) do
        hasMP      = hasMP or member:getMaxMP() > 0
        hasShooter = hasShooter or utils.contains(member:getMainJob(), xi.roguelite.shooterJobs)
    end

    local pools = { {}, {}, {} }
    for _, upgrade in ipairs(xi.roguelite.chestUpgrades) do
        if
            (hasMP or not upgrade.needsMP) and
            (hasShooter or not upgrade.needsShooter) and
            (run.copies[upgrade.id] or 0) < (upgrade.most or math.huge)
        then
            table.insert(pools[upgrade.rarity], upgrade)
        end
    end

    local options = {}
    local amount  = xi.roguelite.chestOptions + (run.upgrades.chest_options or 0) + (run.copies.treasure_sense or 0)
    for _ = 1, math.min(amount, xi.roguelite.maxChestOptions) do
        local pool = pools[rollRarity(odds)]
        if #pool == 0 then
            pool = pools[xi.roguelite.rarity.COMMON]
        end

        table.insert(options, table.remove(pool, math.randomInt(1, #pool)))
    end

    return options
end

-- The choice counts at once, and in every later room
---@param player CBaseEntity
---@param chest table
---@param upgrade table
---@return boolean success
xi.roguelite.takeUpgrade = function(player, chest, upgrade)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.visit ~= chest.visit or chest.taken then
        return false
    end

    if chest.npc then
        chest.npc:setStatus(xi.status.DISAPPEAR)
        chest.npc = nil
    end

    chest.taken = true
    if upgrade.id == 'gil' then
        player:printToPlayer(string.format('Your party gains %d gil.', xi.roguelite.earnGil(player, run, xi.roguelite.gil.boon)), xi.msg.channel.SYSTEM_3)
        return true
    end

    if upgrade.item then
        xi.roguelite.findAttachment(player, upgrade)
        return true
    end

    local text             = xi.roguelite.describeUpgrade(run, upgrade)
    run.copies[upgrade.id] = (run.copies[upgrade.id] or 0) + 1

    for _, member in ipairs(getMembers(player)) do
        applyChestUpgrade(member, upgrade, 1)
        if upgrade.id == 'encore' then
            member:resetRecasts()
        end
    end

    player:printToPlayer(string.format('Your party gains %s: %s.', upgrade.name, text), xi.msg.channel.SYSTEM_3)

    return true
end

-- The boons, and gil in place of one while there is still a shop to come. Attachments come without gil.
---@param run table
---@param chest table
---@return table[]
xi.roguelite.getOptions = function(run, chest)
    local options = { unpack(chest.options) }
    if run.room < #run.plans and not chest.hasAttachments then
        table.insert(options, xi.roguelite.getGilBoon(run))
    end

    return options
end

-- What the run window does with a click on an option
---@param player CBaseEntity
---@param chestIndex integer
---@param optionIndex integer
---@return boolean success
xi.roguelite.pickUpgrade = function(player, chestIndex, optionIndex)
    local run     = xi.roguelite.runs[player:getID()]
    local chest   = run and run.chests[chestIndex]
    local upgrade = chest and xi.roguelite.getOptions(run, chest)[optionIndex]
    if not upgrade then
        return false
    end

    return xi.roguelite.takeUpgrade(player, chest, upgrade)
end

---@param player CBaseEntity
---@param chest table
xi.roguelite.openChest = function(player, chest)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.visit ~= chest.visit or chest.taken then
        return
    end

    -- The next tick finds it, and then the run window knows it too
    if chest.isSecret then
        xi.roguelite.revealChest(run, chest)
        player:timer(tickMs * 2, function(playerArg)
            xi.roguelite.openChest(playerArg, chest)
        end)

        return
    end

    if xi.roguelite.showChest(player, run, chest) then
        return
    end

    local options =
    {
        {
            'Decide later',
            function()
            end,
        },
    }

    for _, upgrade in ipairs(xi.roguelite.getOptions(run, chest)) do
        player:printToPlayer(string.format('%s: %s.', upgrade.name, xi.roguelite.describeUpgrade(run, upgrade)), xi.msg.channel.SYSTEM_3)
        table.insert(options,
        {
            upgrade.name,
            function(playerArg)
                xi.roguelite.takeUpgrade(playerArg, chest, upgrade)
            end,
        })
    end

    player:customMenu({
        title   = chest.hasAttachments and 'Choose one for your automaton' or 'Choose one for the party',
        options = options,
    })
end

local function placeChest(player, run, odds, spot, isSecret)
    local chest =
    {
        visit    = run.visit,
        taken    = false,
        odds     = odds,
        options  = xi.roguelite.rollChest(player, run, odds),
        isSecret = isSecret,
    }

    if not isSecret then
        table.insert(run.chests, chest)
    end

    chest.npc = placeNpc(player,
    {
        name       = 'Run_Chest',
        packetName = isSecret and 'Hidden Coffer' or 'Boon Chest',
        look       = chestLook,
        onTrigger  = function(playerArg)
            xi.roguelite.openChest(playerArg, chest)
        end,
    }, spot)

    return chest
end

-- After a mini-boss, for a player with an automaton
local function placeAttachmentChest(player, run, spot)
    local chest = { visit = run.visit, taken = false, options = xi.roguelite.rollAttachments(player, run, xi.roguelite.attachmentOptions), hasAttachments = true }
    if #chest.options == 0 then
        return
    end

    table.insert(run.chests, chest)
    chest.npc = placeNpc(player,
    {
        name       = 'Run_Attachments',
        packetName = 'Attachment Chest',
        look       = chestLook,
        onTrigger  = function(playerArg)
            xi.roguelite.openChest(playerArg, chest)
        end,
    }, spot)
    player:printToPlayer('There is an attachment chest for your automaton as well!', xi.msg.channel.SYSTEM_3)
end

-- Nobody hears about this one until it is found
---@param player CBaseEntity
---@param run table
---@param spot number[]
---@return table chest
xi.roguelite.placeSecretChest = function(player, run, spot)
    return placeChest(player, run, xi.roguelite.chestOdds[xi.roguelite.roomType.SMALL], { x = spot[1], y = spot[2], z = spot[3] }, true)
end

---@param run table
---@param chest table
xi.roguelite.revealChest = function(run, chest)
    if chest.isSecret then
        chest.isSecret = false
        table.insert(run.chests, chest)
    end
end

-- One more to choose from
local function addOption(player, run, chest)
    if #chest.options >= xi.roguelite.maxChestOptions then
        return
    end

    -- All of a roll can already be in the chest
    for _ = 1, 20 do
        for _, upgrade in ipairs(xi.roguelite.rollChest(player, run, chest.odds)) do
            if not utils.contains(upgrade, chest.options) then
                table.insert(chest.options, upgrade)
                return
            end
        end
    end
end

---@param player CBaseEntity
---@param run table
---@param objective table
xi.roguelite.completeBonus = function(player, run, objective)
    objective.done = true
    xi.roguelite.showBanner(player, 'BONUS COMPLETE!')

    if objective.isReward then
        player:printToPlayer('You found the Hidden Coffer!', xi.msg.channel.SYSTEM_3)
        return
    end

    payPoints(player, run, objective.points)
    player:printToPlayer(string.format('%s: done! %d job points for each job in your party, and one more option in the boon chest of this zone.', objective.text, objective.points), xi.msg.channel.SYSTEM_3)

    -- The chest may not be there yet
    if not run.roomChest or run.roomChest.visit ~= run.visit then
        run.extraOption = run.visit
    elseif not run.roomChest.taken then
        addOption(player, run, run.roomChest)
    end
end

-- What is in a gear chest is for everyone
---@param player CBaseEntity
---@param chest table
xi.roguelite.openGearChest = function(player, chest)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.visit ~= chest.visit or chest.taken then
        return
    end

    chest.taken = true
    chest.npc:setStatus(xi.status.DISAPPEAR)

    for _, entry in ipairs(chest.pieces) do
        xi.roguelite.findGear(player, run, entry)
    end

    xi.roguelite.rateFound(player, run)
    xi.roguelite.fillBag(player, run)
end

-- What the run window does with its button for a gear chest
---@param player CBaseEntity
---@param chestIndex integer
xi.roguelite.openGearChestAt = function(player, chestIndex)
    local run   = xi.roguelite.runs[player:getID()]
    local chest = run and run.gearChests[chestIndex]
    if chest then
        xi.roguelite.openGearChest(player, chest)
    end
end

-- Without armor to give there is nothing, unless only others are asked for
local function rollPieces(player, run, armor, accessories, weapons)
    local members = getMembers(player)
    local pieces  = xi.roguelite.rollGear(members, run.found, armor)
    if armor > 0 and #pieces == 0 then
        return pieces
    end

    local known = getKnownGear(run)
    for _ = 1, weapons do
        local entry = xi.roguelite.rollWeapon(members, known, false)
        if entry then
            table.insert(pieces, entry)
            table.insert(known, entry)
        end
    end

    for _ = 1, accessories do
        local entry = xi.roguelite.rollAccessory(members, known)
        if entry then
            table.insert(pieces, entry)
            table.insert(known, entry)
        end
    end

    return pieces
end

local function placeGearChest(player, run, spot, armor, accessories, weapons)
    local pieces = rollPieces(player, run, armor, accessories, weapons)
    if #pieces == 0 then
        return false
    end

    local chest = { visit = run.visit, taken = false, pieces = pieces }

    table.insert(run.gearChests, chest)
    chest.npc = placeNpc(player,
    {
        name       = 'Run_Gear_Chest',
        packetName = 'Gear Chest',
        look       = gearChestLook,
        onTrigger  = function(playerArg)
            xi.roguelite.openGearChest(playerArg, chest)
        end,
    }, spot)

    return true
end

-- A single piece for a side objective: a weapon, armor or an accessory. If nothing of that kind is left, it is another one.
local function giveSideChest(player, run)
    local spots       = getSpots(player, 2)
    local number      = math.randomInt(1, 100)
    local accessories = number <= xi.roguelite.sideAccessoryOdds and 1 or 0
    local isWeapon    = accessories == 0 and number <= xi.roguelite.sideAccessoryOdds + xi.roguelite.sideWeaponOdds
    local weapons     = isWeapon and 1 or 0
    if
        placeGearChest(player, run, spots[1], 1 - accessories - weapons, accessories, weapons) or
        placeGearChest(player, run, spots[1], 1, 0, 0) or
        placeGearChest(player, run, spots[1], 0, 1, 0)
    then
        player:printToPlayer('A gear chest appears beside you.', xi.msg.channel.SYSTEM_3)
    end

    if math.randomInt(1, 100) <= xi.roguelite.sideChestChance then
        placeChest(player, run, xi.roguelite.sideChestOdds, spots[2])
        player:printToPlayer('There is a boon chest as well!', xi.msg.channel.SYSTEM_3)
    end
end

-- The key that a notorious monster dropped fits. Two different kinds of gear if the party has a use for them, and sometimes
-- a boon chest.
---@param player CBaseEntity
---@param run table
xi.roguelite.emptyCoffer = function(player, run)
    local missing = xi.roguelite.sides.cofferPieces
    for _, kind in ipairs(utils.shuffle({ 1, 2, 3 })) do
        local pieces = missing > 0 and rollPieces(player, run, kind == 1 and 1 or 0, kind == 2 and 1 or 0, kind == 3 and 1 or 0) or {}
        missing      = missing - #pieces
        for _, entry in ipairs(pieces) do
            xi.roguelite.findGear(player, run, entry)
        end
    end

    xi.roguelite.rateFound(player, run)
    xi.roguelite.fillBag(player, run)

    if math.randomInt(1, 100) <= xi.roguelite.sides.cofferChance then
        placeChest(player, run, xi.roguelite.sideChestOdds, getSpots(player, 1)[1])
        player:printToPlayer('There is a boon chest as well!', xi.msg.channel.SYSTEM_3)
    end
end

local function arrive(player, run)
    local area = run.plans[run.room].area
    if run.state ~= state.TRAVEL then
        xi.roguelite.restoreSides(player, run)
    end

    if area.music then
        player:changeMusic(xi.musicSlot.COMBAT_SOLO, area.music)
        player:changeMusic(xi.musicSlot.COMBAT_PARTY, area.music)
    end

    for _, passage in ipairs(area.blocked or {}) do
        local x, z, radius, y, rotation = unpack(passage)
        local across                    = rotation * math.pi / 128 + math.pi / 2
        local amount                    = math.floor(2 * radius / barrierDistance + 0.5)
        for i = 1, amount do
            local offset = (i - (amount + 1) / 2) * barrierDistance
            local spot   = { x = x + offset * math.cos(across), y = y, z = z - offset * math.sin(across), rot = rotation }
            placeNpc(player, { name = 'Run_Barrier', packetName = 'Stone Statue', look = barrierLook, isScenery = true }, spot)
        end
    end

    for _, companion in ipairs(player:getCompanions()) do
        if run.companions[companion.id] and companion.position == 0 then
            local success, reason = xi.companion.call(player, companion)
            if not success then
                player:printToPlayer(string.format('%s could not come along. %s', companion.name, reason), xi.msg.channel.SYSTEM_3)
            end
        end
    end
end

local function startRoom(player, run)
    local plan = run.plans[run.room]

    run.state       = state.FIGHT
    run.roomKills   = 0
    run.secondWinds = 0
    run.clock =
    {
        visit   = run.visit,
        started = GetSystemTime(),
        limit   = xi.roguelite.zoneTime.base[plan.room.type],
    }

    if plan.room.type == xi.roguelite.roomType.SMALL then
        run.clock.limit = run.clock.limit + plan.room.enemies * xi.roguelite.zoneTime.perEnemy
    end

    spawnRoom[plan.room.type](player, run, plan)
    run.isCalm = plan.room.type == xi.roguelite.roomType.OPEN
    if run.isCalm then
        setCalm(player, true)
    end

    xi.roguelite.addBonus(player, run, plan)
    xi.roguelite.printStatus(player)

    if plan.area.map and not player:hasKeyItem(plan.area.map) then
        player:addKeyItem(plan.area.map)
    end

    if run.room == 1 and run.earlyChest then
        run.earlyChest = false
        placeChest(player, run, xi.roguelite.chestOdds[xi.roguelite.roomType.SMALL], getSpots(player, 1)[1])
        player:printToPlayer('The early chest that you bought is beside you.', xi.msg.channel.SYSTEM_3)
    end

    if run.room == 1 and run.reraise then
        player:addStatusEffect(xi.effect.RERAISE, { power = 3, duration = 0, origin = player })
        player:printToPlayer('You bought a reraise for this run.', xi.msg.channel.SYSTEM_3)
    end
end

-- A cleared room gives EXP, and more to those who are still too low for the next one. That comes one level at a time,
-- because the server doesn't give more at once.
local function payExp(player, run)
    -- Clearing a room gets everyone up again. The player has to accept.
    local waiting = false
    for _, member in ipairs(getMembers(player)) do
        if member:isDead() then
            waiting = true

            -- Getting up takes two seconds, and another raise would start it over
            if member:getHP() <= 0 then
                member:sendRaise(3)
            end
        end
    end

    if waiting then
        return
    end

    if not run.expPaid then
        run.expPaid = true
        for _, member in ipairs(getMembers(player)) do
            member:addExp(run.plans[run.room].room.exp)
        end

        return
    end

    local target = run.plans[run.room].room.levelAfter
    run.expOwed  = false
    for _, member in ipairs(getMembers(player)) do
        local level = member:getMainLvl()
        if level < target then
            run.expOwed = true
            member:addExp(expToNextLevel[level])
        end
    end

    if run.expOwed then
        return
    end

    xi.roguelite.stockAmmunition(player, run)
    for _, member in ipairs(getMembers(player)) do
        member:delStatusEffect(xi.effect.WEAKNESS)
    end

    -- Nothing opens by itself, because players are still pressing buttons from the fight
    local isLast  = run.room >= #run.plans
    local boss    = xi.roguelite.bosses[run.plans[run.room].boss]
    local spots   = boss and xi.roguelite.getArenaSpots(run.plans[run.room].area) or getSpots(player, 5)
    local hasGear = not isLast and placeGearChest(player, run, spots[campPlace.GEAR_CHEST], xi.roguelite.armorPerChest, xi.roguelite.accessoriesPerChest, xi.roguelite.weaponsPerChest)
    run.roomChest = placeChest(player, run, xi.roguelite.chestOdds[run.plans[run.room].room.type], spots[campPlace.BOON_CHEST])
    if run.extraOption == run.visit then
        addOption(player, run, run.roomChest)
    end

    placeNpc(player,
    {
        name       = 'Run_Crystal',
        packetName = 'Crystal',
        look       = crystalLook,
        onTrigger  = function(playerArg, npc)
            xi.roguelite.openMenu(playerArg)
        end,
    }, spots[campPlace.CRYSTAL])
    local things = hasGear and 'A boon chest, a gear chest and a crystal' or 'A boon chest and a crystal'
    local where  = boss and 'in the middle of the arena' or 'beside you'
    player:printToPlayer(string.format('%s appear %s. Touch the crystal when you are ready to leave.', things, where), xi.msg.channel.SYSTEM_3)

    if isLast then
        return
    end

    if
        run.plans[run.room].room.type == xi.roguelite.roomType.MINI_BOSS and
        xi.roguelite.hasAutomaton(player)
    then
        local x, y, z = unpack(run.plans[run.room].area.spots[1])
        placeAttachmentChest(player, run, { x = x, y = y, z = z }) -- In the middle of the others
    end

    local visit = run.visit
    xi.roguelite.stockShop(player, run, getKnownGear(run))
    placeNpc(player,
    {
        name       = 'Run_Gear_Seller',
        packetName = 'Gear Seller',
        look       = sellerLook,
        onTrigger  = function(playerArg, npc)
            xi.roguelite.openSeller(playerArg, visit, npc)
        end,
    }, spots[campPlace.SELLER])

    placeNpc(player,
    {
        name       = 'Run_Gear_Smith',
        packetName = 'Gear Smith',
        look       = smithLook,
        onTrigger  = function(playerArg, npc)
            xi.roguelite.openSmith(playerArg, visit, npc)
        end,
    }, spots[campPlace.SMITH])

    if boss and boss.master then
        placeNpc(player,
        {
            name       = 'Run_Master',
            packetName = boss.name,
            look       = boss.look,
            onTrigger  = function(playerArg, npc)
                xi.roguelite.openMaster(playerArg, visit, npc)
            end,
        }, spots[campPlace.MASTER])
        player:printToPlayer(string.format('%s can teach %s to one of you, as a support job for this run.', boss.name, boss.jobName), xi.msg.channel.SYSTEM_3)
    end

    player:printToPlayer(string.format('A gear seller and a gear smith are here too. You have %d gil, and it is lost after the run.', player:getGil()), xi.msg.channel.SYSTEM_3)
end

-- Whoever enters a passage out of the room is put back, and whoever falls through a hole
local function checkBlocked(player, run, left)
    local area = run.plans[run.room].area

    -- Nobody could reach an enemy in there
    for _, enemies in pairs(left) do
        for _, mob in ipairs(enemies) do
            if not mob:isEngaged() and isInPassage(area, mob:getPos(), 0) then
                local spawn = mob:getSpawnPos()
                mob:setPos(spawn.x, spawn.y, spawn.z, spawn.rot)
            end
        end
    end

    local pos   = player:getPos()
    local isFar = false
    if area.radius then
        local x, _, z = unpack(area.spots[1])
        isFar = math.sqrt((pos.x - x) ^ 2 + (pos.z - z) ^ 2) > area.radius
    end

    if isFar or isInPassage(area, pos, 0) then
        local inside = run.inside
        player:setPos(inside.x, inside.y, inside.z, inside.rot)
        player:printToPlayer('The way out is closed during a run.', xi.msg.channel.SYSTEM_3)
        return
    end

    if area.bottom and pos.y > area.bottom then
        local entrance = run.entrance
        player:setPos(entrance.x, entrance.y, entrance.z, entrance.rot)
        player:printToPlayer('There is no way up from here, so you are back at the entrance.', xi.msg.channel.SYSTEM_3)
        return
    end

    run.inside = pos
end

local function isDefeated(player, run)
    if run.canReraise then
        return false
    end

    for _, member in ipairs(getMembers(player)) do
        if member:isAlive() then
            return false
        end
    end

    return true
end

local function checkObjectives(player, run, left)
    -- First, because a reward can be another objective
    local finished = {}
    for id, objective in pairs(run.objectives) do
        if
            not objective.done and
            not objective.bonus and
            not objective.isWaiting and
            (not left[id] or (objective.needed and objective.needed <= 0))
        then
            table.insert(finished, id)
        end
    end

    for _, id in ipairs(finished) do
        local objective  = run.objectives[id]
        objective.done   = true
        objective.needed = nil

        -- The rest leaves the party alone
        for _, mob in ipairs(left[id] or {}) do
            mob:setMobMod(xi.mobMod.NO_AGGRO, 1)
        end

        local isBoss = id == group.MAIN and run.plans[run.room].boss
        xi.roguelite.showBanner(player, isBoss and 'BOSS DEFEATED!' or 'OBJECTIVE COMPLETE!')

        if id == group.MAIN then
            for _, member in ipairs(getMembers(player)) do
                if member:getLocalVar(xi.roguelite.mijinVar) == 1 then
                    player:printToPlayer(string.format('%s\'s Mijin Gakure saved the party!', member:getName()), xi.msg.channel.SYSTEM_3)
                end
            end

            clearRoom(player, run)
        else
            payPoints(player, run, objective.points)
            local gil = xi.roguelite.earnGil(player, run, xi.roguelite.gil.side)
            for _, member in ipairs(objective.exp and getMembers(player) or {}) do
                member:addExp(objective.exp)
            end

            player:printToPlayer(string.format('%s: done! %d job points for each job in your party, and %d gil.', objective.text, objective.points, gil), xi.msg.channel.SYSTEM_3)

            local reward = objective.reward or giveSideChest
            reward(player, run)

            -- Coffers don't count, or else a notorious monster would give two
            if id < group.COFFER then
                xi.roguelite.dropAttachment(player, run, xi.roguelite.attachmentOdds.side)
            end
        end
    end
end

-- Counts down until the room starts, which is at once when the whole party is there
local function updateArrival(player, run)
    if run.arriving == 0 then
        return
    end

    run.arriving = run.arriving - 1
    if run.arriving == arrivalTicks - 2 then
        arrive(player, run)
    end

    if
        run.arriving <= arrivalTicks - 2 and
        #getMembers(player) >= run.partySize
    then
        run.arriving = 0
    end
end

-- Maat and the masters can't be defeated, they stop the fight
local function checkGivesUp(player, run, left)
    local boss = left[group.MAIN] and left[group.MAIN][1]
    if not boss or not run.givesUp or boss:getHPP() > run.givesUp then
        return
    end

    left[group.MAIN] = nil
    run.kills        = run.kills + 1
    payPoints(player, run, xi.roguelite.pointsPerKill)

    local master = xi.roguelite.bosses[run.plans[run.room].boss]
    player:printToPlayer(string.format('%s : %s', master.name, master.farewell), xi.msg.channel.SYSTEM_3)
    DespawnMob(boss:getID(), player:getInstance())
    for _, pet in ipairs(left[group.OTHERS] or {}) do
        DespawnMob(pet:getID(), player:getInstance())
    end
end

local function tick(player, visit)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.visit ~= visit then
        return
    end

    player:timer(tickMs, function(playerArg)
        tick(playerArg, visit)
    end)

    player:timer(halfTickMs, function(playerArg)
        if
            run.visit == visit and
            run.state == state.FIGHT and
            run.arriving == 0 and
            xi.roguelite.runs[playerArg:getID()] == run
        then
            xi.roguelite.updateDistances(playerArg, run, sweep(playerArg))
        end
    end)

    -- Someone who is changing zones counts as dead
    if player:isDead() and player:getHP() > 0 then
        return
    end

    run.down = player:isDead()
    if not run.down then
        run.canReraise = player:hasStatusEffect(xi.effect.RERAISE)
    end

    updateArrival(player, run)

    local left = sweep(player)

    -- The server calls everyone in the launcher's party in each zone, also those who didn't start the run
    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 and not run.companions[companion.id] then
            player:dismissCompanion(companion.id)
        end
    end

    for _, member in ipairs(getMembers(player)) do
        if member:getLocalVar(preparedVar) == 0 then
            prepareMember(member, run)
        end

        xi.roguelite.updateArmor(member)
        xi.roguelite.updateJobBonuses(member, run)
    end

    for _, member in ipairs(getMembers(player)) do
        xi.roguelite.updateAmmunition(member)
        xi.roguelite.updateInstruments(member)
    end

    xi.roguelite.rateFound(player, run)
    xi.roguelite.fillBag(player, run)
    xi.roguelite.updateMeals(player, run)

    if run.arriving > 0 then
        xi.roguelite.updateWindow(player, run, left)
        return
    end

    if run.state == state.TRAVEL then
        startRoom(player, run)
        xi.roguelite.updateWindow(player, run, sweep(player)) -- At once, and not with the next tick
        return
    end

    checkBlocked(player, run, left)

    if run.isCalm and player:checkDistance(run.entrance) > calmDistance then
        run.isCalm = false
        setCalm(player, false)
    end

    checkGivesUp(player, run, left)

    -- The boss of the chapter comes back in another form
    if run.form and run.state == state.FIGHT and not left[group.MAIN] then
        player:printToPlayer(run.form.message, xi.msg.channel.SYSTEM_3)
        spawnRoom[xi.roguelite.roomType.BOSS](player, run, run.plans[run.room])
        left = sweep(player)
    end

    checkObjectives(player, run, left)
    for _, member in ipairs(getMembers(player)) do
        member:setLocalVar(xi.roguelite.mijinVar, 0)
    end

    xi.roguelite.updateBonus(player, run, left)
    xi.roguelite.updateBoons(player, run, left)

    run.ticks = run.ticks + 1
    if run.copies.renewal and run.ticks % renewalTicks == 0 then
        for _, member in ipairs(getMembers(player)) do
            if member:isAlive() then
                member:addHP(math.ceil(member:getMaxHP() * run.copies.renewal / 100))
            end
        end
    end

    if run.expOwed then
        payExp(player, run)
    elseif isDefeated(player, run) then
        loseRun(player, run)
        player:returnToHomePoint() -- The results are shown there
        return
    end

    xi.roguelite.updateWindow(player, run, left)
end

-----------------------------------
-- Hooks
-----------------------------------

-- How many companions can come along
---@param player CBaseEntity
---@return integer
xi.roguelite.companionLimit = function(player)
    return basePartySize - 1 + (player:getRogueliteUpgrades().party_size or 0)
end

---@param player CBaseEntity
---@param companions TCompanion[]
---@return boolean success
---@return string? reason
xi.roguelite.start = function(player, companions)
    if xi.roguelite.runs[player:getID()] then
        return false, 'You are already in a run.'
    end

    if player:isDead() or player:hasEnmity() or player:isInEvent() then
        return false, 'You can not start a run right now.'
    end

    if player:getInstance() or player:getBattlefield() or player:inMogHouse() then
        return false, 'You can not start a run here.'
    end

    for _, member in ipairs(player:getParty()) do
        if member:getID() ~= player:getID() and not member:isCompanion() then
            return false, 'You can only start a run without other players.'
        end
    end

    if #companions > xi.roguelite.companionLimit(player) then
        return false, string.format('You can take %d companions.', xi.roguelite.companionLimit(player))
    end

    local pos = player:getPos()
    local run =
    {
        room        = 1,
        state       = state.TRAVEL,
        plans       = planRooms(player),
        companions  = {},
        partySize   = #companions + 1,
        meals       = {}, -- What companions eat next, by character id
        supportJobs = {}, -- From masters, by character id. before is the one that comes back after the run
        objectives  = {},
        upgrades    = player:getRogueliteUpgrades(), -- The launcher can sell during a run, that counts for the next one
        bonuses     = player:getRogueliteBonuses(), -- Of all jobs
        skills      = player:getRogueliteSkills(),
        abilities   = player:getRogueliteAbilities(),
        longNames   = {}, -- Of enemies, by target id
        jobBonuses  = {}, -- What each member has of them right now, by character id
        reraise     = player:useRogueliteUpgrade('reraise'),

        earlyChest  = player:useRogueliteUpgrade('early_chest'),
        copies      = {}, -- Of the upgrades from chests, by id
        chests      = {},
        gilPart     = 0, -- Less than one gil, see roguelite_shop.lua
        boonMods    = {}, -- What they give each member right now, by character id
        roomKills   = 0,
        secondWinds = 0, -- Who got up by themselves in this room
        kits        = {}, -- Who has their starting gear, by character id
        gearChests  = {},
        keptHealth  = {}, -- By the id of a member, as they left the last room
        found       = {}, -- Gear for the whole party, see roguelite_gear.lua
        ownGear     = xi.roguelite.listOwnGear(player),
        worn        = {}, -- Which of it they wear, by character id and slot
        ticks       = 0,
        firstRun    = player:getRogueliteMerits() == nil,
        points      = 0,
        merits      = 0,
        kills       = 0,
        cleared     = 0, -- Rooms
        started     = GetSystemTime(),
        expOwed     = false,
        visit       = 0,
        hasWindow   = xi.roguelite.hasWindow(player),
        arriving    = 0,
        down        = false,
        canReraise  = false,
        back        = { x = pos.x, y = pos.y, z = pos.z, rot = pos.rot, zone = player:getZoneID() },
    }

    for _, companion in ipairs(companions) do
        run.companions[companion.id] = true
    end

    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 then
            player:dismissCompanion(companion.id)
        end
    end

    xi.roguelite.runs[player:getID()]   = run
    xi.roguelite.offers[player:getID()] = nil
    player:setCharVar(roomVar, run.room)
    player:setCharVar(xi.roguelite.startOverVar, 1)
    player:setGil(player:useRogueliteUpgrade('extra_gil') and xi.roguelite.gil.start or 0)
    player:printToPlayer('The run begins...', xi.msg.channel.SYSTEM_3)
    xi.roguelite.updateWindow(player, run, {})

    -- Levels can only be set once they are gone
    player:timer(3000, function(playerArg)
        if xi.roguelite.runs[playerArg:getID()] ~= run or run.state ~= state.TRAVEL then
            return
        end

        for companionId in pairs(run.companions) do
            local mainJob, subJob = playerArg:takeRogueliteJobs(companionId)
            if mainJob then
                playerArg:setCompanionJobs(companionId, mainJob, subJob)
            end

            playerArg:setCompanionLevel(companionId, 1)
        end

        local mainJob, subJob = playerArg:takeRogueliteJobs(playerArg:getID())
        if mainJob then
            playerArg:changesJob(xi.job.NONE) -- It can become the main job
            playerArg:changeJob(mainJob)
            playerArg:changesJob(subJob)
        end

        setFirstLevel(playerArg)
        playerArg:setCharVar('expLost', 0)
        xi.roguelite.resetAutomaton(playerArg)
        xi.roguelite.learn(playerArg)
        goToRoom(playerArg, run)
    end)

    return true
end

-- Starts a run with everyone who is in the party
---@param player CBaseEntity
---@return boolean success
xi.roguelite.startWithParty = function(player)
    local companions = {}
    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 then
            table.insert(companions, companion)
        end
    end

    local success, problem = xi.roguelite.start(player, companions)
    if not success then
        player:printToPlayer(problem, xi.msg.channel.SYSTEM_3)
    end

    return success
end

---@param player CBaseEntity
---@param again boolean? After a run
xi.roguelite.openStartMenu = function(player, again)
    local names = { player:getName() }
    for _, companion in ipairs(player:getCompanions()) do
        if companion.position > 0 then
            table.insert(names, companion.name)
        end
    end

    player:printToPlayer(string.format('Party: %s. A run begins at level 1, with the jobs that the launcher shows.', table.concat(names, ', ')), xi.msg.channel.SYSTEM_3)
    player:printToPlayer('Type !run start to open this menu again. Your party is chosen on the PLAY page of the launcher.', xi.msg.channel.SYSTEM_3)
    player:customMenu({
        title   = again and 'Run again?' or 'Start a run at level 1?',
        options =
        {
            {
                'Not now',
                function()
                end,
            },
            { again and 'Run again' or 'Start the run', xi.roguelite.startWithParty },
            { 'Quit the game', xi.roguelite.quit },
        },
    })
end

---@param player CBaseEntity
---@param zoning boolean
xi.roguelite.onGameIn = function(player, zoning)
    -- Without this, everyone has the question mark of a new adventurer next to their name
    player:setNewPlayer(false)

    if player:isCompanion() then
        return
    end

    xi.roguelite.wakeZone(player:getID())

    local run = xi.roguelite.runs[player:getID()]
    if run and run.state == state.RESULTS and zoning then
        run.isHome = true
        run.visit  = run.visit + 1
        resetLevels(player, homeTicks)
        player:timer(tickMs, function(playerArg)
            showResults(playerArg, run)
        end)

        return
    end

    local room = player:getCharVar(roomVar)
    if room == 0 then
        xi.roguelite.runs[player:getID()] = nil
        if not zoning then
            xi.roguelite.offers[player:getID()] = 'login'

            -- They left during the results
            if player:getCharVar(xi.roguelite.startOverVar) == 1 then
                xi.roguelite.startOver(player, player:getRogueliteUpgrades().starting_gear)
            end
        elseif xi.roguelite.offers[player:getID()] == 'again' then
            resetLevels(player, homeTicks)
        end

        if xi.roguelite.offers[player:getID()] and not player:inMogHouse() then
            offerRun(player)
        end

        return
    end

    if not zoning or not run then
        player:timer(5000, function(playerArg)
            playerArg:printToPlayer('Your run ended because you left the game.', xi.msg.channel.SYSTEM_3)
            if run then
                settleRun(playerArg, run, false)
            end

            closeRun(playerArg)
            playerArg:returnToHomePoint()
        end)

        return
    end

    local plan = run.plans[run.room]
    if player:getZoneID() ~= plan.area.zone then
        -- Down for too long, and sent home by the server
        if run.down then
            loseRun(player, run)
            run.isHome = true
            resetLevels(player, homeTicks)
            player:timer(tickMs, function(playerArg)
                showResults(playerArg, run)
            end)

            return
        end

        -- A private zone is gone once nobody is in it, and comes back with new enemies
        if plan.area.instance and run.state == state.FIGHT then
            run.state      = state.TRAVEL
            run.objectives = {}
        end

        player:timer(3000, function(playerArg)
            playerArg:printToPlayer('You can not leave a zone during a run. Give up with !run end', xi.msg.channel.SYSTEM_3)
            goToRoom(playerArg, run)
        end)

        return
    end

    for number, area in ipairs(xi.roguelite.areas[plan.room.type]) do
        if area == plan.area then
            setSeen(string.format(seenAreasVar, plan.room.type), number, listAreas(plan.room.type, {}))
        end
    end

    if plan.boss then
        local isMaster = xi.roguelite.bosses[plan.boss].master
        setSeen(seenBossesVar, plan.boss, isMaster and xi.roguelite.listMasters({}, {}, {}) or xi.roguelite.listBosses(run.room, {}))
    end

    xi.roguelite.keepWindow(player, run)
    run.visit    = run.visit + 1
    run.arriving = arrivalTicks
    run.entrance = player:getPos()
    run.inside   = run.entrance
    player:setLocalVar(closedVar, run.room)
    quietZone(player)

    -- Enemies of an earlier visit stay in the zone when the player goes on or is defeated
    if run.state == state.TRAVEL then
        removeEnemies(player)
    else
        sweep(player)
    end

    local visit = run.visit
    player:timer(tickMs, function(playerArg)
        tick(playerArg, visit)
    end)
end

---@param player CBaseEntity
xi.roguelite.onLevelUp = function(player)
    local run = xi.roguelite.runs[player:getID()]
    if run then
        run.automaton = nil -- A level heals, also the one that is away
        xi.roguelite.learn(player)
    end
end
