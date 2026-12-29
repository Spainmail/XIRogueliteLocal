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
    PHALANX                   = '[Run]Phalanx',       -- Damage

    -- Seconds
    ASYLUM_DURATION           = '[Run]Asylum',
    BULLY_DURATION            = '[Run]Bully',
    CHAINSPELL_DURATION       = '[Run]Chainspell',
    HUNDRED_FISTS_DURATION    = '[Run]HundredFists',
    IMPETUS_DURATION          = '[Run]Impetus',
    MANAFONT_DURATION         = '[Run]Manafont',
    MIGHTY_STRIKES_DURATION   = '[Run]MightyStrikes',

    -- Added to what the ability does, or taken off a penalty
    AGGRESSOR_ACCURACY        = '[Run]AggressorAcc',
    AGGRESSOR_EVASION         = '[Run]AggressorEva',
    BERSERK_DEFENSE           = '[Run]BerserkDef',
    COMPOSURE_ACCURACY        = '[Run]ComposureAcc',
    DECOY_SHOT_CUMULATIVE     = '[Run]DecoyShotCE',
    DECOY_SHOT_VOLATILE       = '[Run]DecoyShotVE',
    DEFENDER_DEFENSE          = '[Run]DefenderDef',
    DEFENDER_ENMITY           = '[Run]DefenderEnmity',
    DESPOIL                   = '[Run]Despoil',       -- Weakens enemies that have nothing to take too
    DOUBLE_SHOT_RATE          = '[Run]DoubleShot',
    EAGLE_EYE_SHOT_DAMAGE     = '[Run]EagleEyeShot',
    FLASHY_SHOT_RANK          = '[Run]FlashyShot',
    MUG_GIL                   = '[Run]MugGil',
    SHARPSHOT_CRITICAL_HIT    = '[Run]SharpshotCrit',
    SHARPSHOT_ENMITY          = '[Run]SharpshotEnmity',
    TOMAHAWK                  = '[Run]Tomahawk',      -- Needs no Throwing Tomahawk
}

local bonusVar = xi.roguelite.jobBonusVar

