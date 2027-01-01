-----------------------------------
-- Side objectives of open areas
-- Each area has a notorious monster, and two of: another one, a captive in a guarded camp, and an outpost to hold.
-- A notorious monster leaves the key of a coffer, which is an objective of its own. See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_rooms')
require('scripts/globals/roguelite_bosses')
require('scripts/globals/roguelite_masters')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

---@enum xi.roguelite.sideKind
xi.roguelite.sideKind =
{
    NOTORIOUS = 1,
    CAPTIVE   = 2,
    OUTPOST   = 3,
}

local sideKind = xi.roguelite.sideKind

-- All numbers of the side objectives. Tuning happens here, and nothing of it is from the original game.
xi.roguelite.sides =
{
    guards           = 3,   -- Of a captive
    guardDistance    = 4,
    attackers        = 4,   -- Of an outpost, all at once
    largeParty       = 5,   -- From this size on, there is one attacker more
    attackerDistance = 10,  -- From the banner
    cofferDistance   = 60,  -- From where the key was found, at least
    cofferPlaces     = 6,   -- One of this many, the nearest ones
    cofferSpace      = 20,  -- To everything else that is an objective
    cofferPoints     = 0.5, -- Of the job points of a side objective
    cofferPieces     = 2,   -- Of gear
    cofferChance     = 30,  -- Of a boon chest beside an open coffer, in percent
}

local sides      = xi.roguelite.sides
local bannerLook = 817 -- The banner of the beastmen at an outpost that they hold
local cofferLook = 966 -- A treasure coffer

-- One of them is always a notorious monster, or else there would be no key
---@return xi.roguelite.sideKind[]
xi.roguelite.planSides = function()
    local others = utils.shuffle({ sideKind.NOTORIOUS, sideKind.CAPTIVE, sideKind.OUTPOST })

    return { sideKind.NOTORIOUS, others[1], others[2] }
end

-- What the player has to find for an objective: its enemies, or else what has to be touched
---@param run table
---@param left table<integer, CBaseEntity[]> The enemies of each group
---@param id integer In run.objectives
---@return CBaseEntity[]?
xi.roguelite.getGoals = function(run, left, id)
    local objective = run.objectives[id]
    if left[id] or not objective or not objective.isWaiting then
        return left[id]
    end

    return objective.npc and { objective.npc } or nil
end

-- What can be touched is gone after a zone change, also if the player comes back to the same room
---@param player CBaseEntity
---@param run table
xi.roguelite.restoreSides = function(player, run)
    for _, objective in pairs(run.objectives) do
        if objective.place then
            objective.npc = objective.place(player)
        end
    end
end

-----------------------------------
-- Captives
-----------------------------------

-- Masters who have something to teach and aren't in this run already, as numbers of xi.roguelite.bosses. The job is only
-- for this run, so it doesn't matter which ones were won.
---@param player CBaseEntity
---@param run table
---@return integer[]
xi.roguelite.listCaptives = function(player, run)
    local taken = {}
    for _, plan in ipairs(run.plans) do
        taken[plan.boss or 0]                        = true
        taken[plan.captive and plan.captive.boss or 0] = true
    end

    local numbers = {}
    for number, boss in ipairs(xi.roguelite.bosses) do
        local isUseful = false
        for _, member in ipairs(boss.master and xi.roguelite.getMembers(player) or {}) do
            isUseful = isUseful or (member:getMainJob() ~= boss.master and member:getSubJob() ~= boss.master)
        end

        if isUseful and not taken[number] then
            table.insert(numbers, number)
        end
    end

    return numbers
end

