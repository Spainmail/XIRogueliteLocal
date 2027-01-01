-----------------------------------
-- The automaton of a puppetmaster in roguelite runs
-- It is set up in the menu of the game. Each run starts with the Harlequin frame and a few attachments. The level brings
-- the other frames, and the other attachments are found or bought. See docs/roguelite_runs.md
-----------------------------------
require('scripts/globals/roguelite_chests')
-----------------------------------
xi = xi or {}
xi.roguelite = xi.roguelite or {}

-- All numbers of the finds, in percent. Tuning happens here.
xi.roguelite.attachmentOdds =
{
    enemy = 2,  -- From each ordinary enemy
    side  = 50, -- From each side objective
    suits = 50, -- That one suits the frame in use. Otherwise it can be anything.
}

xi.roguelite.attachmentOptions = 3 -- In the chest after a mini-boss

local frame = xi.automaton.frame

-- Which frames make use of an attachment. Nothing keeps it from the others.
local tank    = { [frame.VALOREDGE] = true }
local melee   = { [frame.HARLEQUIN] = true, [frame.VALOREDGE] = true }
local weapons = { [frame.HARLEQUIN] = true, [frame.VALOREDGE] = true, [frame.SHARPSHOT] = true }
local ranged  = { [frame.SHARPSHOT] = true }
local distant = { [frame.SHARPSHOT] = true, [frame.STORMWAKER] = true }
local magic   = { [frame.STORMWAKER] = true }
local any     = {}