-- What an entry of data/roguelite/jobs does, by its name there. The total of all bought entries is multiplied by the factor.
-- trait is what the client lists, and what turns on the parts of the server that ask for the trait.
-- ability is a new ability, and recast is the ability that is ready sooner.
-- merits are values that count as if the merit points of the original game were spent. Its merit abilities do nothing without them.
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

    -- Abilities
    ['Assassin\'s Charge']                      = { ability = xi.jobAbility.ASSASSINS_CHARGE, merits = { [xi.merit.ASSASSINS_CHARGE] = 5 } },
    ['Asylum']                                  = { ability = xi.jobAbility.ASYLUM },
    ['Blood Rage']                              = { ability = xi.jobAbility.BLOOD_RAGE },
    ['Bounty Shot']                             = { ability = xi.jobAbility.BOUNTY_SHOT },
    ['Brazen Rush']                             = { ability = xi.jobAbility.BRAZEN_RUSH },
    ['Bully']                                   = { ability = xi.jobAbility.BULLY },
    ['Cascade']                                 = { ability = xi.jobAbility.CASCADE },
    ['Conspirator']                             = { ability = xi.jobAbility.CONSPIRATOR },
    ['Decoy Shot']                              = { ability = xi.jobAbility.DECOY_SHOT },
    ['Despoil']                                 = { ability = xi.jobAbility.DESPOIL, var = bonusVar.DESPOIL },
    ['Devotion']                                = { ability = xi.jobAbility.DEVOTION, merits = { [xi.merit.DEVOTION] = 5 } },
    ['Divine Caress']                           = { ability = xi.jobAbility.DIVINE_CARESS },
    ['Double Shot']                             = { ability = xi.jobAbility.DOUBLE_SHOT },
    ['Enmity Douse']                            = { ability = xi.jobAbility.ENMITY_DOUSE },
    ['Feint']                                   = { ability = xi.jobAbility.FEINT, merits = { [xi.merit.FEINT] = 25 } },
    ['Flashy Shot']                             = { ability = xi.jobAbility.FLASHY_SHOT, var = bonusVar.FLASHY_SHOT_RANK },
    ['Formless Strikes']                        = { ability = xi.jobAbility.FORMLESS_STRIKES, merits = { [xi.merit.FORMLESS_STRIKES] = 5 } },
    ['Hover Shot']                              = { ability = xi.jobAbility.HOVER_SHOT },
    ['Impetus']                                 = { ability = xi.jobAbility.IMPETUS },
    ['Inner Strength']                          = { ability = xi.jobAbility.INNER_STRENGTH },
    ['Larceny']                                 = { ability = xi.jobAbility.LARCENY },
    ['Mana Wall']                               = { ability = xi.jobAbility.MANA_WALL },
    ['Manawell']                                = { ability = xi.jobAbility.MANAWELL },
    ['Mantra']                                  = { ability = xi.jobAbility.MANTRA, merits = { [xi.merit.MANTRA] = 4 } },
    ['Martyr']                                  = { ability = xi.jobAbility.MARTYR, merits = { [xi.merit.MARTYR] = 5 } },
    ['Overkill']                                = { ability = xi.jobAbility.OVERKILL },
    ['Perfect Counter']                         = { ability = xi.jobAbility.PERFECT_COUNTER },
    ['Restraint']                               = { ability = xi.jobAbility.RESTRAINT },
    ['Saboteur']                                = { ability = xi.jobAbility.SABOTEUR },
    ['Spontaneity']                             = { ability = xi.jobAbility.SPONTANEITY },
    ['Stealth Shot']                            = { ability = xi.jobAbility.STEALTH_SHOT, merits = { [xi.merit.STEALTH_SHOT] = 10 } },
    ['Stymie']                                  = { ability = xi.jobAbility.STYMIE },
    ['Subtle Sorcery']                          = { ability = xi.jobAbility.SUBTLE_SORCERY },
    ['Tomahawk']                                = { ability = xi.jobAbility.TOMAHAWK, merits = { [xi.merit.TOMAHAWK] = 15 }, var = bonusVar.TOMAHAWK },
    ['Warrior\'s Charge']                       = { ability = xi.jobAbility.WARRIORS_CHARGE, merits = { [xi.merit.WARRIORS_CHARGE] = 5 } },

    -- Shorter recasts
    ['"Convert": recast']                       = { recast = xi.jobAbility.CONVERT },
    ['"Divine Seal": recast']                   = { recast = xi.jobAbility.DIVINE_SEAL },
    ['"Elemental Seal": recast']                = { recast = xi.jobAbility.ELEMENTAL_SEAL },
    ['"Mana Wall": recast']                     = { recast = xi.jobAbility.MANA_WALL },
    ['"Perfect Counter": recast']               = { recast = xi.jobAbility.PERFECT_COUNTER },
    ['"Provoke": recast']                       = { recast = xi.jobAbility.PROVOKE },
    ['"Saboteur": recast']                      = { recast = xi.jobAbility.SABOTEUR },
    ['"Sneak Attack": recast']                  = { recast = xi.jobAbility.SNEAK_ATTACK },
    ['"Trick Attack": recast']                  = { recast = xi.jobAbility.TRICK_ATTACK },

    -- Abilities that their own script changes
    ['"Aggressor": accuracy']                   = { var = bonusVar.AGGRESSOR_ACCURACY },
    ['"Aggressor": evasion penalty']            = { var = bonusVar.AGGRESSOR_EVASION, factor = -1 },
    ['Ancient Magic: Magic Attack']             = { merits = { [xi.merit.ANCIENT_MAGIC_ATK_BONUS] = 1 } },
    ['"Assassin\'s Charge": Quadruple Attack']  = { merits = { [xi.merit.ASSASSINS_CHARGE] = 1 } },
    ['"Asylum": duration']                      = { var = bonusVar.ASYLUM_DURATION },
    ['Aura Steal: chance']                      = { trait = xi.trait.AURA_STEAL, merits = { [xi.merit.AURA_STEAL] = 1 } },
    ['"Berserk": defense penalty']              = { var = bonusVar.BERSERK_DEFENSE, factor = -1 },
    ['"Blood Rage": duration']                  = { mods = { [xi.mod.ENHANCES_BLOOD_RAGE] = 1 } },
    ['"Bully": duration']                       = { var = bonusVar.BULLY_DURATION },
    ['"Chainspell": duration']                  = { var = bonusVar.CHAINSPELL_DURATION },
    ['"Chakra": also removes Paralysis']        = { mods = { [xi.mod.CHAKRA_REMOVAL] = 1 } },
    ['"Composure": accuracy']                   = { var = bonusVar.COMPOSURE_ACCURACY },
    ['Dead Aim']                                = { trait = xi.trait.DEAD_AIM, mods = { [xi.mod.DEAD_AIM_EFFECT] = 1 } },
    ['"Decoy Shot": cumulative enmity limit']   = { var = bonusVar.DECOY_SHOT_CUMULATIVE },
    ['"Decoy Shot": volatile enmity limit']     = { var = bonusVar.DECOY_SHOT_VOLATILE },
    ['"Defender": defense']                     = { var = bonusVar.DEFENDER_DEFENSE },
    ['"Defender": enmity']                      = { var = bonusVar.DEFENDER_ENMITY },
    ['"Devotion": MP given']                    = { merits = { [xi.merit.DEVOTION] = 1 } },
    ['"Double Shot": activation rate']          = { var = bonusVar.DOUBLE_SHOT_RATE },
    ['"Eagle Eye Shot": damage']                = { var = bonusVar.EAGLE_EYE_SHOT_DAMAGE },
    ['"Feint": evasion penalty']                = { mods = { [xi.mod.AUGMENTS_FEINT] = 1 } },
    ['"Hundred Fists": duration']               = { var = bonusVar.HUNDRED_FISTS_DURATION },
    ['"Impetus": duration']                     = { var = bonusVar.IMPETUS_DURATION },
    ['Invigorate: Chakra adds Regen for 24 sec'] = { merits = { [xi.merit.INVIGORATE] = 24 } },
    ['Invigorate: Regen duration']              = { merits = { [xi.merit.INVIGORATE] = 1 } },
    ['"Manafont": duration']                    = { var = bonusVar.MANAFONT_DURATION },
    ['"Mantra": max HP']                        = { merits = { [xi.merit.MANTRA] = 1 } },
    ['"Martyr": HP given']                      = { merits = { [xi.merit.MARTYR] = 1 } },
    ['"Mighty Strikes": duration']              = { var = bonusVar.MIGHTY_STRIKES_DURATION },
    ['"Mug": gil']                              = { var = bonusVar.MUG_GIL },
    ['Penance: Chi Blast slows TP gain for 20 sec'] = { merits = { [xi.merit.PENANCE] = 20 } },
    ['Penance: duration']                       = { merits = { [xi.merit.PENANCE] = 1 } },
    ['Phalanx: damage reduction']               = { var = bonusVar.PHALANX },
    ['"Restraint": build-up speed']             = { mods = { [xi.mod.ENHANCES_RESTRAINT] = 1 } },
    ['"Sharpshot": critical hit rate']          = { var = bonusVar.SHARPSHOT_CRITICAL_HIT },
    ['"Sharpshot": enmity']                     = { var = bonusVar.SHARPSHOT_ENMITY, factor = -1 },
    ['"Sharpshot": ranged accuracy']            = { mods = { [xi.mod.SHARPSHOT] = 1 } },
    ['"Tomahawk": duration']                    = { merits = { [xi.merit.TOMAHAWK] = 1 } },
    ['True Shot']                               = { trait = xi.trait.TRUE_SHOT, mods = { [xi.mod.TRUE_SHOT_EFFECT] = 1 } },
    ['"Warcry": TP bonus']                      = { merits = { [xi.merit.SAVAGERY] = 1 } },
    ['"Warrior\'s Charge": Triple Attack']      = { merits = { [xi.merit.WARRIORS_CHARGE] = 1 } },
    ['Wide Scan']                               = { wideScan = true },
}

