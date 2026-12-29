-----------------------------------
-- What the launcher's job purchases do in a run, see docs/roguelite_runs.md
-----------------------------------

local ffi          = require('ffi')
local packetReader = require('scripts.tests.helpers.packet_reader')

describe('Roguelite job bonuses', function()
    ---@type CClientEntityPair
    local player
    local bonusObjectives = xi.roguelite.bonusObjectives
    local var             = xi.roguelite.jobBonusVar
    local jobs            = { xi.job.WAR, xi.job.MNK, xi.job.WHM, xi.job.BLM, xi.job.RDM, xi.job.THF, xi.job.RNG }

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local usedOnEnemy = set
    {
        xi.jobAbility.BOUNTY_SHOT,
        xi.jobAbility.BULLY,
        xi.jobAbility.DESPOIL,
        xi.jobAbility.ENMITY_DOUSE,
        xi.jobAbility.LARCENY,
        xi.jobAbility.TOMAHAWK,
    }

    local usedOnOthers = set
    {
        xi.jobAbility.DEVOTION,
        xi.jobAbility.MARTYR,
    }

    local function buyNothing()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, {}, false)
        xi.test.world:saveLauncherSkill(player:getID(), xi.job.WAR, 'Axe', 0)
        xi.test.world:saveLauncherAbility(player:getID(), xi.job.WAR, 'Provoke', 0, false)
        xi.test.world:saveLauncherAbility(player:getID(), xi.job.WHM, 'Afflatus Solace and Misery', 0, false)
    end

    -- Buys every level bonus of a job, for the main job
    local function buyAll(job)
        local levels = {}
        for level = 1, 75 do
            table.insert(levels, level)
        end

        xi.test.world:saveLauncherBonuses(player:getID(), job, levels, false)
    end

    local function start(job, level)
        player:changesJob(xi.job.NONE)
        player:changeJob(job)
        local success, reason = xi.roguelite.start(player, player:getCompanions())
        assert(success, reason)
        wait(12)
        for _, member in ipairs(xi.roguelite.getMembers(player)) do
            member:setLevel(level)
        end

        wait(2)
        assert(player:getMainJob() == job and player:getMainLvl() == level, 'the wrong job or level')
    end

    -- An enemy of the run that stands next to the player, and neither moves, hits nor dies
    local function getEnemy()
        local place = player:getInstance() or player:getZone()
        for _, mob in pairs(place:getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID()
            then
                mob:setUnkillable(true)
                mob:setAutoAttackEnabled(false)
                mob:setMobAbilityEnabled(false)
                mob:setMobMod(xi.mobMod.NO_MOVE, 1)
                mob:clearPath()
                mob:setPos(player:getXPos() + 2, player:getYPos(), player:getZPos())
                player:lookAt(mob:getPos())
                wait(2)
                return mob
            end
        end

        error('no enemy')
    end

    local function wearBow()
        player:addItem(xi.item.SHORTBOW)
        player:addItem(xi.item.WOODEN_ARROW, 99)
        player:equipItem(xi.item.SHORTBOW, nil, xi.slot.RANGED)
        player:equipItem(xi.item.WOODEN_ARROW, nil, xi.slot.AMMO)
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
        xi.companion.create(player, 'Mira', xi.race.MITHRA, xi.job.MNK, 1)
        xi.companion.create(player, 'Tora', xi.race.TARU_F, xi.job.WHM, 1)
        stub('xi.roguelite.openMenu')
        stub('xi.roguelite.openStartMenu')
        xi.roguelite.bonusObjectives = {}
        buyNothing()
    end)

    after_each(function()
        buyNothing() -- Later tests can get the same account
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
        xi.roguelite.bonusObjectives = bonusObjectives
    end)

    it('know everything that the launcher sells', function()
        for _, job in ipairs(jobs) do
            buyAll(job)
            local bonuses = player:getRogueliteBonuses()
            assert(#bonuses > 20, string.format('job %d has %d bonuses', job, #bonuses))
            for _, bonus in ipairs(bonuses) do
                for name in pairs(bonus.effects) do
                    assert(xi.roguelite.jobEffects[name], string.format('%s of job %d does nothing', name, job))
                end
            end
        end
    end)

    for _, job in ipairs(jobs) do
        it(string.format('teach job %d abilities that all work', job), function()
            buyAll(job)
            start(job, 75)
            wearBow()

            local enemy = getEnemy()
            for name, effect in pairs(xi.roguelite.jobEffects) do
                local isBought = false
                for _, bonus in ipairs(xi.roguelite.runs[player:getID()].bonuses) do
                    isBought = isBought or bonus.effects[name] ~= nil
                end

                if effect.ability and isBought then
                    assert(player:knowsAbility(effect.ability), string.format('%s is not known', name))

                    local ability = GetAbility(effect.ability)
                    local target  = player
                    if usedOnEnemy[effect.ability] then
                        target = enemy
                    elseif usedOnOthers[effect.ability] then
                        target = xi.roguelite.getMembers(player)[2]
                        target:setPos(player:getXPos(), player:getYPos(), player:getZPos())
                    end

                    enemy:setPos(player:getXPos() + 2, player:getYPos(), player:getZPos())
                    player:resetRecasts()
                    player:setHP(player:getMaxHP())
                    player.actions:useAbility(target, effect.ability)
                    wait(3)
                    assert(player:hasRecast(xi.recast.ABILITY, ability:getRecastID(), 0), string.format('%s could not be used', name))
                end
            end
        end)
    end

    it('make an ability ready sooner', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 5, 12, 29 }, false)
        start(xi.job.WAR, 15) -- Provoke in 25 seconds, not 30
        local enemy = getEnemy()
        local recast
        player:addListener('ABILITY_USE', 'TEST_RECAST', function(user, target, ability, action)
            recast = action:getRecast()
        end)

        player.actions:useAbility(enemy, xi.jobAbility.PROVOKE)
        wait(1)
        assert(recast == 25, string.format('ready after %s seconds', recast))
    end)

    it('make two-hour abilities last longer', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 10, 20 }, false)
        start(xi.job.WAR, 10)
        player.actions:useAbility(player, xi.jobAbility.MIGHTY_STRIKES)
        wait(1)
        local effect = player:getStatusEffect(xi.effect.MIGHTY_STRIKES)
        assert(effect and effect:getDuration() == 50000, string.format('%s', effect and effect:getDuration()))
    end)

    it('teach an ability earlier, only to the job that it was bought for', function()
        xi.test.world:saveLauncherAbility(player:getID(), xi.job.WHM, 'Afflatus Solace and Misery', 2, false)
        start(xi.job.WHM, 17)
        assert(not player:knowsAbility(xi.jobAbility.AFFLATUS_SOLACE), 'too early')
        player:setLevel(18)
        wait(2)
        assert(player:knowsAbility(xi.jobAbility.AFFLATUS_SOLACE), 'Afflatus Solace is not known')
        assert(player:knowsAbility(xi.jobAbility.AFFLATUS_MISERY), 'Afflatus Misery is not known')
        assert(not player:knowsAbility(xi.jobAbility.DIVINE_CARESS), 'knows something that was not bought')
    end)

    it('are listed for the job and the level', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, { 2, 5, 6, 9 }, false)
        xi.test.world:saveLauncherAbility(player:getID(), xi.job.WAR, 'Provoke', 2, false)
        xi.test.world:saveLauncherSkill(player:getID(), xi.job.WAR, 'Axe', 2)
        start(xi.job.WAR, 6)
        local run    = xi.roguelite.runs[player:getID()]
        local hp     = player:getMod(xi.mod.HP)
        local listed = table.concat(xi.roguelite.describeJobBonuses(player, run), '; ')
        assert(listed == '"Provoke": known from level 1; "Provoke": recast -2 sec; Axe skill: S-; Double Attack +1%; Max HP +20', listed)
        assert(hp == 20, string.format('%d HP', hp))

        player:setLevel(5)
        wait(2)
        listed = table.concat(xi.roguelite.describeJobBonuses(player, run), '; ')
        assert(not string.find(listed, 'Max HP'), listed)
    end)

    it('raise skills, and every rank counts', function()
        start(xi.job.RNG, 10)
        local last = player:getSkillLevel(xi.skill.ARCHERY)
        for steps = 1, 3 do
            xi.test.world:saveLauncherSkill(player:getID(), xi.job.RNG, 'Archery', steps)
            local run = xi.roguelite.runs[player:getID()]
            run.skills = player:getRogueliteSkills()
            run.jobBonuses[player:getID()] = nil
            xi.roguelite.updateJobBonuses(player, run)
            local skill = player:getSkillLevel(xi.skill.ARCHERY)
            assert(skill > last, string.format('%d after rank %d, %d before', skill, steps, last))
            last = skill
        end
    end)

    it('strengthen Sharpshot and Eagle Eye Shot', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.RNG, { 4, 8, 11, 14 }, false)
        start(xi.job.RNG, 15)
        local crit   = player:getMod(xi.mod.CRITHITRATE)
        local enmity = player:getMod(xi.mod.ENMITY)
        player.actions:useAbility(player, xi.jobAbility.SHARPSHOT)
        wait(1)
        assert(player:hasStatusEffect(xi.effect.SHARPSHOT))
        assert(player:getMod(xi.mod.CRITHITRATE) == crit + 3, 'no critical hit rate')
        assert(player:getMod(xi.mod.ENMITY) == enmity - 10, 'no less enmity')
        assert(player:getLocalVar(var.EAGLE_EYE_SHOT_DAMAGE) == 5, 'no Eagle Eye Shot damage')
    end)

    it('let Decoy Shot send enmity to the one in front', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.RNG, { 9, 18 }, false)
        start(xi.job.RNG, 20)
        wearBow()
        local enemy = getEnemy()
        local x     = player:getXPos()
        local y     = player:getYPos()
        local z     = player:getZPos()
        local tank  = xi.roguelite.getMembers(player)[2]
        for _, offset in ipairs({ { 8, 0 }, { -8, 0 }, { 0, 8 }, { 0, -8 } }) do -- One of them is not behind a wall
            enemy:setPos(x + offset[1], y, z + offset[2])
            tank:setPos(x + offset[1] / 2, y, z + offset[2] / 2)
            if player:canSee(enemy) then
                break
            end
        end

        player:lookAt(enemy:getPos())
        player:addMod(xi.mod.RACC, 1000)
        player.actions:useAbility(player, xi.jobAbility.DECOY_SHOT)
        wait(1)
        local decoy = player:getStatusEffect(xi.effect.DECOY_SHOT)
        assert(decoy and decoy:getPower() == 35 and decoy:getSubPower() == 10, 'the wrong limits')

        player:addMod(xi.mod.RANGED_DMG_RATING, 100)
        local own  = 0
        local sent = 0
        player:addListener('RANGE_STATE_EXIT', 'TEST_DECOY_SHOT', function()
            own  = math.max(own, enemy:getCE(player))
            sent = math.max(sent, enemy:getCE(tank) - 1000)
        end)

        for _ = 1, 5 do -- Some shots miss
            enemy:setHP(enemy:getMaxHP())
            enemy:setCE(tank, 1000)
            player.actions:rangedAttack(enemy)
            wait(8)
        end

        assert(own > 0, 'no shot landed')
        assert(sent > 0, 'the shots gave the tank no enmity')
    end)

    it('stack Hover Shot while the ranger moves', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.RNG, { 33 }, false)
        start(xi.job.RNG, 33)
        wearBow()
        local enemy = getEnemy()
        player.actions:useAbility(player, xi.jobAbility.HOVER_SHOT)
        wait(1)
        local racc = player:getMod(xi.mod.RACC)
        for shot, move in ipairs({ 0, 2, 2, 0 }) do
            player:setPos(player:getXPos() - move, player:getYPos(), player:getZPos())
            player.actions:rangedAttack(enemy)
            wait(8)
            local stacks = ({ 1, 2, 3, 1 })[shot]
            assert(player:getStatusEffect(xi.effect.HOVER_SHOT):getPower() == stacks, string.format('shot %d: %d', shot, player:getStatusEffect(xi.effect.HOVER_SHOT):getPower()))
            assert(player:getMod(xi.mod.RACC) == racc + 4 * stacks, 'the wrong accuracy')
        end
    end)

    it('are used by companions too', function()
        buyAll(xi.job.MNK)
        start(xi.job.WAR, 49)
        local monk = xi.roguelite.getMembers(player)[2]
        assert(monk:getMainJob() == xi.job.MNK and monk:knowsAbility(xi.jobAbility.MANTRA), 'the monk does not know Mantra')

        local enemy = getEnemy()
        player.actions:engage(enemy)
        for _ = 1, 20 do
            wait(1)
            if monk:hasStatusEffect(xi.effect.MAX_HP_BOOST) then
                break
            end
        end

        assert(monk:hasStatusEffect(xi.effect.MAX_HP_BOOST), 'the monk did not use Mantra')
    end)

    it('share the Wide Scan of a companion with the player, with names', function()
        for _, companion in ipairs(player:getCompanions()) do
            player:dismissCompanion(companion.id)
        end

        player:unlockJob(xi.job.RNG)
        xi.companion.create(player, 'Robin', xi.race.HUME_M, xi.job.RNG, 1)
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.RNG, { 1 }, false)
        local success, reason = xi.roguelite.start(player, { assert(xi.companion.find(player, 'Robin')) })
        assert(success, reason)
        wait(12)
        assert(#xi.roguelite.getMembers(player) == 2, 'the ranger is missing')

        local request = ffi.new('uint8_t[8]')
        request[4]    = 1 -- SendFlg
        player.packets:clear()
        player.packets:send(0x0F4, request, 8)

        -- The client does not know the enemies of a run, and only shows them with type 0 and a name
        local found = 0
        for _, received in ipairs(player.packets:getIncoming()) do
            if
                received.type == 0x0F4 and
                packetReader.readU16(received.data, 0x04) >= 0x700
            then
                found = found + 1
                assert(bit.rshift(packetReader.readU16(received.data, 0x06), 8) == 0, 'the wrong type')
                assert(packetReader.readString(received.data, 0x0C, 16) ~= '', 'no name')
            end
        end

        assert(found > 0, 'found nothing')
    end)

    it('let Divine Caress stop an ailment that was cured', function()
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WHM, { 64 }, false)
        start(xi.job.WHM, 64)
        player:addSpell(xi.magic.spell.POISONA, { silentLog = true })
        player.actions:useAbility(player, xi.jobAbility.DIVINE_CARESS)
        wait(1)
        player:addStatusEffect(xi.effect.POISON, { power = 1, duration = 60, origin = player })
        player.actions:useSpell(player, xi.magic.spell.POISONA)
        wait(6)
        assert(not player:hasStatusEffect(xi.effect.POISON), 'not cured')
        assert(not player:hasStatusEffect(xi.effect.DIVINE_CARESS_I), 'not used up')
        player:addStatusEffect(xi.effect.BLINDNESS, { power = 1, duration = 60, origin = player })
        assert(player:hasStatusEffect(xi.effect.BLINDNESS), 'stops something else')
        player:addStatusEffect(xi.effect.POISON, { power = 1, duration = 60, origin = player })
        assert(not player:hasStatusEffect(xi.effect.POISON), 'not stopped')
        player:addStatusEffect(xi.effect.POISON, { power = 1, duration = 60, origin = player })
        assert(player:hasStatusEffect(xi.effect.POISON), 'stopped twice')
    end)
end)
