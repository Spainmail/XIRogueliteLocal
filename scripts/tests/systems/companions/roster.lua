-----------------------------------
-- Companions as the player keeps them: making them, their jobs and their gear
-----------------------------------

describe('Companion roster', function()
    local result      = xi.companion.result
    local rosterLimit = xi.settings.main.COMPANION_ROSTER_LIMIT

    ---@type CClientEntityPair
    local player

    local function expectEqual(expected, actual, what)
        assert(actual == expected, string.format('%s: expected %s, got %s', what or 'value', tostring(expected), tostring(actual)))
    end

    local function make(name, job, race)
        local success, reason = xi.companion.create(player, name, race or xi.race.HUME_M, job or xi.job.WAR, 3)
        assert(success, reason)

        return assert(xi.companion.find(player, name))
    end

    local function call(companion)
        local member = assert(player:callCompanion(companion.id), 'did not come')
        xi.test.world:skipTime(1)

        return member
    end

    local function dismiss(companion)
        assert(player:dismissCompanion(companion.id), 'did not leave')
        expectEqual(result.CALLED_OUT, player:deleteCompanion(companion.id), 'deleting one that is still leaving')

        for _ = 1, 3 do
            xi.test.world:skipTime(1)
        end
    end

    local function reload(companion)
        return assert(xi.companion.find(player, companion.name))
    end

    before_each(function()
        player = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE, job = xi.job.WAR, level = 20 })
    end)

    after_each(function()
        xi.settings.main.COMPANION_ROSTER_LIMIT = rosterLimit
    end)

    it('saves a new companion', function()
        make('mira', xi.job.WHM, xi.race.MITHRA)

        local companions = player:getCompanions()
        expectEqual(1, #companions)
        expectEqual('Mira', companions[1].name)
        expectEqual(xi.race.MITHRA, companions[1].race)
        expectEqual(3, companions[1].face)
        expectEqual(xi.job.WHM, companions[1].mainJob)
        expectEqual(1, companions[1].mainLevel)
    end)

    it('refuses bad names, looks and jobs', function()
        make('Mira')

        expectEqual(result.NAME_TAKEN, player:createCompanion('Mira', xi.race.HUME_M, 0, xi.job.WAR))
        expectEqual(result.INVALID_NAME, player:createCompanion('Mi', xi.race.HUME_M, 0, xi.job.WAR))
        expectEqual(result.INVALID_NAME, player:createCompanion('Mira2', xi.race.HUME_M, 0, xi.job.WAR))
        expectEqual(result.INVALID_LOOK, player:createCompanion('Tolo', 9, 0, xi.job.WAR))
        expectEqual(result.INVALID_LOOK, player:createCompanion('Tolo', xi.race.HUME_M, 16, xi.job.WAR))
        expectEqual(result.INVALID_JOB, player:createCompanion('Tolo', xi.race.HUME_M, 0, 0))
        expectEqual(1, #player:getCompanions())
    end)

    it('stops at the roster limit', function()
        xi.settings.main.COMPANION_ROSTER_LIMIT = 1
        make('Mira')

        local success = xi.companion.create(player, 'Tolo', xi.race.HUME_M, xi.job.WAR, 0)
        assert(not success, 'made one more than the limit')
    end)

    it('keeps a level for each job', function()
        local companion = make('Mira')
        expectEqual(result.OK, player:setCompanionLevel(companion.id, 20))
        expectEqual(result.OK, player:setCompanionJobs(companion.id, xi.job.MNK, xi.job.WAR))

        companion = reload(companion)
        expectEqual(1, companion.mainLevel)
        expectEqual(1, companion.subLevel)

        expectEqual(result.OK, player:setCompanionJobs(companion.id, xi.job.WAR, xi.job.NONE))
        expectEqual(20, reload(companion).mainLevel)
        expectEqual(result.INVALID_JOB, player:setCompanionJobs(companion.id, xi.job.WAR, xi.job.WAR))
    end)

    it('moves gear from the player and back', function()
        local companion = make('Mira')
        call(companion)
        player:addItem(xi.item.BRONZE_AXE)
        player:addItem(xi.item.BRONZE_SWORD)

        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))
        assert(not player:hasItem(xi.item.BRONZE_AXE), 'the axe was copied')
        expectEqual(xi.item.BRONZE_AXE, reload(companion).gear[xi.slot.MAIN])

        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_SWORD))
        assert(player:hasItem(xi.item.BRONZE_AXE), 'the replaced axe was lost')
        assert(not player:hasItem(xi.item.BRONZE_SWORD), 'the sword was copied')

        expectEqual(result.OK, player:unequipCompanion(companion.id, xi.slot.MAIN))
        assert(player:hasItem(xi.item.BRONZE_SWORD), 'the sword was lost')
        expectEqual(nil, reload(companion).gear[xi.slot.MAIN])
        expectEqual(result.SLOT_EMPTY, player:unequipCompanion(companion.id, xi.slot.MAIN))
    end)

    it('refuses gear they can not wear', function()
        local companion = make('Mira')
        call(companion)
        expectEqual(result.ITEM_MISSING, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))

        player:addItem(xi.item.BRONZE_AXE)
        player:addItem(xi.item.CLAYMORE)
        player:addItem(xi.item.KUNAI)
        expectEqual(result.SLOT_CONFLICT, player:equipCompanion(companion.id, xi.slot.SUB, xi.item.BRONZE_AXE))

        player:addItem(xi.item.BRONZE_SWORD)
        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_SWORD))
        expectEqual(result.CANNOT_WEAR, player:equipCompanion(companion.id, xi.slot.HEAD, xi.item.BRONZE_AXE))
        expectEqual(result.NEEDS_DUAL_WIELD, player:equipCompanion(companion.id, xi.slot.SUB, xi.item.BRONZE_AXE))
        expectEqual(result.LEVEL_TOO_LOW, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.CLAYMORE))
        expectEqual(result.CANNOT_WEAR, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.KUNAI))
        assert(player:hasItem(xi.item.BRONZE_AXE) and player:hasItem(xi.item.CLAYMORE) and player:hasItem(xi.item.KUNAI), 'a refused item was taken')
    end)

    it('does not take gear the player is wearing', function()
        local companion = make('Mira')
        call(companion)
        player:addItem(xi.item.BRONZE_AXE)
        player:equipItem(xi.item.BRONZE_AXE, xi.inv.INVENTORY, xi.slot.MAIN)

        expectEqual(result.ITEM_MISSING, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))
    end)

    it('keeps gear when the inventory is full', function()
        local companion = make('Mira')
        call(companion)
        player:addItem(xi.item.BRONZE_AXE)
        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))

        while player:getFreeSlotsCount() > 0 do
            assert(player:addItem(xi.item.BRONZE_SWORD), 'could not fill the inventory')
        end

        expectEqual(result.INVENTORY_FULL, player:unequipCompanion(companion.id, xi.slot.MAIN))
        expectEqual(xi.item.BRONZE_AXE, reload(companion).gear[xi.slot.MAIN])
    end)

    it('puts gear on only when it is there', function()
        local companion = make('Mira')
        player:addItem(xi.item.BRONZE_AXE)
        expectEqual(result.NOT_CALLED, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))
        assert(player:hasItem(xi.item.BRONZE_AXE), 'the axe is gone')
    end)

    it('keeps gear for each job and gives all of it back', function()
        local companion = make('Mira')
        call(companion)
        player:addItem(xi.item.BRONZE_AXE)
        player:addItem(xi.item.BRONZE_HARNESS)
        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE))
        dismiss(companion)

        expectEqual(result.OK, player:setCompanionJobs(companion.id, xi.job.THF, xi.job.NONE))
        expectEqual(nil, reload(companion).gear[xi.slot.MAIN])
        expectEqual(result.OK, player:setCompanionJobs(companion.id, xi.job.WAR, xi.job.NONE))
        expectEqual(xi.item.BRONZE_AXE, reload(companion).gear[xi.slot.MAIN])

        expectEqual(result.OK, player:setCompanionJobs(companion.id, xi.job.THF, xi.job.NONE))
        call(companion)
        expectEqual(result.OK, player:stripCompanion(companion.id))
        assert(player:hasItem(xi.item.BRONZE_AXE), 'the axe of the other job was not returned')
    end)

    it('keeps the stats and augments of what it is given', function()
        local companion = make('Mira')
        local member    = call(companion)
        local before    = member:getMod(xi.mod.STR)

        local strengthAugment = 512 -- STR+1, and one more for each point of value
        player:addItem({
            id     = xi.item.BRONZE_HARNESS,
            exdata =
            {
                augmentKind    = xi.augment.kind.HAS_AUGMENTS,
                augmentSubKind = xi.augment.subKind.STANDARD,
                augments       = { { id = strengthAugment, value = 4 } },
            },
        })

        expectEqual(result.OK, player:equipCompanion(companion.id, xi.slot.BODY, xi.item.BRONZE_HARNESS))
        expectEqual(before + 5, member:getMod(xi.mod.STR), 'STR')
    end)

    it('is only deleted without gear', function()
        local companion = make('Mira')
        call(companion)
        player:addItem(xi.item.BRONZE_AXE)
        player:equipCompanion(companion.id, xi.slot.MAIN, xi.item.BRONZE_AXE)
        expectEqual(result.CALLED_OUT, player:deleteCompanion(companion.id))
        dismiss(companion)
        expectEqual(result.WEARS_GEAR, player:deleteCompanion(companion.id))

        call(companion)
        expectEqual(result.OK, player:stripCompanion(companion.id))
        dismiss(companion)
        expectEqual(result.OK, player:deleteCompanion(companion.id))
        expectEqual(0, #player:getCompanions())
    end)

    it('belongs to one player', function()
        local companion = make('Mira')
        local stranger  = xi.test.world:spawnPlayer({ zone = xi.zone.WEST_RONFAURE })

        expectEqual(0, #stranger:getCompanions())
        expectEqual(result.NOT_FOUND, stranger:deleteCompanion(companion.id))
        expectEqual(result.NOT_FOUND, stranger:setCompanionLevel(companion.id, 5))
        assert(not stranger:callCompanion(companion.id), 'a stranger called the companion')
    end)
end)
