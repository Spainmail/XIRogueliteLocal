-----------------------------------
-- Masters: mini-bosses who teach their job. Some are captives in open areas, see roguelite_sides.lua
-- Whoever beats one can use that job as a support job from then on, and gives it to one member of the party at once.
-- How they fight is in scripts/globals/roguelite_bosses.lua. See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_bosses')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

xi.roguelite.masterChance = 50 -- In percent, that a master takes the place of a mini-boss

local supportMaxLevel = 37 -- Half of 75. The server keeps a support job at half the level of the main job

-- The launcher reads these too, see launcher/src/Party.cs
local wonUpgrade = 'support_job_%d'

local function getJobText(member)
    local names = {}
    for name, id in pairs(xi.job) do
        names[id] = name
    end

    if member:getSubJob() == xi.job.NONE then
        return names[member:getMainJob()]
    end

    return string.format('%s/%s', names[member:getMainJob()], names[member:getSubJob()])
end

-- The master of this room who was beaten or freed, and still has something to teach
local function getMaster(player, visit)
    local run = xi.roguelite.runs[player:getID()]
    if not run or run.visit ~= visit then
        return
    end

    local plan    = run.plans[run.room]
    local lesson  = plan.captive or plan
    local isReady = lesson.isFree or (lesson.boss and run.state == xi.roguelite.state.CLEARED)
    if isReady and not lesson.hasTaught then
        return xi.roguelite.bosses[lesson.boss], run, lesson
    end
end

-- The masters whose job can't be the support job of everyone yet, as numbers of xi.roguelite.bosses, without those in taken
---@param upgrades table<string, integer> Of the account
---@param jobs table<xi.job, boolean> That the account can play
---@param taken table<integer, boolean>
---@return integer[]
xi.roguelite.listMasters = function(upgrades, jobs, taken)
    local canChoose = upgrades.support_job and upgrades.companion_support_jobs
    local numbers   = {}
    for number, boss in ipairs(xi.roguelite.bosses) do
        if
            boss.master and
            not taken[number] and
            not upgrades[string.format(wonUpgrade, boss.master)] and
            not (canChoose and jobs[boss.master])
        then
            table.insert(numbers, number)
        end
    end

    return numbers
end

-- Saved at once, so it stays when the run is lost later
---@param player CBaseEntity
---@param boss table
xi.roguelite.winSupportJob = function(player, boss)
    if player:addRogueliteUpgrade(string.format(wonUpgrade, boss.master)) then
        player:printToPlayer(string.format('%s is unlocked as a support job! Choose it for anyone in the launcher.', boss.jobName), xi.msg.channel.SYSTEM_3)
    end
end

-- Everyone is made anew in each zone, with the support job from the launcher
---@param member CBaseEntity
---@param run table
xi.roguelite.prepareSupportJob = function(member, run)
    local hp    = member:getHP()
    local mp    = member:getMP()
    local given = run.supportJobs[member:getID()]
    if given and member:getSubJob() ~= given.job then
        member:changesJob(given.job)
    end

    -- Support jobs have no levels of their own in a run
    if
        member:getSubJob() ~= xi.job.NONE and
        member:getJobLevel(member:getSubJob()) < supportMaxLevel
    then
        member:setsLevel(supportMaxLevel)
    end

    -- Both of these heal
    member:setHP(math.min(hp, member:getMaxHP()))
    member:setMP(math.min(mp, member:getMaxMP()))
end

-- After a run everyone has the support job from before
---@param member CBaseEntity
---@param run table
xi.roguelite.returnSupportJob = function(member, run)
    local given = run.supportJobs[member:getID()]
    if given and member:getSubJob() == given.job then
        member:changesJob(given.before)
    end
end

-- The master teaches one member, and leaves
---@param player CBaseEntity
---@param visit integer
---@param npc CBaseEntity
---@param memberId integer
---@return boolean success
xi.roguelite.giveSupportJob = function(player, visit, npc, memberId)
    local boss, run, lesson = getMaster(player, visit)
    if not boss then
        return false
    end

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if
            member:getID() == memberId and
            member:isAlive() and
            member:getMainJob() ~= boss.master
        then
            local given               = run.supportJobs[memberId] or { before = member:getSubJob() }
            given.job                 = boss.master
            run.supportJobs[memberId] = given
            lesson.hasTaught          = true

            xi.roguelite.prepareSupportJob(member, run)
            if memberId == player:getID() then
                xi.roguelite.learn(member)
            end

            player:printToPlayer(string.format('%s has %s as a support job for the rest of this run.', member:getName(), boss.jobName), xi.msg.channel.SYSTEM_3)
            npc:setStatus(xi.status.DISAPPEAR)

            return true
        end
    end

    return false
end

---@param player CBaseEntity
---@param visit integer
---@param npc CBaseEntity
xi.roguelite.openMaster = function(player, visit, npc)
    local boss = getMaster(player, visit)
    if not boss then
        return
    end

    local options =
    {
        {
            'Nobody for now',
            function()
            end,
        },
    }

    for _, member in ipairs(xi.roguelite.getMembers(player)) do
        if member:getMainJob() ~= boss.master then
            local memberId = member:getID()
            table.insert(options,
            {
                string.format('%s (%s)', member:getName(), getJobText(member)),
                function(playerArg)
                    xi.roguelite.giveSupportJob(playerArg, visit, npc, memberId)
                end,
            })
        end
    end

    player:customMenu({
        title   = string.format('Who gets %s as a support job?', boss.jobName),
        options = options,
    })
end