-- The launcher sells these pairs as one
local abilityPairs =
{
    ['Accomplice and Collaborator'] = { xi.jobAbility.ACCOMPLICE, xi.jobAbility.COLLABORATOR },
    ['Afflatus Solace and Misery']  = { xi.jobAbility.AFFLATUS_SOLACE, xi.jobAbility.AFFLATUS_MISERY },
}

local skillByName =
{
    ['Archery']          = xi.skill.ARCHERY,
    ['Axe']              = xi.skill.AXE,
    ['Club']             = xi.skill.CLUB,
    ['Dagger']           = xi.skill.DAGGER,
    ['Dark Magic']       = xi.skill.DARK_MAGIC,
    ['Divine Magic']     = xi.skill.DIVINE_MAGIC,
    ['Elemental Magic']  = xi.skill.ELEMENTAL_MAGIC,
    ['Enfeebling Magic'] = xi.skill.ENFEEBLING_MAGIC,
    ['Enhancing Magic']  = xi.skill.ENHANCING_MAGIC,
    ['Evasion']          = xi.skill.EVASION,
    ['Great Axe']        = xi.skill.GREAT_AXE,
    ['Great Sword']      = xi.skill.GREAT_SWORD,
    ['Guarding']         = xi.skill.GUARD,
    ['Hand-to-Hand']     = xi.skill.HAND_TO_HAND,
    ['Healing Magic']    = xi.skill.HEALING_MAGIC,
    ['Marksmanship']     = xi.skill.MARKSMANSHIP,
    ['Parrying']         = xi.skill.PARRY,
    ['Shield']           = xi.skill.SHIELD,
    ['Staff']            = xi.skill.STAFF,
    ['Sword']            = xi.skill.SWORD,
}