-- The basic one of each kind, without the Percolator, because skills are always at their maximum. By element.
local attachments =
{
    { item = xi.item.STROBE_ATTACHMENT,             text = 'Taunts enemies and draws more of their attention',              suits = tank    },
    { item = xi.item.TENSION_SPRING_ATTACHMENT,     text = 'More attack',                                                   suits = weapons },
    { item = xi.item.INHIBITOR_ATTACHMENT,          text = 'Gains TP faster',                                               suits = weapons },
    { item = xi.item.ATTUNER_ATTACHMENT,            text = 'Ignores part of the defense of enemies above its level',        suits = melee   },
    { item = xi.item.REACTIVE_SHIELD_ATTACHMENT,    text = 'Surrounds itself with Blaze Spikes',                            suits = tank    },
    { item = xi.item.FLAME_HOLDER_ATTACHMENT,       text = 'Stronger weapon skills',                                        suits = weapons },
    { item = xi.item.HEAT_CAPACITOR_ATTACHMENT,     text = 'Turns Fire Maneuvers into TP',                                  suits = weapons },
    { item = xi.item.SPEEDLOADER_ATTACHMENT,        text = 'More skillchain damage',                                        suits = weapons },
    { item = xi.item.MAGNIPLUG_ATTACHMENT,          text = 'More damage, up close and from afar',                           suits = weapons },
    { item = xi.item.MANA_BOOSTER_ATTACHMENT,       text = 'Casts faster',                                                  suits = magic   },
    { item = xi.item.LOUDSPEAKER_ATTACHMENT,        text = 'More magic attack',                                             suits = magic   },
    { item = xi.item.SCANNER_ATTACHMENT,            text = 'Picks spells that the enemy does not resist',                   suits = magic   },
    { item = xi.item.TACTICAL_PROCESSOR_ATTACHMENT, text = 'Decides faster what to do',                                     suits = magic   },
    { item = xi.item.TRANQUILIZER_ATTACHMENT,       text = 'More magic accuracy',                                           suits = magic   },
    { item = xi.item.ICE_MAKER_ATTACHMENT,          text = 'Stronger elemental magic',                                      suits = magic   },
    { item = xi.item.POWER_COOLER_ATTACHMENT,       text = 'Spells cost less MP',                                           suits = magic   },
    { item = xi.item.AMPLIFIER_ATTACHMENT,          text = 'More damage from magic bursts',                                 suits = magic   },
    { item = xi.item.ARCANOCLUTCH_ATTACHMENT,       text = 'More magic damage',                                             suits = magic   },
    { item = xi.item.ACCELERATOR_ATTACHMENT,        text = 'More evasion',                                                  suits = melee   },
    { item = xi.item.SCOPE_ATTACHMENT,              text = 'More ranged accuracy',                                          suits = ranged  },
    { item = xi.item.PATTERN_READER_ATTACHMENT,     text = 'Evades better the longer it fights the same enemy',             suits = melee   },
    { item = xi.item.DRUM_MAGAZINE_ATTACHMENT,      text = 'Shoots more often',                                             suits = ranged  },
    { item = xi.item.TURBO_CHARGER_ATTACHMENT,      text = 'Attacks faster',                                                suits = melee   },
    { item = xi.item.REPLICATOR_ATTACHMENT,         text = 'Hides behind shadow images',                                    suits = tank    },
    { item = xi.item.BARRAGE_TURBINE_ATTACHMENT,    text = 'Fires a Barrage',                                               suits = ranged  },
    { item = xi.item.REPEATER_ATTACHMENT,           text = 'Can shoot twice',                                               suits = ranged  },
    { item = xi.item.TRUESIGHTS_ATTACHMENT,         text = 'More ranged damage',                                            suits = ranged  },
    { item = xi.item.SHOCK_ABSORBER_ATTACHMENT,     text = 'Protects itself with Stoneskin',                                suits = tank    },
    { item = xi.item.ARMOR_PLATE_ATTACHMENT,        text = 'Takes less physical damage',                                    suits = tank    },
    { item = xi.item.ANALYZER_ATTACHMENT,           text = 'Takes less damage from a special attack that hit it before',    suits = tank    },
    { item = xi.item.EQUALIZER_ATTACHMENT,          text = 'Takes less damage from big hits',                               suits = tank    },
    { item = xi.item.SCHURZEN_ATTACHMENT,           text = 'Can survive a deadly hit with 1 HP',                            suits = tank    },
    { item = xi.item.HAMMERMILL_ATTACHMENT,         text = 'Stronger Shield Bash',                                          suits = tank    },
    { item = xi.item.BARRIER_MODULE_ATTACHMENT,     text = 'Blocks with its shield more often',                             suits = tank    },
    { item = xi.item.STABILIZER_ATTACHMENT,         text = 'More accuracy, up close and from afar',                         suits = weapons },
    { item = xi.item.VOLT_GUN_ATTACHMENT,           text = 'Hits can add lightning damage',                                 suits = melee   },
    { item = xi.item.HEAT_SEEKER_ATTACHMENT,        text = 'Gets more accurate the longer it fights the same enemy',        suits = weapons },
    { item = xi.item.TARGET_MARKER_ATTACHMENT,      text = 'More accuracy against enemies above its level',                 suits = weapons },
    { item = xi.item.DYNAMO_ATTACHMENT,             text = 'More critical hits',                                            suits = melee   },
    { item = xi.item.COILER_ATTACHMENT,             text = 'Attacks twice more often',                                      suits = melee   },
    { item = xi.item.GALVANIZER_ATTACHMENT,         text = 'Counters attacks',                                              suits = melee   },
    { item = xi.item.MANA_JAMMER_ATTACHMENT,        text = 'More magic defense',                                            suits = tank    },
    { item = xi.item.HEATSINK_ATTACHMENT,           text = 'Maneuvers overload it less often',                              suits = any     },
    { item = xi.item.STEALTH_SCREEN_ATTACHMENT,     text = 'Draws less attention from enemies',                             suits = distant },
    { item = xi.item.MANA_CHANNELER_ATTACHMENT,     text = 'More magic attack, but casts less often',                       suits = magic   },
    { item = xi.item.CONDENSER_ATTACHMENT,          text = 'Can prevent an overload',                                       suits = any     },
    { item = xi.item.STEAM_JACKET_ATTACHMENT,       text = 'Takes less damage from magic of an element that hit it before', suits = tank    },
    { item = xi.item.RESISTER_ATTACHMENT,           text = 'Resists ailments more often',                                   suits = any     },
    { item = xi.item.AUTO_REPAIR_KIT_ATTACHMENT,    text = 'More HP, and heals itself',                                     suits = any     },
    { item = xi.item.FLASHBULB_ATTACHMENT,          text = 'Blinds enemies with Flash, which draws their attention',        suits = tank    },
    { item = xi.item.DAMAGE_GAUGE_ATTACHMENT,       text = 'Heals earlier and more often',                                  suits = magic   },
    { item = xi.item.ERASER_ATTACHMENT,             text = 'Removes ailments',                                              suits = any     },
    { item = xi.item.OPTIC_FIBER_ATTACHMENT,        text = 'Makes its other attachments stronger',                          suits = any     },
    { item = xi.item.VIVI_VALVE_ATTACHMENT,         text = 'Stronger cures',                                                suits = magic   },
    { item = xi.item.ARCANIC_CELL_ATTACHMENT,       text = 'Gains TP from its spells',                                      suits = magic   },
    { item = xi.item.MANA_TANK_ATTACHMENT,          text = 'More MP, and restores it',                                      suits = magic   },
    { item = xi.item.MANA_CONVERTER_ATTACHMENT,     text = 'Turns HP into MP',                                              suits = magic   },
    { item = xi.item.MANA_CONSERVER_ATTACHMENT,     text = 'Some spells cost less MP',                                      suits = magic   },
    { item = xi.item.SMOKE_SCREEN_ATTACHMENT,       text = 'Much more evasion, but much less accuracy',                     suits = tank    },
    { item = xi.item.ECONOMIZER_ATTACHMENT,         text = 'Restores MP when it runs low',                                  suits = magic   },
    { item = xi.item.DISRUPTOR_ATTACHMENT,          text = 'Dispels effects of enemies',                                    suits = any     },
    { item = xi.item.REGULATOR_ATTACHMENT,          text = 'Steals effects of enemies',                                     suits = any     },
}

