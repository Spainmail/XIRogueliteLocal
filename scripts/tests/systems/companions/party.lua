-----------------------------------
-- Companions in the party: calling, stats, fighting and experience
-----------------------------------

local ffi = require('ffi')

describe('Companion party', function()
    ---@type CClientEntityPair
    local player
    local mob

    -- Leaves no enmity or claim behind for the next test
    local keepAlive = xi.test.helpers.useUnkillableMob(function(target)
        for _, companion in ipairs(player:getCompanions()) do
            player:dismissCompanion(companion.id)
        end

        DespawnMob(target:getID())
        xi.test.world:skipTime(5)
    end)

    local jobs =
    {
        'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG',
        'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN',
    }

    local function expectEqual(expected, actual, what)
        assert(actual == expected, string.format('%s: expected %s, got %s', what or 'value', tostring(expected), tostring(actual)))
    end

    local function make(name, job, level)
        player:unlockJob(job)
        local success, reason = xi.companion.create(player, name, xi.race.HUME_M, job, 0)
        assert(success, reason)

        local companion = assert(xi.companion.find(player, name))
        expectEqual(xi.companion.result.OK, player:setCompanionLevel(companion.id, level))
        return companion
    end

    local function equip(companion, slot, itemId)
        player:addItem(itemId)
        expectEqual(xi.companion.result.OK, player:equipCompanion(companion.id, slot, itemId))
    end

    local function members()
        local list = {}
        for _, member in ipairs(player:getPartyWithTrusts()) do
            if member:isCompanion() then
                table.insert(list, member)
            end
        end

        return list
    end

    local function call(companion)
        local success, reason = xi.companion.call(player, companion)
        assert(success, reason)
        xi.test.world:skipTime(1)

        for _, member in ipairs(members()) do
            if member:getCompanionId() == companion.id then
                return member
            end
        end

        error('the companion did not join the party')
    end

    -- Companions arrive when the client says it is ready, which the test zone-in leaves out
    local function enterZone(zoneId)
        player:gotoZone(zoneId)
        local gameOk = ffi.new('uint8_t[12]')
        player.packets:send(0x00C, gameOk, assert(ffi.sizeof(gameOk)))
        xi.test.world:skipTime(1)
    end

    local function fight(seconds)
        player:setCharVar('TrustEngageType', 1)
        mob:updateClaim(player)
        mob:updateEnmity(player)

        -- The mob can need a moment after respawning
        for _ = 1, 5 do
            if not player:isEngaged() then
                player.actions:engage(mob)
                xi.test.world:skipTime(1)
                xi.test.world:tick()
            end
        end

        assert(player:isEngaged(), 'precondition: the player is fighting')

        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick()
        end
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75 })
        mob    = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
    end)

    it('joins with its own name, jobs and level', function()
        local companion = make('Mira', xi.job.WHM, 40)
        player:setCompanionJobs(companion.id, xi.job.WHM, xi.job.BLM)

        local member = call(companion)
        expectEqual('Mira', member:getPacketName())
        expectEqual(xi.job.WHM, member:getMainJob())
        expectEqual(xi.job.BLM, member:getSubJob())
        expectEqual(40, member:getMainLvl())
        expectEqual(1, member:getSubLvl())
        assert(member:getMP() > 0, 'a white mage has no MP')
    end)

    it('has the stats of a player like them', function()
        local companion = make('Mira', xi.job.WAR, 75)
        local member    = call(companion)
        local twin      = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75, race = xi.race.HUME_M })
        twin:capAllSkills()

        for _, name in ipairs({ 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR' }) do
            expectEqual(twin:getStat(xi.mod[name]), member:getStat(xi.mod[name]), name)
        end

        expectEqual(twin:getMaxHP(), member:getMaxHP(), 'HP')
        expectEqual(twin:getSkillLevel(xi.skill.GREAT_AXE), member:getSkillLevel(xi.skill.GREAT_AXE), 'skill')
    end)

    it('wears its gear', function()
        local companion = make('Mira', xi.job.WAR, 10)
        local bare      = call(companion)
        local defense   = bare:getStat(xi.mod.DEF)
        player:dismissCompanion(companion.id)
        xi.test.world:skipTime(5)

        equip(companion, xi.slot.MAIN, xi.item.BRONZE_AXE)
        equip(companion, xi.slot.SUB, xi.item.LAUAN_SHIELD)
        equip(companion, xi.slot.BODY, xi.item.BRONZE_HARNESS)

        local dressed = call(companion)
        assert(dressed:getStat(xi.mod.DEF) > defense, 'armor gives no defense')
        expectEqual(xi.skill.AXE, dressed:getWeaponSkillType(xi.slot.MAIN))
        expectEqual(8, dressed:getWeaponDmg())
        assert(dressed:getShieldSize() > 0, 'the shield is not worn')
        expectEqual(xi.companion.result.CALLED_OUT, player:unequipCompanion(companion.id, xi.slot.MAIN))
    end)

    it('can not be called twice, and leaves when dismissed', function()
        local companion = make('Mira', xi.job.WAR, 10)
        call(companion)
        assert(not xi.companion.call(player, companion), 'called twice')
        expectEqual(1, #members())

        assert(player:dismissCompanion(companion.id), 'was not dismissed')
        xi.test.world:skipTime(5)
        expectEqual(0, #members())
        assert(not player:dismissCompanion(companion.id), 'dismissed twice')
    end)

    it('fills the party up to six', function()
        local names = { 'Mira', 'Tolo', 'Bren', 'Sella', 'Garo', 'Nim' }
        for index = 1, 5 do
            call(make(names[index], xi.job.WAR, 10))
        end

        expectEqual(5, #members())
        assert(not xi.companion.call(player, make(names[6], xi.job.WAR, 10)), 'a seventh member joined')
    end)

    it('follows the player to the next zone as it was', function()
        local first  = make('Mira', xi.job.WHM, 40)
        local second = make('Tolo', xi.job.WAR, 40)
        call(second)
        local member = call(first)
        member:setHP(100)
        member:setMP(50)
        member:setTP(700)
        member:addStatusEffect(xi.effect.PROTECT, { power = 10, duration = 600, origin = member })
        member:addStatusEffect(xi.effect.POISON, { power = 1, duration = 600, tick = 3, origin = member })
        member:addRecast(xi.recast.ABILITY, xi.recastID.MEDITATE, 600)

        enterZone(xi.zone.EAST_RONFAURE)
        local list = members()
        expectEqual(2, #list, 'companions in the new zone')
        expectEqual('Tolo', list[1]:getPacketName(), 'first in the party')

        local arrived = list[2]
        expectEqual('Mira', arrived:getPacketName(), 'second in the party')
        assert(arrived:getHP() <= 100 and arrived:getHP() > 80, string.format('HP is %d', arrived:getHP()))
        assert(arrived:getMP() >= 50 and arrived:getMP() < 60, string.format('MP is %d', arrived:getMP()))
        expectEqual(700, arrived:getTP(), 'TP')
        assert(arrived:hasStatusEffect(xi.effect.PROTECT), 'Protect was lost')
        assert(arrived:hasStatusEffect(xi.effect.POISON), 'zoning cured poison')
        assert(arrived:hasRecast(xi.recast.ABILITY, xi.recastID.MEDITATE), 'a recast was reset')

        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(2, #members(), 'companions after a second zone change')
    end)

    it('waits outside a town', function()
        call(make('Mira', xi.job.WAR, 10))
        enterZone(xi.zone.METALWORKS)
        expectEqual(0, #members(), 'companions in town')
        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(1, #members(), 'companions after town')
    end)

    it('does not follow once it is dismissed', function()
        local companion = make('Mira', xi.job.WAR, 10)
        call(companion)
        player:dismissCompanion(companion.id)
        xi.test.world:skipTime(5)
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(0, #members(), 'companions')

        call(companion)
        enterZone(xi.zone.METALWORKS)
        assert(player:dismissCompanion(companion.id), 'could not be dismissed while it waits')
        enterZone(xi.zone.WEST_RONFAURE)
        expectEqual(0, #members(), 'companions')
    end)

    it('does not follow once it is defeated', function()
        local member = call(make('Mira', xi.job.WAR, 10))
        member:setHP(0)
        xi.test.world:skipTime(5)
        enterZone(xi.zone.EAST_RONFAURE)
        expectEqual(0, #members(), 'companions')
    end)

    it('is beside the player after a warp inside the zone', function()
        local member = call(make('Mira', xi.job.WAR, 30))
        fight(3)
        player:setPos(-100, -60, 270, 0)
        assert(member:checkDistance(player) < 10, string.format('is %d yalms away', member:checkDistance(player)))
    end)

    it('takes on a gained level at once', function()
        local companion = make('Mira', xi.job.WAR, 14)
        local member    = call(companion)
        local twin      = call(make('Tolo', xi.job.WAR, 15))
        member:setHP(1)

        player:triggerListener('EXPERIENCE_POINTS', player, mob, 20000)
        assert(member:getMainLvl() > 15, 'is still at the old level')

        -- The same as one that is called at that level
        local level = member:getMainLvl()
        player:dismissCompanion(twin:getCompanionId())
        xi.test.world:skipTime(5)
        player:setCompanionLevel(assert(xi.companion.find(player, 'Tolo')).id, level)
        twin = call(assert(xi.companion.find(player, 'Tolo')))
        expectEqual(level, twin:getMainLvl(), 'level')
        expectEqual(twin:getMaxHP(), member:getMaxHP(), 'max HP')
        expectEqual(member:getMaxHP(), member:getHP(), 'HP')
        for _, name in ipairs({ 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR', 'DEF', 'ATT', 'ACC', 'EVA' }) do
            expectEqual(twin:getStat(xi.mod[name]), member:getStat(xi.mod[name]), name)
        end

        for _, name in ipairs({ 'MEVA', 'DOUBLE_ATTACK', 'RESIST_VIRUS', 'DEFENSE_BONUS', 'ATT', 'DEF' }) do
            if xi.mod[name] then
                expectEqual(twin:getMod(xi.mod[name]), member:getMod(xi.mod[name]), name)
            end
        end

        fight(5)
        assert(member:hasStatusEffect(xi.effect.BERSERK), 'did not learn Berserk')
    end)

    it('fights with weapon skills', function()
        local companion = make('Mira', xi.job.WAR, 30)
        equip(companion, xi.slot.MAIN, xi.item.BRONZE_AXE)

        local member       = call(companion)
        local weaponSkills = 0
        member:addListener('WEAPONSKILL_USE', 'TEST_WS', function()
            weaponSkills = weaponSkills + 1
        end)

        fight(5)
        expectEqual(mob:getID(), member:getTarget() and member:getTarget():getID())
        assert(member:hasStatusEffect(xi.effect.BERSERK), 'did not use Berserk')

        member:setTP(3000)
        fight(10)
        assert(weaponSkills > 0, 'did not use a weapon skill')
    end)

    it('only uses abilities of its level', function()
        local companion = make('Mira', xi.job.WAR, 10)
        local member = call(companion)
        fight(10)
        assert(not member:hasStatusEffect(xi.effect.BERSERK), 'used Berserk below level 15')
    end)

    it('shoots with a bow and arrows', function()
        local companion = make('Mira', xi.job.RNG, 10)
        equip(companion, xi.slot.RANGED, xi.item.SHORTBOW)
        equip(companion, xi.slot.AMMO, xi.item.WOODEN_ARROW)

        local member = call(companion)
        local shots  = 0
        member:addListener('RANGE_STATE_EXIT', 'TEST_RANGED', function()
            shots = shots + 1
        end)

        fight(25)
        assert(shots > 0, 'never shot')
    end)

    it('heals the party', function()
        local companion = make('Mira', xi.job.WHM, 30)
        local member = call(companion)
        player:setHP(math.floor(player:getMaxHP() / 5))
        local hurt = player:getHP()
        fight(12)
        assert(player:getHP() > hurt, 'the player was not healed')
        assert(member:getMP() < member:getMaxMP(), 'no MP was spent')
    end)

    for _, jobName in ipairs(jobs) do
        for _, level in ipairs({ 1, 75 }) do
            it(string.format('fights as %s at level %d', jobName, level), function()
                call(make('Mira', xi.job[jobName], level))
                fight(20)
                expectEqual(1, #members(), 'companions left')
            end)
        end
    end

    it('earns the experience its player earns', function()
        local companion = make('Mira', xi.job.WAR, 10)
        call(companion)
        local before = assert(xi.companion.find(player, 'Mira'))

        mob:setUnkillable(false)
        mob:setMobLevel(75)
        player:claimAndKillMob(mob)

        local after = assert(xi.companion.find(player, 'Mira'))
        assert(after.exp > before.exp or after.mainLevel > before.mainLevel, 'no experience was gained')
    end)
end)