local rankByName =
{
    ['A+'] = xi.skillRank.A_PLUS,
    ['A']  = xi.skillRank.A,
    ['B+'] = xi.skillRank.B_PLUS,
    ['B']  = xi.skillRank.B,
    ['B-'] = xi.skillRank.B_MINUS,
    ['C+'] = xi.skillRank.C_PLUS,
    ['C']  = xi.skillRank.C,
}

-- The original game has nothing above A+, so these are points above its cap at some levels, with even steps between them
local rankAboveAPlus =
{
    ['S-'] = { { 1, 1 }, { 30, 2 }, { 50,  3 }, { 75,  7 } },
    ['S']  = { { 1, 2 }, { 30, 4 }, { 50,  6 }, { 75, 14 } },
    ['S+'] = { { 1, 3 }, { 30, 7 }, { 50, 10 }, { 75, 24 } },
}

-- The game only knows whether someone has a trait, and has a name for a higher rank of these. The list of traits in the
-- game shows them, and the run window and !run traits tell the rank of every trait.
local higherRanks =
{
    [xi.trait.TREASURE_HUNTER] = { xi.trait.TREASURE_HUNTER_II, xi.trait.TREASURE_HUNTER_III },
    [xi.trait.MAX_HP_BOOST]    = { xi.trait.MAX_HP_BOOST_II },
}

-- Everything that is active, as { [name] = total }. An entry of the support job needs its own purchase.
-- Each bought entry with a trait is one rank of it.
local function getTotals(member, bonuses)
    local totals = {}
    local ranks  = {}
    for _, bonus in ipairs(bonuses) do
        local level = 0
        if bonus.support and bonus.job == member:getSubJob() then
            level = member:getSubLvl()
        elseif not bonus.support and bonus.job == member:getMainJob() then
            level = member:getMainLvl()
        end

        if bonus.level <= level then
            local traits = {}
            for name, value in pairs(bonus.effects) do
                totals[name] = (totals[name] or 0) + value

                local effect = xi.roguelite.jobEffects[name]
                if effect and effect.trait then
                    traits[effect.trait] = true
                end
            end

            for trait in pairs(traits) do
                ranks[trait] = (ranks[trait] or 0) + 1
            end
        end
    end

    return totals, ranks
end

