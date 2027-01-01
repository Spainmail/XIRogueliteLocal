-----------------------------------
-- Every job as the player in a run, see docs/roguelite_runs.md
-----------------------------------

describe('Roguelite jobs', function()
    ---@type CClientEntityPair
    local player

    local jobs =
    {
        xi.job.WAR, xi.job.MNK, xi.job.WHM, xi.job.BLM, xi.job.RDM, xi.job.THF, xi.job.PLD, xi.job.DRK, xi.job.BST, xi.job.BRD,
        xi.job.RNG, xi.job.SAM, xi.job.NIN, xi.job.DRG, xi.job.SMN, xi.job.BLU, xi.job.COR, xi.job.PUP, xi.job.DNC, xi.job.SCH,
    }

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function setLevel(level)
        player:setLevel(level)
        xi.roguelite.onLevelUp(player)
        wait(2)
        player:setHP(player:getMaxHP())
        player:setMP(player:getMaxMP())
    end

    local function start(job, level)
        player:changesJob(xi.job.NONE)
        player:changeJob(job)
        local success, reason = xi.roguelite.start(player, {})
        assert(success, reason)
        wait(12)
        assert(player:getMainJob() == job and player:getMainLvl() == 1, 'the wrong job or level')
        if level > 1 then
            setLevel(level)
        end
    end

    -- An enemy that stands next to the player, and neither hits nor dies
    local function getEnemy()
        for _, mob in pairs((player:getInstance() or player:getZone()):getMobs()) do
            if
                mob:isSpawned() and
                mob:isAlive() and
                mob:getLocalVar('RogueliteRun') == player:getID()
            then
                mob:setUnkillable(true)
                mob:setAutoAttackEnabled(false)
                mob:setMobAbilityEnabled(false)
                mob:setMagicCastingEnabled(false)
                mob:setMobMod(xi.mobMod.NO_MOVE, 1)
                mob:clearPath()
                mob:setPos(player:getXPos() + 1, player:getYPos(), player:getZPos())
                player:lookAt(mob:getPos())
                wait(2)

                return mob
            end
        end

        error('no enemy')
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 1 })
        stub('xi.roguelite.openMenu')
        stub('xi.roguelite.openStartMenu')
        xi.test.world:saveLauncherBonuses(player:getID(), xi.job.WAR, {}, false)
    end)

    after_each(function()
        xi.roguelite.runs[player:getID()] = nil
        xi.roguelite.wakeZone(player:getID())
    end)

    it('gives a beastmaster a jug that is worn, and others to find', function()
        start(xi.job.BST, 25)
        assert(player:getEquipID(xi.slot.AMMO) == xi.item.JUG_OF_CARROT_BROTH, 'no jug at the start')

        local odds            = xi.roguelite.ammoOdds
        xi.roguelite.ammoOdds = 100
        local found           = xi.roguelite.rollWeapon({ player }, {}, false)
        local level           = player:getMainLvl()
        local jug             = xi.roguelite.getJug(found.item)
        xi.roguelite.ammoOdds = odds
        assert(jug and jug.level <= level and jug.petMaxLevel >= level, string.format('%s for level %d', found.name, level))
        assert(xi.roguelite.suitsWeapons(player, found), 'not for a beastmaster')
        assert(xi.roguelite.getWorth(player, found.item, {}) > xi.roguelite.getWorth(player, xi.item.JUG_OF_CARROT_BROTH, {}), 'not better')

        -- The hare of the first jug stops at level 35. The player puts on the next one.
        setLevel(36)
        assert(player:getEquipID(xi.slot.AMMO) == xi.item.JUG_OF_CARROT_BROTH, 'changed by itself')
        local worn
        for _, other in ipairs(xi.job_utils.beastmaster.jugs) do
            worn = worn or other.petMaxLevel >= 36 and player:hasItem(other.item, xi.inv.INVENTORY) and other
        end

        assert(worn, 'the pet stopped growing')

        -- What was given is taken back
        xi.roguelite.takeKit(player)
        assert(not player:hasItem(worn.item, xi.inv.INVENTORY) and not player:hasItem(xi.item.JUG_OF_CARROT_BROTH, xi.inv.INVENTORY), 'kept a jug')
    end)

    it('puts new ammunition in the bag of the player, who puts it on themself', function()
        start(xi.job.COR, 1)
        local first = player:getEquipID(xi.slot.AMMO)
        assert(first == xi.item.BRONZE_BULLET, 'no bullets at the start')

        setLevel(20)
        local new
        for _, itemId in ipairs(xi.roguelite.ammunition[xi.roguelite.weaponType.GUN].plain) do
            if itemId ~= first and player:hasItem(itemId, xi.inv.INVENTORY) then
                new = itemId
            end
        end

        assert(new, 'no new bullets')
        assert(player:getEquipID(xi.slot.AMMO) == first, 'changed by itself')

        player:equipItem(new, xi.inv.INVENTORY, xi.slot.AMMO)
        setLevel(player:getMainLvl())
        assert(player:getEquipID(xi.slot.AMMO) == new, 'does not stay on')
    end)

    it('offers the newest jug and ammunition for the level, and nothing older', function()
        start(xi.job.BST, 25)
        for _, case in ipairs({ { 6, 6 }, { 10, 6 }, { 13, 11 }, { 18, 17 }, { 25, 23 }, { 30, 28 }, { 36, 33 }, { 46, 43 } }) do
            local level, jugLevel = unpack(case)
            setLevel(level)
            local known = {}
            for _ = 1, 5 do
                local entry = xi.roguelite.rollAmmunition(player, known)
                if entry then
                    table.insert(known, entry)
                    assert(entry.level == jugLevel, string.format('%s of level %d at level %d', entry.name, entry.level, level))
                end
            end

            assert(#known > 0 and not xi.roguelite.rollAmmunition(player, known), string.format('%d jugs at level %d', #known, level))
        end

        setLevel(5)
        assert(not xi.roguelite.rollAmmunition(player, {}), 'too early')

        player:changeJob(xi.job.RNG)
        setLevel(30)
        player:addItem(xi.item.SELF_BOW)
        player:equipItem(xi.item.SELF_BOW, nil, xi.slot.RANGED)
        assert(xi.roguelite.rollAmmunition(player, {}).item == xi.item.HORN_ARROW, 'not the newest arrow')
    end)

    it('leaves a beastmaster a jug from enemies of the same family as its pet', function()
        start(xi.job.BST, 25)

        local first  = xi.roguelite.rollFamilyJug({ player }, {}, xi.mobFamily.FUNGUAR)
        local second = xi.roguelite.rollFamilyJug({ player }, { first }, xi.mobFamily.FUNGUAR)
        assert(first and first.item == xi.item.JUG_OF_SEEDBED_SOIL and not second, 'not once from a funguar')
        assert(not xi.roguelite.rollFamilyJug({ player }, {}, xi.mobFamily.GOBLIN), 'from a goblin')
        assert(not xi.roguelite.rollFamilyJug({ player }, {}, xi.mobFamily.TIGER), 'too high for the player')

        player:changesJob(xi.job.NONE)
        player:changeJob(xi.job.WAR)
        assert(not xi.roguelite.rollFamilyJug({ player }, {}, xi.mobFamily.FUNGUAR), 'for a warrior')
    end)

    for _, job in ipairs(jobs) do
        it(string.format('starts job %d with its weapon, and has gear for it up to level 75', job), function()
            start(job, 1)
            for _, piece in ipairs(xi.roguelite.getKit(player:getRace(), job)) do
                local worn = player:getEquipID(piece.slot)
                assert(worn == piece.item, string.format('item %d in slot %d and not %d', worn, piece.slot, piece.item))
            end

            assert(#xi.roguelite.startingWeapons[job] > 0, 'no weapon')
            for _, level in ipairs({ 15, 30, 50, 75 }) do
                setLevel(level)
                assert(#xi.roguelite.rollGear({ player }, {}, 1) == 1, string.format('no armor at level %d', level))
                assert(xi.roguelite.rollWeapon({ player }, {}, true), string.format('no weapon at level %d', level))
            end
        end)
    end

    it('lets a ninja throw what suits the level, and cast without tools', function()
        start(xi.job.NIN, 30)
        assert(player:hasItem(xi.item.JUJI_SHURIKEN, xi.inv.INVENTORY), 'no shuriken')
        player:equipItem(xi.item.JUJI_SHURIKEN, xi.inv.INVENTORY, xi.slot.AMMO)
        local enemy = getEnemy()
        for _ = 1, 3 do -- Some miss
            player.actions:rangedAttack(enemy)
            wait(4)
        end

        assert(enemy:getHP() < enemy:getMaxHP(), 'nothing was thrown')
        assert(player:getEquippedItem(xi.slot.AMMO):getQuantity() == 99, 'used up')

        player.actions:useSpell(player, xi.magic.spell.UTSUSEMI_ICHI)
        wait(8)
        assert(player:hasStatusEffect(xi.effect.COPY_IMAGE), 'no shadows')
    end)

    it('gives a bard songs and an instrument for each', function()
        start(xi.job.BRD, 33)
        assert(player:getEquipID(xi.slot.RANGED) == xi.item.ROYAL_SPEARMANS_HORN, string.format('item %d', player:getEquipID(xi.slot.RANGED)))
        for _, itemId in ipairs({ xi.item.FLUTE, xi.item.MAPLE_HARP, xi.item.HARP, xi.item.CORNETTE, xi.item.TRAVERSIERE }) do
            assert(player:hasItem(itemId), string.format('no item %d', itemId))
        end

        player.actions:useSpell(player, xi.magic.spell.VALOR_MINUET)
        wait(10)
        assert(player:hasStatusEffect(xi.effect.MINUET), 'no Minuet')

        -- What the player puts on stays
        player:equipItem(xi.item.HARP, xi.inv.INVENTORY, xi.slot.RANGED)
        wait(3)
        assert(player:getEquipID(xi.slot.RANGED) == xi.item.HARP, 'the harp is gone')
    end)

    it('teaches and sets blue magic, and keeps what the player set', function()
        start(xi.job.BLU, 1)
        local first = player:getSetBlueSpells()
        assert(utils.contains(xi.magic.spell.POLLEN, first), 'no Pollen')
        player:setBlueSpells({ xi.magic.spell.POLLEN })
        setLevel(8)
        local later = set(player:getSetBlueSpells())
        assert(later[xi.magic.spell.POLLEN] and later[xi.magic.spell.COCOON], 'not set')
        assert(not later[xi.magic.spell.FOOT_KICK], 'came back')
        assert(player:hasSpell(xi.magic.spell.FOOT_KICK), 'forgotten')

        local enemy = getEnemy()
        player.actions:useSpell(enemy, xi.magic.spell.POWER_ATTACK)
        wait(6)
        player:setMP(player:getMaxMP())
        player.actions:useSpell(player, xi.magic.spell.COCOON)
        wait(6)
        assert(player:hasStatusEffect(xi.effect.DEFENSE_BOOST), 'no Cocoon')
    end)

    it('teaches a corsair the rolls of the level', function()
        start(xi.job.COR, 14)
        assert(player:knowsAbility(xi.jobAbility.CORSAIRS_ROLL), 'no roll')
        assert(not player:knowsAbility(xi.jobAbility.EVOKERS_ROLL), 'too early')
        player.actions:useAbility(player, xi.jobAbility.CHAOS_ROLL)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.CHAOS_ROLL), 'nothing rolled')
        setLevel(40)
        assert(player:knowsAbility(xi.jobAbility.EVOKERS_ROLL), 'nothing new')
    end)

    it('gives a puppetmaster automaton parts by level', function()
        start(xi.job.PUP, 1)
        assert(player:hasAttachment(xi.item.STROBE_ATTACHMENT), 'no attachment')
        assert(not player:hasAttachment(xi.item.VALOREDGE_FRAME), 'too early')
        player.actions:useAbility(player, xi.jobAbility.ACTIVATE)
        wait(3)
        local pet = assert(player:getPet(), 'no automaton')
        assert(pet:isAutomaton(), 'something else')
        player.actions:useAbility(player, xi.jobAbility.FIRE_MANEUVER)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.FIRE_MANEUVER) or player:hasStatusEffect(xi.effect.OVERLOAD), 'no maneuver')
        setLevel(30)
        for _, itemId in ipairs({ xi.item.VALOREDGE_HEAD, xi.item.SHARPSHOT_FRAME, xi.item.STORMWAKER_FRAME }) do
            assert(player:hasAttachment(itemId), string.format('no part %d', itemId))
        end
    end)

    it('keeps the skills of an automaton after a level', function()
        start(xi.job.PUP, 1)
        player.actions:useAbility(player, xi.jobAbility.ACTIVATE)
        wait(3)
        setLevel(20)
        player.actions:useAbility(player, xi.jobAbility.DEACTIVATE)
        wait(3)
        player.actions:useAbility(player, xi.jobAbility.ACTIVATE)
        wait(3)
        local pet = assert(player:getPet(), 'no automaton')
        assert(pet:getMainLvl() == 20, string.format('the automaton has level %d', pet:getMainLvl()))
        for _, skill in ipairs({ xi.skill.AUTOMATON_MELEE, xi.skill.AUTOMATON_RANGED, xi.skill.AUTOMATON_MAGIC }) do
            assert(pet:getSkillLevel(skill) > 0, string.format('nothing in skill %d', skill))
        end
    end)

    it('lets a summoner call an avatar', function()
        start(xi.job.SMN, 10)
        assert(player:hasSpell(xi.magic.spell.CARBUNCLE) and not player:hasSpell(xi.magic.spell.CAIT_SITH), 'the wrong avatars')
        player.actions:useSpell(player, xi.magic.spell.CARBUNCLE)
        wait(10)
        assert(player:getPet(), 'no Carbuncle')
    end)

    it('lets a dragoon call a wyvern', function()
        start(xi.job.DRG, 1)
        player.actions:useAbility(player, xi.jobAbility.CALL_WYVERN)
        wait(3)
        assert(player:getPet(), 'no wyvern')
    end)

    it('lets a beastmaster call the beast of a jug', function()
        start(xi.job.BST, 25)
        player:addItem(xi.item.JUG_OF_FISH_OIL_BROTH)
        player:equipItem(xi.item.JUG_OF_FISH_OIL_BROTH, nil, xi.slot.AMMO)
        player.actions:useAbility(player, xi.jobAbility.CALL_BEAST)
        wait(3)
        assert(player:getPet(), 'no beast')
    end)

    it('lets a dancer dance', function()
        start(xi.job.DNC, 20)
        local enemy = getEnemy()
        player.actions:engage(enemy)
        player:setTP(3000)
        wait(1)
        player.actions:useAbility(enemy, xi.jobAbility.QUICKSTEP)
        wait(2)
        assert(enemy:hasStatusEffect(xi.effect.LETHARGIC_DAZE_1) or player:getTP() < 3000, 'no step')
        player.actions:useAbility(player, xi.jobAbility.DRAIN_SAMBA)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.DRAIN_SAMBA), 'no samba')
    end)

    it('lets a scholar use both arts', function()
        start(xi.job.SCH, 12)
        player.actions:useAbility(player, xi.jobAbility.LIGHT_ARTS)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.LIGHT_ARTS), 'no Light Arts')
        player.actions:useAbility(player, xi.jobAbility.ADDENDUM_WHITE)
        wait(2)
        assert(player:hasStatusEffect(xi.effect.ADDENDUM_WHITE), 'no addendum')
    end)
end)