local firstAttachment = xi.item.STROBE_ATTACHMENT
local idsPerElement   = 32
local elementNames    = { 'Fire', 'Ice', 'Wind', 'Earth', 'Thunder', 'Water', 'Light', 'Dark' }

-- By the level of the job. Those of the first level are equipped at once.
local parts =
{
    {
        level       = 1,
        name        = 'Harlequin',
        items       = { xi.item.HARLEQUIN_FRAME, xi.item.HARLEQUIN_HEAD },
        attachments = { xi.item.STROBE_ATTACHMENT, xi.item.TENSION_SPRING_ATTACHMENT, xi.item.AUTO_REPAIR_KIT_ATTACHMENT },
    },
    {
        level       = 5,
        name        = 'Valoredge',
        items       = { xi.item.VALOREDGE_FRAME, xi.item.VALOREDGE_HEAD },
        attachments = { xi.item.SHOCK_ABSORBER_ATTACHMENT },
    },
    {
        level       = 10,
        name        = 'Sharpshot',
        items       = { xi.item.SHARPSHOT_FRAME, xi.item.SHARPSHOT_HEAD },
        attachments = { xi.item.SCOPE_ATTACHMENT },
    },
    {
        level       = 15,
        name        = 'Stormwaker',
        items       = { xi.item.STORMWAKER_FRAME, xi.item.STORMWAKER_HEAD },
        attachments = { xi.item.LOUDSPEAKER_ATTACHMENT },
    },
}

local function tellPlace(player)
    player:printToPlayer('Set up your automaton in the main menu: Equipment, Automaton. Deactivate it first. Between fights it can come back at once.', xi.msg.channel.SYSTEM_3)
end

---@param player CBaseEntity
---@return boolean
xi.roguelite.hasAutomaton = function(player)
    return player:getMainJob() == xi.job.PUP or player:getSubJob() == xi.job.PUP
end

-----------------------------------
-- Attachments
-----------------------------------

---@param entry table From attachments
---@return table option As a boon, for the chest and the shop
local function getOption(entry)
    local element = math.floor((entry.item - firstAttachment) / idsPerElement) + 1

    return
    {
        item   = entry.item,
        name   = xi.roguelite.getItemName(entry.item),
        text   = string.format('%s (%s)', entry.text, elementNames[element]),
        rarity = xi.roguelite.rarity.COMMON,
    }
end

