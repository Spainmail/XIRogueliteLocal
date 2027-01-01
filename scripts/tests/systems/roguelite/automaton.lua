-----------------------------------
-- The automaton of a puppetmaster in a run, see docs/roguelite_runs.md
-----------------------------------
local ffi      = require('ffi')
local protocol = require('launcher/addons/roguelite/protocol') -- Of the run window

describe('Roguelite automaton', function()
    ---@type CClientEntityPair
    local player

    local starters = { xi.item.STROBE_ATTACHMENT, xi.item.TENSION_SPRING_ATTACHMENT, xi.item.AUTO_REPAIR_KIT_ATTACHMENT }

    local function wait(seconds)
        for _ = 1, seconds do
            xi.test.world:skipTime(1)
            xi.test.world:tick(xi.tick.TIME)
            xi.test.world:tick()
        end
    end

    local function start(job)
        player:changesJob(xi.job.NONE)
        player:changeJob(job)
        local success, reason = xi.roguelite.start(player, {})
        assert(success, reason)
        wait(12)

        return xi.roguelite.runs[player:getID()]
    end

    local function useAbility(ability)
        player.actions:useAbility(player, ability)
        wait(3)
    end

    local function activate()
        useAbility(xi.jobAbility.ACTIVATE)

        return assert(player:getPet(), 'no automaton')
    end

    -- As the run does it, one level at a time
    local function levelUp(level)
        while player:getMainLvl() < level do
            player:addExp(6000)
            wait(1)
        end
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

    it('comes back as it left, and at once between fights', function()
        start(xi.job.PUP)
        levelUp(10)
        local pet = activate()
        pet:setHP(50)
        useAbility(xi.jobAbility.DEACTIVATE)
        assert(not player:getPet(), 'still there')
        assert(not player:hasRecast(xi.recast.ABILITY, xi.recastID.ACTIVATE), 'not ready')
        player:setAutomatonFrame(xi.automaton.frame.VALOREDGE)

        pet = activate()
        assert(pet:getAutomatonFrame() == xi.automaton.frame.VALOREDGE, 'the old frame')
        assert(pet:getHPP() < 30, string.format('healed to %d%%', pet:getHPP()))
    end)

    it('has to wait when it is hurt and leaves a fight', function()
        start(xi.job.PUP)
        local pet = activate()
        for _, mob in pairs((player:getInstance() or player:getZone()):getMobs()) do
            if mob:isSpawned() and mob:getLocalVar('RogueliteRun') == player:getID() then
                mob:setUnkillable(true)
                mob:updateEnmity(pet)
                break
            end
        end

        pet:setHP(20)
        useAbility(xi.jobAbility.DEACTIVATE)
        assert(not player:getPet(), 'still there')
        assert(player:hasRecast(xi.recast.ABILITY, xi.recastID.ACTIVATE), 'ready during a fight')
    end)

    it('gains levels with its owner, without adding anything twice', function()
        start(xi.job.PUP)
        local pet = activate()
        levelUp(10)
        pet = assert(player:getPet(), 'gone')

        local mods   = { xi.mod.MEVA, xi.mod.DEF, xi.mod.ATTP, xi.mod.ENMITY, xi.mod.SPELLINTERRUPT, xi.mod.REGEN }
        local before = {}
        for i, mod in ipairs(mods) do
            before[i] = pet:getMod(mod)
        end

        assert(pet:getMainLvl() == 10 and pet:getHPP() == 100, 'the wrong level or health')
        local maxHP = pet:getMaxHP()
        useAbility(xi.jobAbility.DEACTIVATE)
        pet = activate()
        assert(pet:getMaxHP() == maxHP, string.format('%d HP before, %d now', maxHP, pet:getMaxHP()))
        for i, mod in ipairs(mods) do
            assert(pet:getMod(mod) == before[i], string.format('modifier %d was %d and is %d', mod, before[i], pet:getMod(mod)))
        end
    end)

    it('starts over with each run', function()
        start(xi.job.PUP)
        local pet = activate()
        for _, itemId in ipairs(starters) do
            assert(player:hasAttachment(itemId) and pet:hasAttachmentSet(itemId), string.format('no attachment %d', itemId))
        end

        for level, itemId in pairs({ [5] = xi.item.VALOREDGE_FRAME, [10] = xi.item.SHARPSHOT_FRAME, [15] = xi.item.STORMWAKER_FRAME }) do
            assert(not player:hasAttachment(itemId), string.format('frame %d before level %d', itemId, level))
        end

        levelUp(4)
        assert(not player:hasAttachment(xi.item.VALOREDGE_FRAME), 'too early')
        levelUp(5)
        assert(player:hasAttachment(xi.item.VALOREDGE_HEAD) and player:hasAttachment(xi.item.SHOCK_ABSORBER_ATTACHMENT), 'nothing at level 5')
        levelUp(10)
        assert(player:hasAttachment(xi.item.SHARPSHOT_HEAD) and player:hasAttachment(xi.item.SCOPE_ATTACHMENT), 'nothing at level 10')
        levelUp(15)
        assert(player:hasAttachment(xi.item.STORMWAKER_HEAD) and player:hasAttachment(xi.item.LOUDSPEAKER_ATTACHMENT), 'nothing at level 15')

        player:setAutomatonHead(xi.automaton.head.STORMWAKER)
        player:setAutomatonFrame(xi.automaton.frame.STORMWAKER)
        player:setAttachment(xi.item.LOUDSPEAKER_ATTACHMENT, 5)
        pet:setHP(1)
        xi.roguelite.runs[player:getID()] = nil
        player:gotoZone(xi.zone.WEST_RONFAURE) -- A run can't start in an instance
        wait(5)

        start(xi.job.PUP)
        assert(not player:getPet(), 'the old one is still there')
        assert(player:getAutomatonFrame() == xi.automaton.frame.HARLEQUIN and player:getAutomatonHead() == xi.automaton.head.HARLEQUIN, 'not a Harlequin')
        for _, itemId in ipairs({ xi.item.VALOREDGE_FRAME, xi.item.STORMWAKER_HEAD, xi.item.SCOPE_ATTACHMENT, xi.item.LOUDSPEAKER_ATTACHMENT }) do
            assert(not player:hasAttachment(itemId), string.format('part %d is left', itemId))
        end

        assert(activate():getMainLvl() == 1, 'the wrong level')
    end)

    it('offers what is new, and nothing twice', function()
        local run     = start(xi.job.PUP)
        local seen    = {}
        local options = xi.roguelite.rollAttachments(player, run, 100)
        assert(#options == 59, string.format('%d attachments', #options)) -- 62 without the first three
        for _, option in ipairs(options) do
            assert(not seen[option.item] and not player:hasAttachment(option.item), 'twice')
            assert(option.item ~= xi.item.PERCOLATOR_ATTACHMENT, 'a Percolator')
            assert(#option.text > 5 and not string.find(option.text, 'nil'), option.name)
            seen[option.item] = true
        end

        xi.roguelite.attachmentOdds.suits = 100
        player:unlockAttachment(xi.item.SHARPSHOT_FRAME)
        player:setAutomatonFrame(xi.automaton.frame.SHARPSHOT)
        local suiting = xi.roguelite.rollAttachments(player, run, 1)[1]
        xi.roguelite.attachmentOdds.suits = 50
        assert(suiting.item ~= xi.item.MANA_BOOSTER_ATTACHMENT and suiting.item ~= xi.item.ARMOR_PLATE_ATTACHMENT, 'for another frame')

        xi.roguelite.dropAttachment(player, run, 100)
        assert(#xi.roguelite.rollAttachments(player, run, 100) == 58, 'nothing found')
        xi.roguelite.dropAttachment(player, run, 0)
        assert(#xi.roguelite.rollAttachments(player, run, 100) == 58, 'found without luck')
    end)

    it('sells one attachment after each zone', function()
        local run = start(xi.job.PUP)
        xi.roguelite.stockShop(player, run, {})
        local option = assert(run.shop.attachment, 'nothing for sale')
        for _, other in ipairs(xi.roguelite.rollAttachments(player, run, 100)) do
            assert(other.item ~= option.item, 'offered elsewhere too')
        end

        local supplies = xi.roguelite.shopLists.seller[2]
        local entries  = supplies.getEntries(run)
        local entry    = entries[#entries]
        assert(entry.item == option.item, 'not under Supplies')

        player:setGil(entry.price - 1)
        assert(not supplies.onPick(player, run, entry) and not player:hasAttachment(option.item), 'for free')
        player:setGil(entry.price)
        assert(supplies.onPick(player, run, entry) and player:hasAttachment(option.item) and player:getGil() == 0, 'not bought')
        assert(not player:hasItem(option.item), 'in the bag')
        assert(not supplies.onPick(player, run, entry), 'bought twice')
    end)

    it('has a chest with three to choose from after a mini-boss', function()
        local run = start(xi.job.PUP)
        for number, plan in ipairs(run.plans) do
            if plan.room.type == xi.roguelite.roomType.MINI_BOSS then
                run.room  = number - 1
                run.state = 3 -- Cleared
                break
            end
        end

        assert(xi.roguelite.nextRoom(player), 'could not go on')
        wait(12)
        for _, mob in pairs((player:getInstance() or player:getZone()):getMobs()) do
            if mob:isSpawned() and mob:getLocalVar('RogueliteRun') == player:getID() then
                mob:setHP(0)
            end
        end

        -- The run window knows that it isn't a boon
        local bytes = protocol.pack_command('!run ui 1')
        player.packets:send(protocol.chat_id, ffi.new('uint8_t[?]', #bytes, bytes), #bytes)
        player.packets:clear()
        wait(20)
        local read, follow = protocol.new_reader(), protocol.new_state()
        local kinds        = {}
        for _, packet in ipairs(player.packets:getIncoming()) do
            local text = packet.type == protocol.packet_id and read(string.char(unpack(packet.data, 0, packet.size - 1)))
            local news = text and follow(text)
            for _, other in ipairs(news and news.chests or {}) do
                kinds[other.kind] = true
            end
        end

        assert(kinds.Boon and kinds.Attachment, 'not in the window')
        local number, chest
        for index, other in ipairs(run.chests) do
            if other.hasAttachments then
                number, chest = index, other
            end
        end

        assert(chest and chest.npc, 'no chest')
        local options = xi.roguelite.getOptions(run, chest)
        assert(#options == 3, string.format('%d options', #options))
        for _, option in ipairs(options) do
            assert(run.shop.attachment.item ~= option.item, 'for sale as well')
        end

        assert(xi.roguelite.pickUpgrade(player, number, 2), 'not taken')
        assert(player:hasAttachment(options[2].item) and not player:hasAttachment(options[1].item), 'the wrong one')
        assert(not xi.roguelite.pickUpgrade(player, number, 1), 'taken twice')
    end)

    it('means nothing to other jobs', function()
        local run = start(xi.job.WAR)
        xi.roguelite.stockShop(player, run, {})
        assert(not run.shop.attachment, 'for sale')
        xi.roguelite.dropAttachment(player, run, 100)
        for _, itemId in ipairs(starters) do
            assert(not player:hasAttachment(itemId), 'found')
        end
    end)
end)
