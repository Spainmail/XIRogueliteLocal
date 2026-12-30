-----------------------------------
-- Masters who teach their support job in roguelite runs, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite master', function()
    ---@type CClientEntityPair
    local player
    local bossRoom        = 5
    local bonusObjectives = xi.roguelite.bonusObjectives

    local function getRun()
        return xi.roguelite.runs[player:getID()]
    end

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function findBoss(name)
        for number, boss in ipairs(xi.roguelite.bosses) do
            if boss.name == name then
                return number, boss
            end
        end
    end

    local function getBoss()
        for _, mob in pairs(player:getZone():getMobs()) do
            if
                mob:isSpawned() and
                mob:getLocalVar('RogueliteRun') == player:getID() and
                mob:getLocalVar('RogueliteGroup') == xi.roguelite.group.MAIN
            then
                return mob
            end
        end
    end

    local function getCompanion(name)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            if member:getName() == name then
                return member
            end
        end
    end

    local function meet(name)
        assert(xi.roguelite.start(player, player:getCompanions()))
        wait(12)

        local plan = getRun().plans[bossRoom]
        plan.boss  = findBoss(name)
        getRun().room  = bossRoom - 1
        getRun().state = xi.roguelite.state.CLEARED
        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(15)
        player.assert:inZone(plan.area.zone)

        return assert(getBoss(), 'no master')
    end

    -- Until the camp is there
    local function beat(name)
        local boss = meet(name)
        boss:setHP(math.floor(boss:getMaxHP() * 0.15))
        wait(25)
        assert(getRun().state == xi.roguelite.state.CLEARED and not getRun().expOwed, 'not cleared')
    end

    -- Who is casting a spell at that moment doesn't notice
    local function provoke(boss)
        for _ = 1, 10 do
            boss:updateEnmity(player)
            wait(1)
            if boss:isEngaged() then
                return
            end
        end

        error('does not fight')
    end

    local function getNpc()
        for _, npc in pairs(player:getZone():getNPCs()) do
            if npc:getName() == 'DE_Run_Master' and npc:getStatus() ~= xi.status.DISAPPEAR then
                return npc
            end
        end
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu') -- Needs a game client
        stub('xi.roguelite.openStartMenu')
        xi.roguelite.bonusObjectives = {}
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        xi.roguelite.bonusObjectives = bonusObjectives
    end)

    it('is only drawn while there is something to win', function()
        local starters = player:getRogueliteJobs()
        assert(starters[xi.job.WAR] and not starters[xi.job.DRK], 'the starting jobs')

        local zeid, boss = findBoss('Zeid')
        local both       = { support_job = 1, companion_support_jobs = 1 }
        assert(utils.contains(zeid, xi.roguelite.listMasters({}, {}, {})), 'missing')
        assert(utils.contains(zeid, xi.roguelite.listMasters({ support_job = 1 }, { [boss.master] = true }, {})), 'companions still need it')
        assert(utils.contains(zeid, xi.roguelite.listMasters(both, {}, {})), 'the job is still locked')
        assert(not utils.contains(zeid, xi.roguelite.listMasters(both, { [boss.master] = true }, {})), 'everyone has it already')
        assert(not utils.contains(zeid, xi.roguelite.listMasters({ support_job_8 = 1 }, {}, {})), 'it was won already')
        assert(not utils.contains(zeid, xi.roguelite.listMasters({}, {}, { [zeid] = true })), 'twice in a run')
        assert(not utils.contains(zeid, xi.roguelite.listBosses(bossRoom, {})), 'drawn as an ordinary mini-boss')
    end)

    it('takes the place of a mini-boss sometimes', function()
        local chance = xi.roguelite.masterChance
        for _, case in ipairs({ { 0, false }, { 100, true } }) do
            xi.roguelite.masterChance = case[1]
            assert(xi.roguelite.start(player, {}))
            xi.roguelite.masterChance = chance

            local plans = getRun().plans
            for _, room in ipairs({ 5, 8 }) do
                assert((xi.roguelite.bosses[plans[room].boss].master ~= nil) == case[2], string.format('room %d with a chance of %d', room, case[1]))
            end

            assert(not xi.roguelite.bosses[plans[#plans].boss].master, 'in place of the last boss')
            xi.roguelite.runs[player:getID()] = nil
        end
    end)

    it('is there for every job', function()
        local masters = {}
        for _, boss in ipairs(xi.roguelite.bosses) do
            if boss.master then
                assert(not masters[boss.master], string.format('two for job %d', boss.master))
                masters[boss.master] = boss
            end
        end

        for job = xi.job.WAR, xi.job.SCH do
            assert(masters[job], string.format('none for job %d', job))
        end
    end)

    it('gives up, and the job is won for good', function()
        beat('Zeid')
        assert(not getBoss(), 'he still stands')
        assert(getNpc(), 'he does not stay to teach')
        assert(player:getRogueliteUpgrades()[string.format('support_job_%d', xi.job.DRK)], 'not saved')
        assert(not player:getRogueliteJobs()[xi.job.DRK], 'unlocked as a main job')
    end)

    it('teaches a companion for the rest of the run', function()
        beat('Trion')
        local mira = getCompanion('Mira')
        assert(xi.roguelite.giveSupportJob(player, getRun().visit, getNpc(), mira:getID()), 'refused')
        assert(mira:getSubJob() == xi.job.PLD and mira:getSubLvl() == math.floor(mira:getMainLvl() / 2), string.format('job %d at level %d', mira:getSubJob(), mira:getSubLvl()))
        assert(not getNpc(), 'still there')

        local tora = getCompanion('Tora')
        assert(not xi.roguelite.giveSupportJob(player, getRun().visit, mira, tora:getID()), 'taught twice')

        assert(xi.roguelite.nextRoom(player))
        wait(15)
        mira = getCompanion('Mira')
        assert(mira:getSubJob() == xi.job.PLD and mira:getSubLvl() > 1, 'forgotten in the next room')
        assert(getCompanion('Tora'):getSubJob() == xi.job.NONE, 'the wrong one')
    end)

    it('teaches the player, who has the old support job back after the run', function()
        player:changesJob(xi.job.MNK)
        beat('Trion')
        assert(xi.roguelite.giveSupportJob(player, getRun().visit, getNpc(), player:getID()), 'refused')
        assert(player:getSubJob() == xi.job.PLD, 'not taught')
        assert(player:hasSpell(xi.magic.spell.CURE), 'no spells')

        assert(xi.roguelite.nextRoom(player))
        wait(15)
        assert(player:getSubJob() == xi.job.PLD and player:getSubLvl() == math.floor(player:getMainLvl() / 2), 'forgotten in the next room')

        xi.roguelite.endRun(player)
        wait(20)
        xi.roguelite.confirmResults(player)
        wait(5)
        assert(not getRun() and player:getSubJob() == xi.job.MNK, string.format('support job %d after the run', player:getSubJob()))
    end)

    it('looks like herself, also with the numbers of Maat', function()
        local boss = meet('Kupipi')
        local _, kupipi = findBoss('Kupipi')
        assert(boss:getPacketName() == 'Kupipi' and boss:getModelId() == kupipi.look, string.format('%s with model %d', boss:getPacketName(), boss:getModelId()))
    end)

    it('can not teach someone their own job', function()
        beat('Tenzen')
        local mira = getCompanion('Mira')
        xi.roguelite.bosses[getRun().plans[bossRoom].boss].master = xi.job.MNK
        local success = xi.roguelite.giveSupportJob(player, getRun().visit, getNpc(), mira:getID())
        xi.roguelite.bosses[getRun().plans[bossRoom].boss].master = xi.job.SAM
        assert(not success and getNpc(), 'taught')
    end)

    local function getPet()
        for _, mob in pairs(player:getZone():getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID() and
                mob:getLocalVar('RogueliteGroup') == xi.roguelite.group.OTHERS
            then
                return mob
            end
        end
    end

    for _, name in ipairs({ 'Brutus', 'Shikaree Z', 'Karaha-Baruha', 'Shamarhaan' }) do
        it(string.format('has a pet that fights along, and leaves too (%s)', name), function()
            local boss = meet(name)
            local pet  = assert(getPet(), 'no pet')
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                member:setLevel(15)
                member:setAutoAttackEnabled(false)
            end

            provoke(boss)
            wait(3)
            assert(pet:isEngaged(), 'the pet only watches')

            boss:setHP(math.floor(boss:getMaxHP() * 0.15))
            wait(25)
            assert(getRun().state == xi.roguelite.state.CLEARED and getNpc(), 'not cleared')
            assert(not getPet(), 'the pet is still there')
        end)
    end

    it('has to be beaten, not only the pet', function()
        meet('Brutus')
        assert(getPet(), 'no pet'):setHP(0)
        wait(5)
        assert(not getPet() and getBoss() and getRun().state == xi.roguelite.state.FIGHT, 'the pet was enough')
    end)

    local abilities =
    {
        ['Adelheid']      = xi.mobSkill.TABULA_RASA,
        ['Brutus']        = xi.mobSkill.FAMILIAR_1,
        ['Karaha-Baruha'] = xi.mobSkill.ASTRAL_FLOW_MAAT,
        ['Lewenhart']     = xi.mobSkill.SOUL_VOICE_1,
        ['Lilisette']     = xi.mobSkill.VIVIFYING_WALTZ, -- In place of one
        ['Maat']          = xi.mobSkill.MIGHTY_STRIKES_MAAT, -- As the player is a warrior
        ['Nanaa Mihgo']   = xi.mobSkill.PERFECT_DODGE_1,
        ['Prishe']        = xi.mobSkill.HUNDRED_FISTS_1,
        ['Qultada']       = xi.mobSkill.WILD_CARD,
        ['Rainemard']     = xi.mobSkill.CHAINSPELL_1,
        ['Raubahn']       = xi.mobSkill.AZURE_LORE_RAUBAHN,
        ['Semih Lafihna'] = xi.mobSkill.EES_MAAT,
        ['Shamarhaan']    = xi.mobSkill.OVERDRIVE_SHAMARHAAN,
        ['Shantotto']     = xi.mobSkill.MANAFONT_1,
        ['Tenzen']        = xi.mobSkill.MEIKYO_SHISUI_1,
        ['Volker']        = xi.mobSkill.MIGHTY_STRIKES_1,
        ['Zeid']          = xi.mobSkill.BLOOD_WEAPON_1,
    }

    for name, ability in pairs(abilities) do
        it(string.format('uses the two-hour ability of the job (%s)', name), function()
            local boss = meet(name)
            local pos  = boss:getPos()
            for _, member in ipairs(xi.roguelite.getMembers(player)) do
                member:setLevel(15)
                member:setAutoAttackEnabled(false)
            end

            player:setPos(pos.x + 2, pos.y, pos.z, 128)
            provoke(boss)
            boss:setLocalVar('[jobSpecial]readyInitial', 1) -- Goes by the real time, which doesn't skip

            local used = 0
            boss:addListener('WEAPONSKILL_STATE_EXIT', 'TEST_ABILITY', function(_, skillId, wasExecuted)
                if skillId == ability and wasExecuted then
                    used = used + 1
                end
            end)

            for _ = 1, 15 do
                player:setHP(player:getMaxHP())
                boss:setHP(math.floor(boss:getMaxHP() * 0.42))
                wait(1)
            end

            assert(used == 1, string.format('used %d times', used))
        end)
    end
end)
