-----------------------------------
-- Level bonuses that the launcher sells for each job, see docs/roguelite_upgrades.md
-- Jobs have no traits of their own during a run, so these are the only ones.
-----------------------------------
xi           = xi or {}
xi.roguelite = xi.roguelite or {}

-- Local variables for what no modifier exists for. The scripts that read them add the value.
xi.roguelite.jobBonusVar =
{
    AMBUSH                    = '[Run]Ambush',        -- Accuracy from behind
    PROTECT_SHELL_DURATION    = '[Run]ProtectShell',  -- Percent
    ELEMENTAL_DEBUFF_DURATION = '[Run]DebuffSeconds', -- Seconds
}

local bonusVar = xi.roguelite.jobBonusVar

-- What an entry of data/roguelite/jobs does, by its name there. The total of all bought entries is multiplied by the factor.
-- trait is what the client lists, and what turns on the parts of the server that ask for the trait.
xi.roguelite.jobEffects =
{
    -- Traits
    ['Accuracy']                                = { trait = xi.trait.ACCURACY_BONUS,        mods = { [xi.mod.ACC] = 1 } },
    ['Accuracy and Ranged Accuracy']            = { trait = xi.trait.ACCURACY_BONUS,        mods = { [xi.mod.ACC] = 1, [xi.mod.RACC] = 1 } },
    ['Accuracy from behind (Ambush)']           = { trait = xi.trait.AMBUSH,                var = bonusVar.AMBUSH },
    ['Attack']                                  = { trait = xi.trait.ATTACK_BONUS,          mods = { [xi.mod.ATT] = 1 } },
    ['Bar-element spells: resistance']          = { mods = { [xi.mod.BARSPELL_AMOUNT] = 1 } },
    ['Burn, Frost and similar: damage']         = { mods = { [xi.mod.ELEMENTAL_DEBUFF_EFFECT] = 2 } },
    ['Burn, Frost and similar: duration']       = { var = bonusVar.ELEMENTAL_DEBUFF_DURATION },
    ['Conserve MP']                             = { trait = xi.trait.CONSERVE_MP,           mods = { [xi.mod.CONSERVE_MP] = 1 } },
    ['Counter']                                 = { trait = xi.trait.COUNTER,               mods = { [xi.mod.COUNTER] = 1 } },
    ['Critical hit damage']                     = { trait = xi.trait.CRITICAL_ATTACK_BONUS, mods = { [xi.mod.CRIT_DMG_INCREASE] = 1 } },
    ['Critical hit rate']                       = { mods = { [xi.mod.CRITHITRATE] = 1 } },
    ['Cure casting time']                       = { mods = { [xi.mod.CURE_CAST_TIME] = -1 } },
    ['Cure potency']                            = { mods = { [xi.mod.CURE_POTENCY] = 1 } },
    ['Dagger damage']                           = { skill = xi.skill.DAGGER,                mods = { [xi.mod.MAIN_DMG_RATING] = 1 } },
    ['Defense']                                 = { trait = xi.trait.DEFENSE_BONUS,         mods = { [xi.mod.DEF] = 1 } },
    ['Divine Benison']                          = { trait = xi.trait.DIVINE_BENISON,        mods = { [xi.mod.DIVINE_BENISON] = 1 } },
    ['Double Attack']                           = { trait = xi.trait.DOUBLE_ATTACK,         mods = { [xi.mod.DOUBLE_ATTACK] = 1 } },
    ['"Drain" and "Aspir": amount']             = { mods = { [xi.mod.ENH_DRAIN_ASPIR] = 1 } },
    ['Dual Wield']                              = { trait = xi.trait.DUAL_WIELD,            mods = { [xi.mod.DUAL_WIELD] = 1 } },
    ['Elemental magic accuracy']                = { mods = { [xi.mod.ELEM] = 1 } },
    ['Elemental magic casting time']            = { trait = xi.trait.ELEMENTAL_CELERITY,    mods = { [xi.mod.ELEMENTAL_CELERITY] = -1 } },
    ['Enfeebling magic duration']               = { mods = { [xi.mod.ENF_MAG_DURATION] = 1 } },
    ['Enfeebling magic potency']                = { mods = { [xi.mod.ENF_MAG_POTENCY] = 1 } },
    ['Enhancing magic duration']                = { mods = { [xi.mod.ENH_MAGIC_DURATION] = 1 } },
    ['Enmity']                                  = { mods = { [xi.mod.ENMITY] = 1 } },
    ['Enspell damage']                          = { mods = { [xi.mod.ENSPELL_DMG_BONUS] = 1 } },
    ['Evasion']                                 = { trait = xi.trait.EVASION_BONUS,         mods = { [xi.mod.EVA] = 1 } },
    ['Fast Cast']                               = { trait = xi.trait.FAST_CAST,             mods = { [xi.mod.FASTCAST] = 1 } },
    ['Fencer: critical hit rate']               = { trait = xi.trait.FENCER,                mods = { [xi.mod.FENCER_CRITHITRATE] = 1 } },
    ['Fencer: TP bonus']                        = { trait = xi.trait.FENCER,                mods = { [xi.mod.FENCER_TP_BONUS] = 1 } },
    ['Gilfinder']                               = { trait = xi.trait.GILFINDER,             mods = { [xi.mod.GILFINDER] = 1 } },
    ['Kick Attacks']                            = { trait = xi.trait.KICK_ATTACKS,          mods = { [xi.mod.KICK_ATTACK_RATE] = 1 } },
    ['Magic Accuracy']                          = { trait = xi.trait.MAGIC_ACCURACY_BONUS,  mods = { [xi.mod.MACC] = 1 } },
    ['Magic Attack']                            = { trait = xi.trait.MAGIC_ATTACK_BONUS,    mods = { [xi.mod.MATT] = 1 } },
    ['Magic burst damage']                      = { trait = xi.trait.MAGIC_BURST_BONUS,     mods = { [xi.mod.MAGIC_BURST_BONUS_UNCAPPED] = 1 } },
    ['Magic Defense']                           = { trait = xi.trait.MAGIC_DEFENSE_BONUS,   mods = { [xi.mod.MDEF] = 1 } },
    ['Martial Arts: hand-to-hand delay']        = { trait = xi.trait.MARTIAL_ARTS,          mods = { [xi.mod.MARTIAL_ARTS] = -1 } },
    ['Max HP']                                  = { trait = xi.trait.MAX_HP_BOOST,          mods = { [xi.mod.HP] = 1 } },
    ['Max HP and Max MP']                       = { trait = xi.trait.MAX_HP_BOOST,          mods = { [xi.mod.HP] = 1, [xi.mod.MP] = 1 } },
    ['Max MP']                                  = { trait = xi.trait.MAX_MP_BOOST,          mods = { [xi.mod.MP] = 1 } },
    ['MP recovered while healing']              = { trait = xi.trait.CLEAR_MIND,            mods = { [xi.mod.MPHEAL] = 1 } },
    ['Protect and Shell: duration']             = { var = bonusVar.PROTECT_SHELL_DURATION },
    ['Rapid Shot']                              = { trait = xi.trait.RAPID_SHOT,            mods = { [xi.mod.RAPID_SHOT] = 1 } },
    ['Refresh (trait)']                         = { trait = xi.trait.AUTO_REFRESH,          mods = { [xi.mod.REFRESH] = 1 } },
    ['Regen (trait)']                           = { trait = xi.trait.AUTO_REGEN,            mods = { [xi.mod.REGEN] = 1 } },
    ['Skillchain damage']                       = { trait = xi.trait.SKILLCHAIN_BONUS,      mods = { [xi.mod.SKILLCHAINBONUS] = 1 } },
    ['Smite']                                   = { trait = xi.trait.SMITE,                 mods = { [xi.mod.SMITE] = 2.56 } },
    ['Snapshot']                                = { trait = xi.trait.SNAPSHOT,              mods = { [xi.mod.SNAPSHOT] = 1 } },
    ['Spell interruption rate']                 = { mods = { [xi.mod.SPELLINTERRUPT] = -1 } },
    ['Subtle Blow']                             = { trait = xi.trait.SUBTLE_BLOW,           mods = { [xi.mod.SUBTLE_BLOW] = 1 } },
    ['TP gained from elemental magic (Occult Acumen)'] = { trait = xi.trait.OCCULT_ACUMEN,  mods = { [xi.mod.OCCULT_ACUMEN] = 1 } },
    ['TP gained when guarding (Tactical Guard)'] = { trait = xi.trait.TACTICAL_GUARD,       mods = { [xi.mod.TACTICAL_GUARD] = 1 } },
    ['Treasure Hunter']                         = { trait = xi.trait.TREASURE_HUNTER,       mods = { [xi.mod.TREASURE_HUNTER] = 1 } },
    ['Triple Attack']                           = { trait = xi.trait.TRIPLE_ATTACK,         mods = { [xi.mod.TRIPLE_ATTACK] = 1 } },

    -- Traits without a number
    ['Alertness']                               = { trait = xi.trait.ALERTNESS },
    ['Assassin']                                = { trait = xi.trait.ASSASSIN },
    ['Divine Veil']                             = { trait = xi.trait.DIVINE_VEIL },

    -- Abilities that a modifier changes
    ['Accomplice and Collaborator: enmity taken'] = { mods = { [xi.mod.ACC_COLLAB_EFFECT] = 1 } },
    ['"Barrage": accuracy']                     = { mods = { [xi.mod.BARRAGE_ACC] = 1 } },
    ['"Barrage": shots']                        = { mods = { [xi.mod.BARRAGE_COUNT] = 1 } },
    ['"Berserk": attack']                       = { mods = { [xi.mod.BERSERK_POTENCY] = 1 } },
    ['"Berserk": duration']                     = { mods = { [xi.mod.BERSERK_DURATION] = 1 } },
    ['"Boost": attack']                         = { mods = { [xi.mod.BOOST_EFFECT] = 10 } },
    ['"Chakra": healing']                       = { mods = { [xi.mod.CHAKRA_MULT] = 1 } },
    ['"Counterstance": counter']                = { mods = { [xi.mod.COUNTERSTANCE_EFFECT] = 1 } },
    ['"Defender": duration']                    = { mods = { [xi.mod.DEFENDER_DURATION] = 1 } },
    ['"Dodge": evasion']                        = { mods = { [xi.mod.DODGE_EFFECT] = 1 } },
    ['"Flee": duration']                        = { mods = { [xi.mod.FLEE_DURATION] = 1 } },
    ['"Focus": accuracy']                       = { mods = { [xi.mod.FOCUS_EFFECT] = 1 } },
    ['"Footwork": attack']                      = { mods = { [xi.mod.FOOTWORK_ATT_BONUS] = 2.56 } },
    ['"Perfect Dodge": duration']               = { mods = { [xi.mod.PERFECT_DODGE] = 1 } },
    ['"Refresh" (spell): potency']              = { mods = { [xi.mod.ENHANCES_REFRESH] = 1 } },
    ['"Regen" (spell): duration']               = { mods = { [xi.mod.REGEN_DURATION] = 1 } },
    ['"Regen" (spell): potency']                = { mods = { [xi.mod.REGEN_MULTIPLIER] = 1 } },
    ['"Retaliation": damage']                   = { mods = { [xi.mod.RETALIATION] = 1 } },
    ['"Shadowbind": duration']                  = { mods = { [xi.mod.SHADOW_BIND_EXT] = 1 } },
    ['"Sneak Attack": DEX bonus']               = { mods = { [xi.mod.SNEAK_ATK_DEX] = 1 } },
    ['"Steal": success rate']                   = { mods = { [xi.mod.STEAL] = 0.5 } }, -- Each point counts twice
    ['"Stoneskin": strength']                   = { mods = { [xi.mod.STONESKIN_BONUS_HP] = 1 } },
    ['"Trick Attack": AGI bonus']               = { mods = { [xi.mod.TRICK_ATK_AGI] = 1 } },
    ['"Velocity Shot": aiming delay']           = { mods = { [xi.mod.VELOCITY_SNAPSHOT_BONUS] = -1 } },
    ['"Velocity Shot": ranged attack']          = { mods = { [xi.mod.VELOCITY_RATT_BONUS] = 1 } },
    ['"Warcry": duration']                      = { mods = { [xi.mod.WARCRY_DURATION] = 1 } },
}