local function getRankCap(rank, level)
    local points = rankAboveAPlus[rank]
    if not points then
        return xi.data.skillLevel.getSkillCap(level, rankByName[rank])
    end

    local above = points[#points][2]
    for index = 1, #points - 1 do
        local low, high = points[index], points[index + 1]
        if level >= low[1] and level < high[1] then
            above = low[2] + (high[2] - low[2]) * (level - low[1]) / (high[1] - low[1])
        end
    end

    return xi.data.skillLevel.getSkillCap(level, xi.skillRank.A_PLUS) + math.floor(above + 0.5)
end

-- Points above the skill caps of the main job, by skill. Several ranks of the original game share a cap at low levels,
-- so every bought rank is worth at least one point more than the one before.
local function getSkillPoints(member, skills)
    local all   = {}
    local level = member:getMainLvl()
    for _, skill in ipairs(skills) do
        if skill.job == member:getMainJob() then
            local points = 0
            for _, rank in ipairs(skill.ranks) do
                points = math.max(points + 1, getRankCap(rank, level) - getRankCap(skill.start, level))
            end

            all[skillByName[skill.name]] = points
        end
    end

    return all
end

-- Abilities of the jobs that are known before their normal level
local function getEarlyAbilities(member, abilities)
    local known = {}
    for _, ability in ipairs(abilities) do
        local isMain    = not ability.support and ability.job == member:getMainJob() and ability.level <= member:getMainLvl()
        local isSupport = ability.support and ability.job == member:getSubJob() and ability.level <= member:getSubLvl()
        if isMain or isSupport then
            local ids = abilityPairs[ability.name] or { xi.jobAbility[string.gsub(string.upper(ability.name), ' ', '_')] }
            for _, id in ipairs(ids) do
                table.insert(known, id)
            end
        end
    end

    return known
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

    local mods    = {}
    local bonuses =
    {
        traits    = {},
        abilities = getEarlyAbilities(member, run.abilities),
        recasts   = {},
        merits    = {},
        skills    = getSkillPoints(member, run.skills),
        wideScan  = 0,
    }

    local totals, ranks = getTotals(member, run.bonuses)
    for trait, rank in pairs(ranks) do
        table.insert(bonuses.traits, trait)
        for i, higher in ipairs(higherRanks[trait] or {}) do
            if rank > i then
                table.insert(bonuses.traits, higher)
            end
        end
    end

    for name, total in pairs(totals) do
        local effect = xi.roguelite.jobEffects[name]
        if effect and (not effect.skill or effect.skill == weapon) then
            for mod, factor in pairs(effect.mods or {}) do
                mods[mod] = (mods[mod] or 0) + math.floor(total * factor + 0.5)
            end

            for merit, factor in pairs(effect.merits or {}) do
                bonuses.merits[merit] = (bonuses.merits[merit] or 0) + total * factor
            end

            if effect.var then
                member:setLocalVar(effect.var, total * (effect.factor or 1))
            end

            if effect.ability then
                table.insert(bonuses.abilities, effect.ability)
            end

            if effect.recast then
                bonuses.recasts[effect.recast] = -total
            end

            if effect.wideScan then
                bonuses.wideScan = 100 + 50 * total
            end
        end
    end

    for mod, value in pairs(mods) do
        member:addMod(mod, value)
    end

    run.jobBonuses[member:getID()] = { key = key, mods = mods, ranks = ranks }
    member:setRunBonuses(bonuses)
    member:updateHealth()
end

-- What the purchases of a member do now, added up, such as Max HP +20. For the job and the level that they have.
---@param member CBaseEntity
---@param run table
---@return string[]
xi.roguelite.describeJobBonuses = function(member, run)
    local units = {}
    for _, bonus in ipairs(run.bonuses) do
        for name, unit in pairs(bonus.units or {}) do
            units[name] = unit
        end
    end

    local texts = {}
    for name, total in pairs(getTotals(member, run.bonuses)) do
        local effect   = xi.roguelite.jobEffects[name]
        local isNumber = units[name] or total ~= 1 or (effect and effect.mods)
        table.insert(texts, isNumber and string.format('%s %+d%s', name, total, units[name] or '') or name)
    end

    for _, ability in ipairs(run.abilities) do
        if #getEarlyAbilities(member, { ability }) > 0 then
            table.insert(texts, string.format('"%s": known from level %d', ability.name, ability.level))
        end
    end

    for _, skill in ipairs(run.skills) do
        if skill.job == member:getMainJob() and #skill.ranks > 0 then
            table.insert(texts, string.format('%s skill: %s', skill.name, skill.ranks[#skill.ranks]))
        end
    end

    table.sort(texts)

    return texts
end

local numerals = { '', ' II', ' III', ' IV', ' V', ' VI', ' VII', ' VIII', ' IX', ' X' }

-- With the rank of each, such as Defense Bonus II, in the order of the game
---@param member CBaseEntity
---@param run table
---@return string[]
xi.roguelite.describeTraits = function(member, run)
    local ranks = (run.jobBonuses[member:getID()] or {}).ranks or {}
    local known = {}
    for name, trait in pairs(xi.trait) do
        if ranks[trait] then
            local text = string.gsub(string.lower(string.gsub(name, '_', ' ')), '%f[%a]%a', string.upper)
            text       = string.gsub(string.gsub(text, '%f[%a]Hp%f[%A]', 'HP'), '%f[%a][MT]p%f[%A]', string.upper)
            table.insert(known, { trait = trait, text = string.format('%s%s', text, numerals[ranks[trait]] or string.format(' %d', ranks[trait])) })
        end
    end

    table.sort(known, function(a, b)
        return a.trait < b.trait
    end)

    local texts = {}
    for _, entry in ipairs(known) do
        table.insert(texts, entry.text)
    end

    return texts
end

---@param player CBaseEntity
xi.roguelite.printTraits = function(player)
    local run = xi.roguelite.runs[player:getID()]
    for _, member in ipairs(run and xi.roguelite.getMembers(player) or {}) do
        local texts = xi.roguelite.describeTraits(member, run)
        player:printToPlayer(string.format('%s: %s', member:getName(), #texts > 0 and table.concat(texts, ', ') or 'no traits yet'), xi.msg.channel.SYSTEM_3)
    end

    if not run then
        player:printToPlayer('Traits that you bought count during a run.', xi.msg.channel.SYSTEM_3)
    end
end