local function makeCaptive(player, run, plan, id, spot)
    local numbers = xi.roguelite.listCaptives(player, run)
    if #numbers == 0 then
        return
    end

    local number = numbers[math.randomInt(1, #numbers)]
    local boss   = xi.roguelite.bosses[number]
    local level  = plan.room.levels[2]
    local guards = {}
    for i = 1, sides.guards do
        local changes = { names = plan.area.raiders, levels = { level, level } }
        local mob     = xi.roguelite.spawnOrdinary(player, plan, spot, sides.guardDistance, 2 * math.pi * i / sides.guards, id, changes)
        if mob then
            mob:setMobMod(xi.mobMod.ROAM_DISTANCE, sides.guardDistance)
            table.insert(guards, mob)
        end
    end

    if #guards == 0 then
        return
    end

    xi.roguelite.linkBosses(guards)
    plan.captive = { boss = number }

    return
    {
        text = string.format('Free %s, who can teach %s', boss.name, boss.jobName),

        place = function(playerArg)
            if plan.captive.hasTaught then
                return
            end

            return xi.roguelite.placeNpc(playerArg,
            {
                name       = 'Run_Captive',
                packetName = boss.name,
                look       = boss.look,
                onTrigger  = function(trigger, npc)
                    if plan.captive.isFree then
                        xi.roguelite.openMaster(trigger, run.visit, npc)
                    else
                        trigger:printToPlayer(string.format('%s : Defeat my guards, and I will teach %s to one of you for the rest of this run.', boss.name, boss.jobName), xi.msg.channel.SYSTEM_3)
                    end
                end,
            }, { x = spot[1], y = spot[2], z = spot[3] })
        end,

        reward = function(playerArg)
            plan.captive.isFree = true
            playerArg:printToPlayer(string.format('%s is free, and can teach %s to one of you as a support job for this run.', boss.name, boss.jobName), xi.msg.channel.SYSTEM_3)
        end,
    }
end

-----------------------------------
-- Outposts
-----------------------------------

-- Everyone attacks at once
---@param player CBaseEntity
---@param visit integer
---@param id integer In run.objectives
---@return boolean success
xi.roguelite.startOutpost = function(player, visit, id)
    local run       = xi.roguelite.runs[player:getID()]
    local objective = run and run.objectives[id]
    if
        not objective or
        run.visit ~= visit or
        not objective.isWaiting or
        player:isDead()
    then
        return false
    end

    local plan      = run.plans[run.room]
    local amount    = sides.attackers + (#xi.roguelite.getMembers(player) >= sides.largeParty and 1 or 0)
    local attackers = {}
    for i = 1, amount do
        local mob = xi.roguelite.spawnOrdinary(player, plan, objective.spot, sides.attackerDistance, 2 * math.pi * i / amount, id, { names = plan.area.raiders })
        if mob then
            table.insert(attackers, mob)
        end
    end

    if #attackers == 0 then
        return false
    end

    xi.roguelite.linkBosses(attackers)
    for _, mob in ipairs(attackers) do
        -- So many at once would be too much with the damage of a single enemy
        local share = plan.room.outpostDamage
        mob:setMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER, math.floor(mob:getMobMod(xi.mobMod.BASE_DAMAGE_MULTIPLIER) * share / 100))
        mob:addMod(xi.mod.MATT, share - 100)
        xi.roguelite.sendBoss(mob, player)
    end

    objective.isWaiting = false
    objective.text      = 'Hold the outpost: defeat all attackers'
    player:printToPlayer(string.format('%d enemies attack the outpost!', #attackers), xi.msg.channel.SYSTEM_3)

    return true
end

local function makeOutpost(player, run, plan, id, spot)
    return
    {
        text      = 'Hold the outpost: touch the banner when you are ready',
        isWaiting = true,
        spot      = spot,

        place = function(playerArg)
            return xi.roguelite.placeNpc(playerArg,
            {
                name       = 'Run_Banner',
                packetName = 'Outpost Banner',
                look       = bannerLook,
                onTrigger  = function(trigger)
                    if not run.objectives[id] or not run.objectives[id].isWaiting then
                        return
                    end

                    local visit = run.visit
                    trigger:customMenu({
                        title   = 'Several enemies will attack at once',
                        options =
                        {
                            {
                                'Not yet',
                                function()
                                end,
                            },
                            {
                                'Start the fight',
                                function(menuPlayer)
                                    xi.roguelite.startOutpost(menuPlayer, visit, id)
                                end,
                            },
                        },
                    })
                end,
            }, { x = spot[1], y = spot[2], z = spot[3] })
        end,
    }
end

xi.roguelite.sideMakers =
{
    [sideKind.CAPTIVE] = makeCaptive,
    [sideKind.OUTPOST] = makeOutpost,
}

-----------------------------------
-- Coffers
-----------------------------------

-- Not too far away, and apart from everything else
local function pickCofferPlace(player, run, area)
    local places = {}
    for _, list in ipairs({ area.spots, area.wilds or {} }) do
        for _, spot in ipairs(list) do
            local isFree = true
            for _, objective in pairs(run.objectives) do
                local other = objective.spot
                isFree      = isFree and (not other or math.sqrt((other[1] - spot[1]) ^ 2 + (other[3] - spot[3]) ^ 2) >= sides.cofferSpace)
            end

            local distance = player:checkDistance(spot[1], spot[2], spot[3])
            if isFree and distance >= sides.cofferDistance then
                table.insert(places, { spot = spot, distance = distance })
            end
        end
    end

    table.sort(places, function(a, b)
        return a.distance < b.distance
    end)

    return places[math.randomInt(1, math.min(#places, sides.cofferPlaces))].spot
end

-- The notorious monster of an objective fell. Its coffer is an objective too, and can wait until the player leaves.
---@param player CBaseEntity
---@param run table
---@param id integer Of the notorious monster, in run.objectives
---@param name string
xi.roguelite.dropCofferKey = function(player, run, id, name)
    local plan = run.plans[run.room]
    local spot = pickCofferPlace(player, run, plan.area)

    local objective =
    {
        text      = string.format('Find the coffer of %s', name),
        points    = math.floor(plan.room.optional * sides.cofferPoints),
        isWaiting = true,
        hasKey    = true,
        spot      = spot,
        reward    = xi.roguelite.emptyCoffer,
    }

    objective.place = function(playerArg)
        if not objective.isWaiting then
            return
        end

        return xi.roguelite.placeNpc(playerArg,
        {
            name       = 'Run_Coffer',
            packetName = 'Locked Coffer',
            look       = cofferLook,
            onTrigger  = function(trigger, npc)
                objective.isWaiting = false -- The next tick does the rest
                npc:setStatus(xi.status.DISAPPEAR)
            end,
        }, { x = spot[1], y = spot[2], z = spot[3] })
    end

    objective.npc = objective.place(player)
    if not objective.npc then
        return
    end

    run.objectives[id - xi.roguelite.group.SIDE + xi.roguelite.group.COFFER] = objective
    player:printToPlayer(string.format('%s dropped a coffer key! Find the coffer that it opens.', name), xi.msg.channel.SYSTEM_3)
end