-- What the player has or can still take here does not come again
---@param player CBaseEntity
---@param run table
---@param amount integer
---@return table[] options Fewer if nothing is left
xi.roguelite.rollAttachments = function(player, run, amount)
    local offered = {}
    for _, chest in ipairs(run.chests) do
        for _, option in ipairs(chest.visit == run.visit and not chest.taken and chest.options or {}) do
            offered[option.item or 0] = true
        end
    end

    if run.shop and run.shop.visit == run.visit and run.shop.attachment then
        offered[run.shop.attachment.item] = true
    end

    local pool = {}
    for _, entry in ipairs(attachments) do
        if not offered[entry.item] and not player:hasAttachment(entry.item) then
            table.insert(pool, entry)
        end
    end

    local options = {}
    for _ = 1, math.min(amount, #pool) do
        local suiting = {}
        for index, entry in ipairs(pool) do
            if entry.suits[player:getAutomatonFrame()] then
                table.insert(suiting, index)
            end
        end

        local index = math.randomInt(1, #pool)
        if
            #suiting > 0 and
            math.randomInt(1, 100) <= xi.roguelite.attachmentOdds.suits
        then
            index = suiting[math.randomInt(1, #suiting)]
        end

        table.insert(options, getOption(table.remove(pool, index)))
    end

    return options
end

-- It is ready at once, and never in the bag
---@param player CBaseEntity
---@param option table
xi.roguelite.findAttachment = function(player, option)
    player:unlockAttachment(option.item)
    player:messageSpecial(zones[player:getZoneID()].text.ITEM_OBTAINED, option.item)
    player:printToPlayer(string.format('%s, for your automaton: %s.', option.name, option.text), xi.msg.channel.SYSTEM_3)
    tellPlace(player)
end

---@param player CBaseEntity
---@param run table
---@param odds integer In percent
xi.roguelite.dropAttachment = function(player, run, odds)
    if not xi.roguelite.hasAutomaton(player) or math.randomInt(1, 100) > odds then
        return
    end

    for _, option in ipairs(xi.roguelite.rollAttachments(player, run, 1)) do
        xi.roguelite.findAttachment(player, option)
    end
end

-----------------------------------
-- The automaton itself
-----------------------------------

-- Every run starts over
---@param player CBaseEntity
xi.roguelite.resetAutomaton = function(player)
    local pet = player:getPet()
    if pet and pet:isAutomaton() then
        player:despawnPet()
    end

    player:resetAutomaton()
    player:resetRecast(xi.recast.ABILITY, xi.recastID.ACTIVATE)
end

---@param player CBaseEntity
---@param level integer Of the job
xi.roguelite.learnAutomatonParts = function(player, level)
    local isNew = false
    for _, part in ipairs(parts) do
        if part.level <= level and not player:hasAttachment(part.items[1]) then
            isNew = true
            for _, itemId in ipairs(part.items) do
                player:unlockAttachment(itemId)
            end

            local names = {}
            for index, itemId in ipairs(part.attachments) do
                player:unlockAttachment(itemId)
                table.insert(names, xi.roguelite.getItemName(itemId))
                if part.level == 1 then
                    player:setAttachment(itemId, index - 1)
                end
            end

            player:printToPlayer(string.format('Your automaton can use the %s frame and head, with %s.', part.name, table.concat(names, ', ')), xi.msg.channel.SYSTEM_3)
        end
    end

    if isNew then
        tellPlace(player)
    end
end

-- Between fights it can be changed and called again at once. It comes back as it left, so that this is no free healing.
---@param player CBaseEntity
---@param pet CBaseEntity
xi.roguelite.onDeactivate = function(player, pet)
    local run = xi.roguelite.runs[player:getID()]
    if not run then
        return
    end

    run.automaton = nil
    if
        player:isEngaged() or
        player:hasEnmity() or
        pet:isEngaged() or
        pet:hasEnmity()
    then
        return
    end

    run.automaton = { health = pet:getHP() / pet:getMaxHP(), mana = pet:getMP() / math.max(1, pet:getMaxMP()) }
    player:resetRecast(xi.recast.ABILITY, xi.recastID.ACTIVATE)
end

---@param player CBaseEntity
---@param pet CBaseEntity
xi.roguelite.onActivate = function(player, pet)
    local run  = xi.roguelite.runs[player:getID()]
    local left = run and run.automaton
    if not left then
        return
    end

    run.automaton = nil
    pet:setHP(math.max(1, math.floor(pet:getMaxHP() * left.health)))
    pet:setMP(math.floor(pet:getMaxMP() * left.mana))
end