-- Everything that is active, as { [name] = total }. An entry of the support job needs its own purchase.
local function getTotals(member, bonuses)
    local totals = {}
    for _, bonus in ipairs(bonuses) do
        local level = 0
        if bonus.support and bonus.job == member:getSubJob() then
            level = member:getSubLvl()
        elseif not bonus.support and bonus.job == member:getMainJob() then
            level = member:getMainLvl()
        end

        if bonus.level <= level then
            for name, value in pairs(bonus.effects) do
                totals[name] = (totals[name] or 0) + value
            end
        end
    end

    return totals
end

-- Counts again after a change of level, job or weapon, so it can be called at any time
---@param member CBaseEntity
---@param run table
xi.roguelite.updateJobBonuses = function(member, run)
    local weapon  = member:getWeaponSkillType(xi.slot.MAIN)
    local key     = string.format('%d %d %d %d %d', member:getMainJob(), member:getMainLvl(), member:getSubJob(), member:getSubLvl(), weapon)
    local applied = run.jobBonuses[member:getID()]
    if applied and applied.key == key then
        return
    end

    for mod, value in pairs(applied and applied.mods or {}) do
        member:delMod(mod, value)
    end

    for _, var in pairs(bonusVar) do
        member:setLocalVar(var, 0)
    end

    local mods   = {}
    local traits = {}
    for name, total in pairs(getTotals(member, run.bonuses)) do
        local effect = xi.roguelite.jobEffects[name]
        if effect and (not effect.skill or effect.skill == weapon) then
            for mod, factor in pairs(effect.mods or {}) do
                mods[mod] = (mods[mod] or 0) + math.floor(total * factor + 0.5)
            end

            if effect.var then
                member:setLocalVar(effect.var, total)
            end

            if effect.trait then
                table.insert(traits, effect.trait)
            end
        end
    end

    for mod, value in pairs(mods) do
        member:addMod(mod, value)
    end

    run.jobBonuses[member:getID()] = { key = key, mods = mods }
    member:setRunTraits(traits)
    member:updateHealth()
end
