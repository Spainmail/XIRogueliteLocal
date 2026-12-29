-----------------------------------
-- CONSUME_JOB_ITEMS: ninja tools, Quick Draw cards, pet jugs, pet food and automaton oil
-----------------------------------

describe('Job items', function()
    ---@type CClientEntityPair
    local player

    local function spawn(job)
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = job, level = 75 })
        player:capAllSkills()
    end

    local function wear(itemId, slot)
        player:addItem(itemId, 5)
        player:equipItem(itemId, nil, slot)
    end

    local function use(target, abilityId)
        player.actions:useAbility(target, abilityId)
        xi.test.world:skipTime(2)
        xi.test.world:tick()
    end

    local function castUtsusemi()
        player:addSpell(xi.magic.spell.UTSUSEMI_ICHI)
        player.actions:useSpell(player, xi.magic.spell.UTSUSEMI_ICHI)
        xi.test.world:skipTime(6)
        xi.test.world:tick()

        return player:hasStatusEffect(xi.effect.COPY_IMAGE)
    end

    local function expectKept(itemId, count)
        local left = player:getItemCount(itemId)
        assert(left == count, string.format('expected %d of item %d, got %d', count, itemId, left))
    end

    it('lets ninjas cast without tools, and keeps those they carry', function()
        spawn(xi.job.NIN)
        assert(castUtsusemi(), 'was refused without tools')

        player:delStatusEffect(xi.effect.COPY_IMAGE)
        xi.test.world:skipTime(60)
        player:addItem(xi.item.SHIHEI, 5)
        assert(castUtsusemi(), 'was refused with tools')
        expectKept(xi.item.SHIHEI, 5)
    end)

    it('needs and uses tools with the setting on', function()
        xi.test.world:setSetting('map.CONSUME_JOB_ITEMS', true)
        spawn(xi.job.NIN)
        assert(not castUtsusemi(), 'worked without tools')

        player:addItem(xi.item.SHIHEI, 5)
        assert(castUtsusemi(), 'was refused with tools')
        expectKept(xi.item.SHIHEI, 4)
    end)

    it('calls a jug pet for the level without a jug', function()
        spawn(xi.job.BST)
        use(player, xi.jobAbility.CALL_BEAST)

        local pet = assert(player:getPet(), 'no pet came')
        assert(pet:getPetID() == xi.petId.LIFEDRINKER_LARS, string.format('got pet %d', pet:getPetID()))
    end)

    it('calls a pet of level 1 or 2 for a beastmaster of that level', function()
        for level = 1, 2 do
            for _ = 1, 10 do
                player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.BST, level = level })
                use(player, xi.jobAbility.CALL_BEAST)

                local pet = assert(player:getPet(), 'no pet came')
                assert(pet:getPetID() == xi.petId.HARE_FAMILIAR, string.format('got pet %d', pet:getPetID()))
                assert(pet:getMainLvl() >= 1 and pet:getMainLvl() <= level, string.format('the pet is level %d', pet:getMainLvl()))
            end
        end
    end)

    it('calls the pet of the jug that is worn, and keeps the jug', function()
        spawn(xi.job.BST)
        wear(xi.item.JUG_OF_FISH_OIL_BROTH, xi.slot.AMMO)
        use(player, xi.jobAbility.CALL_BEAST)

        local pet = assert(player:getPet(), 'no pet came')
        assert(pet:getPetID() == xi.petId.COURIER_CARRIE, string.format('got pet %d', pet:getPetID()))
        expectKept(xi.item.JUG_OF_FISH_OIL_BROTH, 5)
    end)

    it('calls nothing without a jug with the setting on', function()
        xi.test.world:setSetting('map.CONSUME_JOB_ITEMS', true)
        spawn(xi.job.BST)
        use(player, xi.jobAbility.CALL_BEAST)
        assert(not player:getPet(), 'a pet came')

        wear(xi.item.JUG_OF_FISH_OIL_BROTH, xi.slot.AMMO)
        use(player, xi.jobAbility.CALL_BEAST)
        assert(player:getPet(), 'no pet came with a jug')
        expectKept(xi.item.JUG_OF_FISH_OIL_BROTH, 4)
    end)

    it('heals pets without food', function()
        spawn(xi.job.BST)
        use(player, xi.jobAbility.CALL_BEAST)

        local pet = assert(player:getPet(), 'no pet came')
        pet:setHP(1)
        use(player, xi.jobAbility.REWARD)
        assert(pet:getHP() > 500, string.format('the pet has %d HP', pet:getHP()))
    end)

    it('repairs automatons without oil', function()
        spawn(xi.job.PUP)
        player:spawnPet(xi.petId.HARLEQUIN_FRAME)

        local pet = assert(player:getPet(), 'no automaton came')
        pet:setHP(1)
        use(player, xi.jobAbility.REPAIR)
        assert(pet:getHP() > pet:getMaxHP() * 0.25, string.format('the automaton has %d HP', pet:getHP()))
    end)

    it('draws without cards', function()
        spawn(xi.job.COR)
        wear(xi.item.FIREFLY, xi.slot.RANGED)
        wear(xi.item.BRONZE_BULLET, xi.slot.AMMO)

        local mob = player.entities:get('Wild_Rabbit')
        mob:respawn()
        player.entities:moveTo(mob:getID())
        use(mob, xi.jobAbility.FIRE_SHOT)
        assert(mob:isDead() or mob:getHPP() < 100, 'the shot did nothing')
    end)
end)
