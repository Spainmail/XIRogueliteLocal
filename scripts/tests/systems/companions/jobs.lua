-----------------------------------
-- How companions play each job, see scripts/globals/companion_jobs.lua and companion_tactics.lua
-----------------------------------

describe('Companion jobs', function()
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

    local function findMember(companionId)
        for _, member in ipairs(player:getParty()) do
            if
                member:getID() == companionId and
                member:getZoneID() == player:getZoneID()
            then
                return member
            end
        end
    end

    local function wait(seconds, condition)
        for _ = 1, seconds do
            if condition and condition() then
                return true
            end

            xi.test.world:skipTime(1)
            xi.test.world:tick()
        end

        return condition ~= nil and condition()
    end

    -- Calls a companion of the job, with a list of { slot, item }
    local function call(job, level, gear, name)
        player:unlockJob(job)
        assert(xi.companion.create(player, name or 'Mira', xi.race.HUME_M, job, 0))

        local companion = assert(xi.companion.find(player, name or 'Mira'))
        player:setCompanionLevel(companion.id, level)
        assert(xi.companion.call(player, companion))
        wait(1)

        for _, worn in ipairs(gear or {}) do
            player:addItem(worn[2])
            assert(player:equipCompanion(companion.id, worn[1], worn[2]) == xi.companion.result.OK, string.format('can not wear item %d', worn[2]))
        end

        return assert(findMember(companion.id)), companion.id
    end

    -- Until the condition holds
    local function fight(seconds, condition)
        mob:updateClaim(player)
        mob:addEnmity(player, 5000, 5000)

        for _ = 1, 5 do
            if not player:isEngaged() then
                player.actions:engage(mob)
                wait(1)
            end
        end

        assert(player:isEngaged(), 'precondition: the player is fighting')
        return wait(seconds, condition)
    end

    -- What the member uses, by id
    local function listen(member, event)
        local used = {}
        member:addListener(event, string.format('COMPANION_JOBS_%s', event), function(_, _, action)
            used[action:getID()] = (used[action:getID()] or 0) + 1
        end)

        return used
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 75 })
        mob    = player.entities:get('Wild_Rabbit')
        mob:respawn()
        mob:clearPath()
        keepAlive(mob)
        player.entities:moveTo(mob:getID())
    end)

    local petJobs =
    {
        { name = 'beastmasters',  job = xi.job.BST, level = 30, petId = xi.petId.TIGER_FAMILIAR,  gear = { { xi.slot.AMMO, xi.item.JUG_OF_MEAT_BROTH } } },
        { name = 'dragoons',      job = xi.job.DRG, level =  1, petId = xi.petId.WYVERN          },
        { name = 'summoners',     job = xi.job.SMN, level =  1, petId = xi.petId.CARBUNCLE       },
        { name = 'puppetmasters', job = xi.job.PUP, level =  1, petId = xi.petId.HARLEQUIN_FRAME },
    }

    for _, case in ipairs(petJobs) do
        it(string.format('calls and sends the pets of %s', case.name), function()
            local member = call(case.job, case.level, case.gear)
            assert(fight(40, function()
                local pet = member:getPet()
                return pet ~= nil and pet:getTarget() ~= nil and pet:getTarget():getID() == mob:getID()
            end), 'no pet fights')

            assert(member:getPet():getPetID() == case.petId, string.format('got pet %d', member:getPet():getPetID()))
        end)
    end

    local earlyPets =
    {
        { level =  1, jug = xi.item.JUG_OF_CARROT_BROTH,  petId = xi.petId.HARE_FAMILIAR,    move = xi.jobAbility.FOOT_KICK    },
        { level =  6, jug = xi.item.JUG_OF_HERBAL_BROTH,  petId = xi.petId.SHEEP_FAMILIAR,   move = xi.jobAbility.LAMB_CHOP    },
        { level = 11, jug = xi.item.JUG_OF_HUMUS,         petId = xi.petId.FLOWERPOT_BILL,   move = xi.jobAbility.HEAD_BUTT    },
        { level = 17, jug = xi.item.JUG_OF_SEEDBED_SOIL,  petId = xi.petId.FUNGUAR_FAMILIAR, move = xi.jobAbility.QUEASYSHROOM },
    }

    for _, case in ipairs(earlyPets) do
        it(string.format('uses the moves of pet %d at level %d with Ready', case.petId, case.level), function()
            local member = call(xi.job.BST, case.level, { { xi.slot.AMMO, case.jug } })
            member:setRunBonuses({ abilities = { xi.jobAbility.SIC, xi.jobAbility.READY } })

            local used = listen(member, 'ABILITY_USE')
            assert(fight(60, function()
                return used[case.move] ~= nil
            end), 'used no move')

            assert(member:getPet():getPetID() == case.petId, string.format('got pet %d', member:getPet():getPetID()))
        end)
    end

    -- Abilities at a level where a support job already gives them
    local supportCases =
    {
        { name = 'provokes as PLD/WAR',        job = xi.job.PLD, support = xi.job.WAR, level = 20, ability = xi.jobAbility.PROVOKE      },
        { name = 'dances a samba as SAM/DNC',  job = xi.job.SAM, support = xi.job.DNC, level = 20, ability = xi.jobAbility.DRAIN_SAMBA  },
        { name = 'cures as SAM/DNC',           job = xi.job.SAM, support = xi.job.DNC, level = 40, ability = xi.jobAbility.CURING_WALTZ, hurt = true },
        { name = 'rolls as RNG/COR',           job = xi.job.RNG, support = xi.job.COR, level = 20, ability = xi.jobAbility.CORSAIRS_ROLL },
        { name = 'uses Light Arts as WHM/SCH', job = xi.job.WHM, support = xi.job.SCH, level = 20, ability = xi.jobAbility.LIGHT_ARTS   },
        { name = 'uses Dark Arts as BLM/SCH',  job = xi.job.BLM, support = xi.job.SCH, level = 20, ability = xi.jobAbility.DARK_ARTS    },
    }

    for _, case in ipairs(supportCases) do
        it(string.format('%s', case.name), function()
            local member = call(case.job, case.level)
            local used   = listen(member, 'ABILITY_USE') -- Arts come before the fight
            member:changesJob(case.support)
            member:setsLevel(case.level / 2)
            wait(1)

            assert(fight(60, function()
                member:setTP(500)
                if case.hurt then
                    member:setHP(member:getMaxHP() / 4)
                end

                return used[case.ability] ~= nil
            end), 'never used it')
        end)
    end

    it('leaves the enemy to the tank as a mage with a support warrior', function()
        local member = call(xi.job.BLM, 20)
        member:changesJob(xi.job.WAR)
        member:setsLevel(10)
        wait(1)

        local used = listen(member, 'ABILITY_USE')
        fight(20)
        assert(not used[xi.jobAbility.PROVOKE], 'provoked')
    end)

    it('gets the enemy back with Shield Bash and cures as a paladin without a warrior\'s help', function()
        local member = call(xi.job.PLD, 20, { { xi.slot.SUB, xi.item.LAUAN_SHIELD } })
        local used   = listen(member, 'ABILITY_USE')
        local cures  = listen(member, 'MAGIC_USE')
        assert(fight(60, function()
            player:setHP(player:getMaxHP() * 0.7)
            mob:addEnmity(player, 5000, 5000)

            return used[xi.jobAbility.SHIELD_BASH] ~= nil and next(cures) ~= nil
        end), 'did nothing for its enmity')
    end)

    it('is noticed by other enemies once one is after it', function()
        local member = call(xi.job.WAR, 20)
        fight(10, function()
            return member:isEngaged()
        end)

        local other
        for _, enemy in pairs(player:getZone():getMobs()) do
            if
                enemy:isSpawned() and
                enemy:isAlive() and
                not enemy:isEngaged() and
                enemy:getID() ~= mob:getID()
            then
                other = enemy
                break
            end
        end

        assert(other, 'precondition: another enemy')
        other:setAggressive(true)
        other:setMobMod(xi.mobMod.ALWAYS_AGGRO, 1)
        other:setMobMod(xi.mobMod.DETECTION, xi.detects.HEARING)
        other:setMobMod(xi.mobMod.SOUND_RANGE, 20)
        mob:addEnmity(member, 100, 100)

        local pos = member:getPos()
        other:setPos(pos.x + 2, pos.y, pos.z)
        local noticed = wait(5, function()
            return other:isEngaged() and other:getTarget() ~= nil and other:getTarget():getID() == member:getID()
        end)

        DespawnMob(other:getID())
        assert(noticed, 'left it alone')
    end)

    it('takes its pet to the next zone', function()
        local member, companionId = call(xi.job.DRG, 50)
        assert(wait(20, function()
            return member:getPet() ~= nil
        end), 'no wyvern came')

        player:gotoZone(xi.zone.EAST_RONFAURE)
        assert(wait(40, function()
            local arrived = findMember(companionId)
            return arrived ~= nil and arrived:getPet() ~= nil and arrived:getZoneID() == xi.zone.EAST_RONFAURE
        end), 'the wyvern stayed behind')
    end)

    it('uses the jug pet\'s own moves', function()
        local member = call(xi.job.BST, 30, { { xi.slot.AMMO, xi.item.JUG_OF_MEAT_BROTH } })
        local used   = listen(member, 'ABILITY_USE')
        assert(fight(60, function()
            return used[xi.jobAbility.RAZOR_FANG] ~= nil
        end), 'the tiger never bit')
    end)

    it('uses blood pacts, and sends the avatar away after the fight', function()
        local member = call(xi.job.SMN, 50)
        local used   = listen(member, 'ABILITY_USE')
        assert(fight(60, function()
            local count = 0
            for abilityId in pairs(used) do
                if abilityId >= xi.jobAbility.HEALING_RUBY then
                    count = count + 1
                end
            end

            return count >= 2
        end), 'no two blood pacts')

        DespawnMob(mob:getID())
        assert(wait(30, function()
            return member:getPet() == nil
        end), 'the avatar stayed')
    end)

    it('cures with Carbuncle when nobody else does', function()
        local member = call(xi.job.SMN, 30)
        local used   = listen(member, 'ABILITY_USE')
        player:setHP(math.floor(player:getMaxHP() * 0.3))
        assert(fight(40, function()
            return used[xi.jobAbility.HEALING_RUBY] ~= nil
        end), 'no Healing Ruby')
    end)

    it('gives the automaton a frame for the party', function()
        local member = call(xi.job.PUP, 30)
        assert(member:getAutomatonFrame() == xi.automaton.frame.STORMWAKER, 'no caster without a healer')

        player:dismissCompanion(member:getID())
        wait(5)
        call(xi.job.WHM, 30, nil, 'Nola')

        local second = call(xi.job.PUP, 30, nil, 'Puppo')
        assert(second:getAutomatonFrame() ~= xi.automaton.frame.STORMWAKER, 'a caster next to a healer')
    end)

    it('uses maneuvers', function()
        local member = call(xi.job.PUP, 30, { { xi.slot.RANGED, xi.item.ANIMATOR } })
        local used   = listen(member, 'ABILITY_USE')
        assert(fight(120, function()
            return used[xi.jobAbility.LIGHT_MANEUVER] and used[xi.jobAbility.ICE_MANEUVER]
        end), 'not two maneuvers')
    end)

    it('casts blue magic', function()
        local member = call(xi.job.BLU, 50, { { xi.slot.MAIN, xi.item.BRONZE_SWORD } })
        local cast   = listen(member, 'MAGIC_USE')
        assert(#member:getSetBlueSpells() >= 8, string.format('only %d spells are set', #member:getSetBlueSpells()))
        assert(fight(60, function()
            return cast[xi.magic.spell.REFUELING] and cast[xi.magic.spell.SICKLE_SLASH]
        end), 'neither haste nor an attack')

        player:setHP(math.floor(player:getMaxHP() * 0.3))
        assert(fight(40, function()
            return cast[xi.magic.spell.WILD_CARROT] ~= nil
        end), 'no cure')
    end)

    it('keeps two rolls up', function()
        local member = call(xi.job.COR, 50)
        assert(fight(200, function()
            return member:hasStatusEffect(xi.effect.CHAOS_ROLL) and
                member:hasStatusEffect(xi.effect.FIGHTERS_ROLL) and
                player:hasStatusEffect(xi.effect.FIGHTERS_ROLL)
        end), 'not two rolls')
    end)

    it('uses Quick Draw', function()
        local member = call(xi.job.COR, 50, { { xi.slot.RANGED, xi.item.FIREFLY }, { xi.slot.AMMO, xi.item.BRONZE_BULLET } })
        local used   = listen(member, 'ABILITY_USE')
        assert(fight(60, function()
            for abilityId = xi.jobAbility.FIRE_SHOT, xi.jobAbility.WATER_SHOT do
                if used[abilityId] then
                    return true
                end
            end

            return false
        end), 'no Quick Draw')
    end)

    it('changes arts with the party', function()
        local member = call(xi.job.SCH, 40)
        assert(wait(30, function()
            return member:hasStatusEffect(xi.effect.ADDENDUM_WHITE)
        end), 'no Addendum: White')

        call(xi.job.WHM, 40, nil, 'Nola')
        assert(wait(60, function()
            return member:hasStatusEffect(xi.effect.ADDENDUM_BLACK)
        end), 'no Addendum: Black')
    end)

    it('casts ninjutsu without tools', function()
        local member = call(xi.job.NIN, 50, { { xi.slot.MAIN, xi.item.KUNAI } })
        assert(fight(30, function()
            return member:hasStatusEffect(xi.effect.COPY_IMAGE)
        end), 'no Utsusemi')
    end)

    describe('with two dancers', function()
        local dancer
        local support
        local theirs
        local mine

        before_each(function()
            support = call(xi.job.SAM, 60, nil, 'Mira')
            support:changesJob(xi.job.DNC)
            support:setsLevel(30)
            dancer = call(xi.job.DNC, 60, nil, 'Nora')
            mine   = listen(support, 'ABILITY_USE')
            theirs = listen(dancer, 'ABILITY_USE')
        end)

        it('leaves samba to the main job, and uses another step', function()
            fight(40, function()
                support:setTP(900)
                dancer:setTP(900)
                return theirs[xi.jobAbility.QUICKSTEP] and mine[xi.jobAbility.BOX_STEP]
            end)

            assert(theirs[xi.jobAbility.DRAIN_SAMBA_II], 'the main dancer has no samba')
            assert(not mine[xi.jobAbility.DRAIN_SAMBA], 'two sambas')
            assert(theirs[xi.jobAbility.QUICKSTEP] and mine[xi.jobAbility.BOX_STEP], 'not two different steps')
        end)

        it('leaves waltzes to the main job', function()
            fight(5)
            dancer:setTP(900)
            support:setTP(900)
            player:setHP(player:getMaxHP() * 0.45)
            wait(8)
            assert(theirs[xi.jobAbility.CURING_WALTZ_III], 'the main dancer did not help')
            assert(not mine[xi.jobAbility.CURING_WALTZ] and not mine[xi.jobAbility.CURING_WALTZ_II], 'both helped')
        end)

        it('takes over when the main job can\'t', function()
            fight(40, function()
                support:setTP(900)
                dancer:setTP(0)
                return mine[xi.jobAbility.DRAIN_SAMBA]
            end)

            assert(mine[xi.jobAbility.DRAIN_SAMBA], 'nobody dances')
        end)
    end)

    it('never gives up its life with Mijin Gakure', function()
        local member = call(xi.job.NIN, 50, { { xi.slot.MAIN, xi.item.KUNAI } })
        local used   = listen(member, 'ABILITY_USE')
        member:setHP(math.floor(member:getMaxHP() * 0.2))
        fight(60)
        assert(member:isAlive() and not used[xi.jobAbility.MIJIN_GAKURE], 'used Mijin Gakure')
    end)

    it('casts dark magic', function()
        local member = call(xi.job.DRK, 50)
        local cast   = listen(member, 'MAGIC_USE')
        assert(fight(60, function()
            return cast[xi.magic.spell.ABSORB_STR] ~= nil
        end), 'no Absorb-STR')
    end)

    -- What the launcher sells, far below the levels of the abilities
    local bought =
    {
        { name = 'bards',         job = xi.job.BRD, abilities = { xi.jobAbility.NIGHTINGALE, xi.jobAbility.TROUBADOUR, xi.jobAbility.MARCATO } },
        { name = 'beastmasters',  job = xi.job.BST, abilities = { xi.jobAbility.KILLER_INSTINCT, xi.jobAbility.SPUR }, gear = { { xi.slot.AMMO, xi.item.JUG_OF_MEAT_BROTH } } },
        { name = 'blue mages',    job = xi.job.BLU, abilities = { xi.jobAbility.EFFLUX, xi.jobAbility.DIFFUSION } },
        { name = 'corsairs',      job = xi.job.COR, abilities = { xi.jobAbility.TRIPLE_SHOT, xi.jobAbility.RANDOM_DEAL }, gear = { { xi.slot.RANGED, xi.item.FIREFLY }, { xi.slot.AMMO, xi.item.BRONZE_BULLET } } },
        { name = 'dancers',       job = xi.job.DNC, abilities = { xi.jobAbility.PRESTO, xi.jobAbility.NO_FOOT_RISE, xi.jobAbility.HASTE_SAMBA }, healer = true },
        { name = 'dark knights',  job = xi.job.DRK, abilities = { xi.jobAbility.DIABOLIC_EYE, xi.jobAbility.SCARLET_DELIRIUM } },
        { name = 'dragoons',      job = xi.job.DRG, abilities = { xi.jobAbility.SPIRIT_JUMP, xi.jobAbility.SOUL_JUMP, xi.jobAbility.ANGON, xi.jobAbility.DEEP_BREATHING }, gear = { { xi.slot.MAIN, xi.item.HARPOON } } },
        { name = 'ninjas',        job = xi.job.NIN, abilities = { xi.jobAbility.INNIN } },
        { name = 'paladins',      job = xi.job.PLD, abilities = { xi.jobAbility.DIVINE_EMBLEM }, level = 37 },
        { name = 'samurai',       job = xi.job.SAM, abilities = { xi.jobAbility.HAGAKURE, xi.jobAbility.SEKKANOKI, xi.jobAbility.SENGIKORI } },
        { name = 'scholars',      job = xi.job.SCH, abilities = { xi.jobAbility.EBULLIENCE }, healer = true, level = 35 },
        { name = 'summoners',     job = xi.job.SMN, abilities = { xi.jobAbility.AVATARS_FAVOR, xi.jobAbility.APOGEE } },
    }

    for _, case in ipairs(bought) do
        it(string.format('uses the abilities that are bought for %s', case.name), function()
            local member = call(case.job, case.level or 30, case.gear)
            if case.healer then
                call(xi.job.WHM, 30, nil, 'Nola')
            end

            member:setRunBonuses({ abilities = case.abilities })

            local used    = listen(member, 'ABILITY_USE')
            local missing = nil
            assert(fight(120, function()
                missing = nil
                for _, abilityId in ipairs(case.abilities) do
                    if not used[abilityId] then
                        missing = abilityId
                    end
                end

                return missing == nil
            end), string.format('did not use ability %d, HP %d%%, pet: %s', missing or 0, member:getHPP(), tostring(member:getPet() and member:getPet():checkDistance(mob))))
        end)
    end

    it('swaps its HP with a healthier automaton', function()
        local member = call(xi.job.PUP, 30)
        member:setRunBonuses({ abilities = { xi.jobAbility.ROLE_REVERSAL } })
        assert(fight(40, function()
            return member:getPet() ~= nil
        end), 'no automaton came')

        local used = listen(member, 'ABILITY_USE')
        member:setHP(1)
        assert(fight(20, function()
            return used[xi.jobAbility.ROLE_REVERSAL] ~= nil
        end), 'no Role Reversal')
    end)

    it('trades finishing moves for TP', function()
        local member = call(xi.job.DNC, 50)
        local used   = listen(member, 'ABILITY_USE')
        assert(fight(120, function()
            return used[xi.jobAbility.REVERSE_FLOURISH] ~= nil
        end), 'no Reverse Flourish')
    end)

    -- Abilities from merits come at 75, and one that it never got must not stop the rest
    it('still shoots at level 75', function()
        local member = call(xi.job.RNG, 75, { { xi.slot.RANGED, xi.item.SHORTBOW }, { xi.slot.AMMO, xi.item.WOODEN_ARROW } })
        local shots  = 0
        member:addListener('RANGE_STATE_EXIT', 'COMPANION_JOBS_TEST', function()
            shots = shots + 1
        end)

        assert(fight(60, function()
            return shots >= 3
        end), string.format('shot %d times', shots))
    end)
end)
