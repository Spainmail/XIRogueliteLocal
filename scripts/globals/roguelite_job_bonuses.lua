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
    AZURE_LORE_DURATION       = '[Run]AzureLore',
    BULLY_DURATION            = '[Run]Bully',
    CHAINSPELL_DURATION       = '[Run]Chainspell',
    HUNDRED_FISTS_DURATION    = '[Run]HundredFists',
    IMPETUS_DURATION          = '[Run]Impetus',
    INVINCIBLE_DURATION       = '[Run]Invincible',
    MAJESTY_DURATION          = '[Run]Majesty',
    MANAFONT_DURATION         = '[Run]Manafont',
    MEIKYO_SHISUI_DURATION    = '[Run]MeikyoShisui',
    MIGHTY_STRIKES_DURATION   = '[Run]MightyStrikes',
    MIKAGE_DURATION           = '[Run]Mikage',
    SCARLET_DELIRIUM_DURATION = '[Run]ScarletDelirium',
    SOUL_VOICE_DURATION       = '[Run]SoulVoice',
    TABULA_RASA_DURATION      = '[Run]TabulaRasa',
    TRANCE_DURATION           = '[Run]Trance',

    -- Percent
    ABSORB_SPELLS             = '[Run]AbsorbSpells',
    BLUE_PHYSICAL             = '[Run]BluePhysical',
    MARCH_HASTE               = '[Run]March',
    MONSTER_CORRELATION       = '[Run]Correlation',

    -- Added to what the ability does, or taken off a penalty
    AGGRESSOR_ACCURACY        = '[Run]AggressorAcc',
    AGGRESSOR_EVASION         = '[Run]AggressorEva',
    BALLAD                    = '[Run]Ballad',
    BERSERK_DEFENSE           = '[Run]BerserkDef',
    COMPOSURE_ACCURACY        = '[Run]ComposureAcc',
    DECOY_SHOT_CUMULATIVE     = '[Run]DecoyShotCE',
    DECOY_SHOT_VOLATILE       = '[Run]DecoyShotVE',
    DEFENDER_DEFENSE          = '[Run]DefenderDef',
    DEFENDER_ENMITY           = '[Run]DefenderEnmity',
    DESPOIL                   = '[Run]Despoil',       -- Weakens enemies that have nothing to take too
    DIABOLIC_EYE_HP           = '[Run]DiabolicEyeHP',
    DOUBLE_SHOT_RATE          = '[Run]DoubleShot',
    EAGLE_EYE_SHOT_DAMAGE     = '[Run]EagleEyeShot',
    FLASHY_SHOT_RANK          = '[Run]FlashyShot',
    HASSO_ACCURACY            = '[Run]HassoAcc',
    HASSO_STR                 = '[Run]HassoSTR',
    ISSEKIGAN                 = '[Run]Issekigan',
    LAST_RESORT_ATTACK        = '[Run]LastResortAtt',
    LAST_RESORT_DEFENSE       = '[Run]LastResortDef',
    MUG_GIL                   = '[Run]MugGil',
    RAMPART_INTERRUPTION      = '[Run]RampartSpells',
    SEIGAN_DEFENSE            = '[Run]SeiganDef',
    SHARPSHOT_CRITICAL_HIT    = '[Run]SharpshotCrit',
    SHARPSHOT_ENMITY          = '[Run]SharpshotEnmity',
    STEP_FINISHING_MOVES      = '[Run]StepMoves',
    YONIN_ENMITY              = '[Run]YoninEnmity',
    TOMAHAWK                  = '[Run]Tomahawk',      -- Needs no Throwing Tomahawk
}

local bonusVar = xi.roguelite.jobBonusVar

-- What an entry of data/roguelite/jobs does, by its name there. The total of all bought entries is multiplied by the factor.
-- trait is what the client lists, and what turns on the parts of the server that ask for the trait.
-- ability is a new ability, and recast is the ability that is ready sooner.
-- petMods are modifiers of the pet, and spell is one that is learned.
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

    -- Traits of the later jobs
    ['Vermin Killer']                                 = { trait = xi.trait.VERMIN_KILLER, mods = { [xi.mod.VERMIN_KILLER] = 1 } },
    ['Bird Killer']                                   = { trait = xi.trait.BIRD_KILLER, mods = { [xi.mod.BIRD_KILLER] = 1 } },
    ['Beast Killer']                                  = { trait = xi.trait.BEAST_KILLER, mods = { [xi.mod.BEAST_KILLER] = 1 } },
    ['Lizard Killer']                                 = { trait = xi.trait.LIZARD_KILLER, mods = { [xi.mod.LIZARD_KILLER] = 1 } },
    ['Plantoid Killer']                               = { trait = xi.trait.PLANTOID_KILLER, mods = { [xi.mod.PLANTOID_KILLER] = 1 } },
    ['Aquan Killer']                                  = { trait = xi.trait.AQUAN_KILLER, mods = { [xi.mod.AQUAN_KILLER] = 1 } },
    ['Amorph Killer']                                 = { trait = xi.trait.AMORPH_KILLER, mods = { [xi.mod.AMORPH_KILLER] = 1 } },
    ['Undead Killer']                                 = { trait = xi.trait.UNDEAD_KILLER, mods = { [xi.mod.UNDEAD_KILLER] = 1 } },
    ['Arcana Killer']                                 = { trait = xi.trait.ARCANA_KILLER, mods = { [xi.mod.ARCANA_KILLER] = 1 } },
    ['Dragon Killer']                                 = { trait = xi.trait.DRAGON_KILLER, mods = { [xi.mod.DRAGON_KILLER] = 1 } },
    ['Blood Boon']                                    = { trait = xi.trait.BLOOD_BOON, mods = { [xi.mod.BLOOD_BOON] = 1 } },
    ['CHR']                                           = { mods = { [xi.mod.CHR] = 1 } },
    ['Conserve TP']                                   = { trait = xi.trait.CONSERVE_TP, mods = { [xi.mod.CONSERVE_TP] = 1 } },
    ['Critical hit damage taken']                     = { trait = xi.trait.CRITICAL_DEFENSE_BONUS, mods = { [xi.mod.CRIT_DEF_BONUS] = -1 } },
    ['Daken: chance to throw a shuriken']             = { trait = xi.trait.DAKEN, mods = { [xi.mod.DAKEN] = 1 } },
    ['Damage from blocked hits']                      = { trait = xi.trait.SHIELD_DEFENSE_BONUS, mods = { [xi.mod.SHIELD_DEF_BONUS] = -1 } },
    ['HP received from Cure']                         = { mods = { [xi.mod.CURE_POTENCY_RCVD] = 1 } },
    ['Ikishoten: TP from a Zanshin hit']              = { trait = xi.trait.IKISHOTEN, merits = { [xi.merit.IKISHOTEN] = 1 } },
    ['Overwhelm: weapon skill damage from the front'] = { trait = xi.trait.OVERWHELM, merits = { [xi.merit.OVERWHELM] = 0.2 } },
    ['Physical damage taken']                         = { mods = { [xi.mod.DMGPHYS] = 100 } },
    ['Ranged Accuracy']                               = { trait = xi.trait.ACCURACY_BONUS, mods = { [xi.mod.RACC] = 1 } },
    ['Ranged Attack']                                 = { trait = xi.trait.ATTACK_BONUS, mods = { [xi.mod.RATT] = 1 } },
    ['Recycle']                                       = { trait = xi.trait.RECYCLE, mods = { [xi.mod.RECYCLE] = 1 } },
    ['Shield block rate']                             = { mods = { [xi.mod.PALISADE_BLOCK_BONUS] = 1 } },
    ['Shield Mastery: TP from a block']               = { trait = xi.trait.SHIELD_MASTERY, mods = { [xi.mod.SHIELD_MASTERY_TP] = 1 } },
    ['Store TP']                                      = { trait = xi.trait.STORE_TP, mods = { [xi.mod.STORETP] = 1 } },
    ['Tandem Blow: Subtle Blow']                      = { trait = xi.trait.TANDEM_BLOW, mods = { [xi.mod.TANDEM_BLOW_POWER] = 1 } },
    ['Tandem Strike: accuracy']                       = { trait = xi.trait.TANDEM_STRIKE, mods = { [xi.mod.TANDEM_STRIKE_POWER] = 1 } },
    ['TP gained when parrying (Tactical Parry)']      = { trait = xi.trait.TACTICAL_PARRY, mods = { [xi.mod.TACTICAL_PARRY] = 1 } },
    ['Weapon skill damage']                           = { trait = xi.trait.WEAPONSKILL_DAMAGE_BOOST, mods = { [xi.mod.ALL_WSDMG_ALL_HITS] = 1 } },
    ['Zanshin']                                       = { trait = xi.trait.ZANSHIN, mods = { [xi.mod.ZANSHIN] = 1 } },

    -- Pets
    ['Pet: accuracy']                            = { petMods = { [xi.mod.ACC] = 1 } },
    ['Pet: attack']                              = { petMods = { [xi.mod.ATT] = 1 } },
    ['Pet: damage taken']                        = { petMods = { [xi.mod.DMG] = 100 } },
    ['Pet: max HP']                              = { petMods = { [xi.mod.HPP] = 1 } },
    ['Pet: Double Attack']                       = { petMods = { [xi.mod.DOUBLE_ATTACK] = 1 } },
    ['Pet: Magic Attack']                        = { petMods = { [xi.mod.MATT] = 1 } },
    ['Automaton: accuracy']                      = { petMods = { [xi.mod.ACC] = 1 } },
    ['Automaton: attack']                        = { petMods = { [xi.mod.ATT] = 1 } },
    ['Automaton: damage taken']                  = { petMods = { [xi.mod.DMG] = 100 } },
    ['Automaton: max HP']                        = { petMods = { [xi.mod.HPP] = 1 } },
    ['Automaton: Double Attack']                 = { petMods = { [xi.mod.DOUBLE_ATTACK] = 1 } },
    ['Automaton: Magic Attack']                  = { petMods = { [xi.mod.MATT] = 1 } },
    ['Automaton: Magic Accuracy']                = { petMods = { [xi.mod.MACC] = 1 } },
    ['Avatars: accuracy']                        = { petMods = { [xi.mod.ACC] = 1 } },
    ['Avatars: attack']                          = { petMods = { [xi.mod.ATT] = 1 } },
    ['Avatars: damage taken']                    = { petMods = { [xi.mod.DMG] = 100 } },
    ['Avatars: max HP']                          = { petMods = { [xi.mod.HPP] = 1 } },
    ['Avatars: Double Attack']                   = { petMods = { [xi.mod.DOUBLE_ATTACK] = 1 } },
    ['Avatars: Magic Attack']                    = { petMods = { [xi.mod.MATT] = 1 } },
    ['Avatars: Magic Accuracy']                  = { petMods = { [xi.mod.MACC] = 1 } },
    ['Wyvern: accuracy']                         = { petMods = { [xi.mod.ACC] = 1 } },
    ['Wyvern: attack']                           = { petMods = { [xi.mod.ATT] = 1 } },
    ['Wyvern: damage taken']                     = { petMods = { [xi.mod.DMG] = 100 } },
    ['Wyvern: max HP']                           = { petMods = { [xi.mod.HPP] = 1 } },
    ['Avatars: MP cost per tick']                = { mods = { [xi.mod.PERPETUATION_REDUCTION] = -1 } },
    ['"Avatar\'s Favor": effect']                = { mods = { [xi.mod.AVATARS_FAVOR_ENHANCE] = 1 } },
    ['Blood Pacts: damage']                      = { petMods = { [xi.mod.BP_DAMAGE] = 1 } },
    ['Blood Pacts: recast']                      = { mods = { [xi.mod.BP_DELAY] = -1 } },
    ['Burden before overload']                   = { mods = { [xi.mod.OVERLOAD_THRESH] = 1 } },
    ['Burden wears off faster']                  = { mods = { [xi.mod.BURDEN_DECAY] = 1 } },
    ['"Charm": chance']                          = { mods = { [xi.mod.CHARM_CHANCE] = 1 } },
    ['"Elemental Siphon": MP']                   = { mods = { [xi.mod.ENHANCES_ELEMENTAL_SIPHON] = 1 } },
    ['"Killer Instinct": duration']              = { merits = { [xi.merit.KILLER_INSTINCT] = 1 } },
    ['New avatar: Cait Sith']                    = { spell = xi.magic.spell.CAIT_SITH },
    ['New avatar: Siren']                        = { spell = xi.magic.spell.SIREN },
    ['"Overdrive": duration']                    = { mods = { [xi.mod.OVERDRIVE_BONUS_DURATION] = 1 } },
    ['"Repair": HP restored']                    = { merits = { [xi.merit.REPAIR_EFFECT] = 1 } },
    ['"Reward": HP restored']                    = { mods = { [xi.mod.REWARD_HP_BONUS] = 1 } },
    ['"Sic" and "Ready": recast']                = { merits = { [xi.merit.SIC_RECAST] = -1 } },
    ['"Spur": Store TP']                         = { mods = { [xi.mod.ENHANCES_SPUR] = 1 } },
    ['Summoning magic casting time']             = { merits = { [xi.merit.SUMMONING_MAGIC_CAST_TIME] = -1 } },
    ['Wyvern: breath accuracy']                  = { mods = { [xi.mod.WYVERN_BREATH_MACC] = 1 } },
    ['Wyvern: breath damage']                    = { mods = { [xi.mod.UNCAPPED_WYVERN_BREATH] = 1 } },

    -- Songs, spells and ninjutsu
    ['"Absorb" spells: amount']                  = { var = bonusVar.ABSORB_SPELLS },
    ['Arts: casting time']                       = { mods = { [xi.mod.GRIMOIRE_SPELLCASTING] = 1 } },
    ['Arts: magic skill']                        = { mods = { [xi.mod.LIGHT_ARTS_SKILL] = 1, [xi.mod.DARK_ARTS_SKILL] = 1 } },
    ['"Ballad"']                                 = { var = bonusVar.BALLAD },
    ['Blue magic points']                        = { trait = xi.trait.ASSIMILATION, merits = { [xi.merit.ASSIMILATION] = 1 } },
    ['Blue magic recast']                        = { mods = { [xi.mod.BLUE_MAGIC_RECAST] = 1 } },
    ['Dark magic casting time']                  = { mods = { [xi.mod.DARK_MAGIC_CAST] = 1 } },
    ['Dark magic duration']                      = { mods = { [xi.mod.DARK_MAGIC_DURATION] = 1 } },
    ['Elemental ninjutsu: Magic Attack']         = { mods = { [xi.mod.NIN_NUKE_BONUS_GEAR] = 1 } },
    ['Helix spells: damage']                     = { mods = { [xi.mod.HELIX_EFFECT] = 1 } },
    ['Helix spells: duration']                   = { mods = { [xi.mod.HELIX_DURATION] = 1 } },
    ['"Lullaby": recast']                        = { merits = { [xi.merit.LULLABY_RECAST] = -1 } },
    ['"Madrigal": accuracy']                     = { merits = { [xi.merit.MADRIGAL_EFFECT] = 1 } },
    ['"Magic Finale": recast']                   = { merits = { [xi.merit.FINALE_RECAST] = -1 } },
    ['"March": haste']                           = { var = bonusVar.MARCH_HASTE },
    ['"Minne": defense']                         = { merits = { [xi.merit.MINNE_EFFECT] = 1 } },
    ['"Minuet": attack']                         = { merits = { [xi.merit.MINUET_EFFECT] = 1 } },
    ['Monster Correlation']                      = { var = bonusVar.MONSTER_CORRELATION },
    ['Ninjutsu accuracy']                        = { mods = { [xi.mod.NINJUTSU] = 1 } },
    ['Physical blue magic: power']               = { var = bonusVar.BLUE_PHYSICAL },
    ['"Regen" (spell)']                          = { mods = { [xi.mod.REGEN_BONUS] = 1 } },
    ['"Reprisal" (spell): damage dealt back']    = { mods = { [xi.mod.REPRISAL_SPIKES_BONUS] = 1 } },
    ['Songs: casting time']                      = { mods = { [xi.mod.SONG_SPELLCASTING_TIME] = -1 } },
    ['Songs: duration']                          = { mods = { [xi.mod.SONG_DURATION_BONUS] = 1 } },
    ['Songs: effect']                            = { mods = { [xi.mod.ALL_SONGS_EFFECT] = 1 } },
    ['Songs: recast']                            = { mods = { [xi.mod.SONG_RECAST_DELAY] = -1 } },
    ['Songs: songs on each party member']        = { mods = { [xi.mod.MAXIMUM_SONGS_BONUS] = 1 } },
    ['Storm spells: stat bonus']                 = { trait = xi.trait.STORMSURGE, mods = { [xi.mod.STORMSURGE_EFFECT] = 1 } },
    ['Traits from set spells: steps higher']     = { mods = { [xi.mod.BLUE_JOB_TRAIT_BONUS] = 1 } },
    ['"Utsusemi": shadows']                      = { mods = { [xi.mod.UTSUSEMI_BONUS] = 1 } },

    -- Abilities of the later jobs, and what changes them
    ['"Angon": duration']                           = { merits = { [xi.merit.ANGON] = 1 } },
    ['"Azure Lore": duration']                      = { var = bonusVar.AZURE_LORE_DURATION },
    ['"Blade Bash": Plague duration']               = { merits = { [xi.merit.BLADE_BASH] = 1 } },
    ['"Blood Weapon": duration']                    = { mods = { [xi.mod.ENHANCES_BLOOD_WEAPON] = 1 } },
    ['"Bust": duration']                            = { merits = { [xi.merit.BUST_DURATION] = -1 } },
    ['"Chain Affinity": TP bonus']                  = { trait = xi.trait.ENCHAINMENT, merits = { [xi.merit.ENCHAINMENT] = 1 } },
    ['"Chivalry": TP that becomes MP']              = { mods = { [xi.mod.ENHANCES_CHIVALRY] = 1 } },
    ['"Convergence": spell damage']                 = { merits = { [xi.merit.CONVERGENCE] = 1 } },
    ['"Cover": damage that becomes MP']             = { mods = { [xi.mod.COVER_TO_MP] = 1 } },
    ['"Cover": duration']                           = { mods = { [xi.mod.COVER_DURATION] = 1 } },
    ['"Diabolic Eye": max HP penalty']              = { var = bonusVar.DIABOLIC_EYE_HP, factor = -1 },
    ['"Futae": damage']                             = { mods = { [xi.mod.ENHANCES_FUTAE] = 1 } },
    ['"Hasso": accuracy']                           = { var = bonusVar.HASSO_ACCURACY },
    ['"Hasso": STR']                                = { var = bonusVar.HASSO_STR },
    ['"Haste Samba": haste']                        = { merits = { [xi.merit.HASTE_SAMBA_EFFECT] = 100 } },
    ['"Innin": skillchain and magic burst damage']  = { merits = { [xi.merit.INNIN_EFFECT] = 1 } },
    ['"Invincible": duration']                      = { var = bonusVar.INVINCIBLE_DURATION },
    ['"Issekigan": parry rate']                     = { var = bonusVar.ISSEKIGAN },
    ['Jumps: attack']                               = { mods = { [xi.mod.JUMP_ATT_BONUS] = 1 } },
    ['Jumps: TP gained']                            = { mods = { [xi.mod.JUMP_TP_BONUS] = 1 } },
    ['"Last Resort": attack']                       = { var = bonusVar.LAST_RESORT_ATTACK },
    ['"Last Resort": defense penalty']              = { var = bonusVar.LAST_RESORT_DEFENSE, factor = -1 },
    ['"Last Resort": two-handed attack speed']      = { trait = xi.trait.DESPERATE_BLOWS, mods = { [xi.mod.DESPERATE_BLOWS] = 100 } },
    ['"Majesty": duration']                         = { var = bonusVar.MAJESTY_DURATION },
    ['"Meditate": duration']                        = { mods = { [xi.mod.MEDITATE_DURATION] = 1 } },
    ['"Meikyo Shisui": duration']                   = { var = bonusVar.MEIKYO_SHISUI_DURATION },
    ['"Mikage": duration']                          = { var = bonusVar.MIKAGE_DURATION },
    ['"Modus Veritas": helix duration']             = { merits = { [xi.merit.MODUS_VERITAS_DURATION] = 0.2 } },
    ['"Nether Void": power']                        = { mods = { [xi.mod.ENHANCES_NETHER_VOID] = 1 } },
    ['"No Foot Rise": finishing moves']             = { merits = { [xi.merit.NO_FOOT_RISE] = 1 } },
    ['"Phantom Roll": chance of the job bonus']     = { mods = { [xi.mod.JOB_BONUS_CHANCE] = 1 } },
    ['"Phantom Roll": duration']                    = { mods = { [xi.mod.PHANTOM_DURATION] = 1 } },
    ['"Phantom Roll": recast']                      = { mods = { [xi.mod.PHANTOM_RECAST] = -1 } },
    ['"Quick Draw": damage']                        = { mods = { [xi.mod.QUICK_DRAW_DMG] = 1 } },
    ['"Quick Draw": damage in percent']             = { mods = { [xi.mod.QUICK_DRAW_DMG_PERCENT] = 1 } },
    ['"Quick Draw": Magic Accuracy']                = { mods = { [xi.mod.QUICK_DRAW_MACC] = 1 } },
    ['"Quick Draw": recast']                        = { mods = { [xi.mod.QUICK_DRAW_RECAST] = -1 } },
    ['"Rampart": duration']                         = { mods = { [xi.mod.RAMPART_DURATION] = 1 } },
    [ [["Rampart": party's spell interruption rate]] ] = { var = bonusVar.RAMPART_INTERRUPTION, factor = -1 },
    ['"Random Deal": chance of success']            = { trait = xi.trait.LOADED_DECK, merits = { [xi.merit.LOADED_DECK] = 1 } },
    ['Sambas: duration']                            = { mods = { [xi.mod.SAMBA_DURATION] = 1 } },
    ['"Sange": accuracy']                           = { merits = { [xi.merit.SANGE] = 1 / 25 } },
    ['"Scarlet Delirium": duration']                = { var = bonusVar.SCARLET_DELIRIUM_DURATION },
    ['"Seigan": defense']                           = { var = bonusVar.SEIGAN_DEFENSE },
    ['"Sengikori": damage bonus']                   = { mods = { [xi.mod.SENGIKORI_BONUS] = 1 } },
    ['"Sentinel": enmity lost when hit']            = { trait = xi.trait.GUARDIAN, merits = { [xi.merit.GUARDIAN] = -1 } },
    ['"Shield Bash": damage']                       = { mods = { [xi.mod.SHIELD_BASH] = 1 } },
    ['"Shikikoyo": TP given']                       = { merits = { [xi.merit.SHIKIKOYO] = 1 } },
    ['"Soul Voice": duration']                      = { var = bonusVar.SOUL_VOICE_DURATION },
    ['"Souleater": damage']                         = { mods = { [xi.mod.SOULEATER_EFFECT_II] = 1 } },
    ['"Souleater": HP spent']                       = { trait = xi.trait.STALWART_SOUL, mods = { [xi.mod.STALWART_SOUL] = -1 } },
    ['Steps: accuracy']                             = { mods = { [xi.mod.STEP_ACCURACY] = 1 } },
    ['Steps: finishing moves']                      = { var = bonusVar.STEP_FINISHING_MOVES },
    ['Steps: TP cost']                              = { mods = { [xi.mod.STEP_TP_CONSUMED] = 1 } },
    ['Stratagems: recharge time']                   = { mods = { [xi.mod.STRATAGEM_RECAST] = -1 } },
    ['"Sublimation": MP stored per tick']           = { mods = { [xi.mod.SUBLIMATION_BONUS] = 1 } },
    ['"Sublimation": stored MP limit']              = { merits = { [xi.merit.MAX_SUBLIMATION] = 0.1 } },
    ['"Tabula Rasa": duration']                     = { var = bonusVar.TABULA_RASA_DURATION },
    ['"Third Eye": counter rate']                   = { mods = { [xi.mod.THIRD_EYE_COUNTER_RATE] = 1 } },
    ['"Trance": duration']                          = { var = bonusVar.TRANCE_DURATION },
    ['Waltzes: HP restored']                        = { mods = { [xi.mod.WALTZ_POTENCY] = 1 } },
    ['Waltzes: recast']                             = { mods = { [xi.mod.WALTZ_DELAY] = 1 } },
    ['Waltzes: TP cost']                            = { mods = { [xi.mod.WALTZ_COST] = -0.1 } },
    ['"Weapon Bash": damage']                       = { mods = { [xi.mod.WEAPON_BASH] = 1 } },
    ['"Yonin": enmity']                          = { var = bonusVar.YONIN_ENMITY },

    -- New abilities of the later jobs
    ['Altruism']                                 = { ability = xi.jobAbility.ALTRUISM, merits = { [xi.merit.ALTRUISM] = 5 } },
    ['Angon']                                    = { ability = xi.jobAbility.ANGON, merits = { [xi.merit.ANGON] = 15 } },
    ['Apogee']                                   = { ability = xi.jobAbility.APOGEE },
    ['Astral Conduit']                           = { ability = xi.jobAbility.ASTRAL_CONDUIT },
    ['Bestial Loyalty']                          = { ability = xi.jobAbility.BESTIAL_LOYALTY },
    ['Blade Bash']                               = { ability = xi.jobAbility.BLADE_BASH, merits = { [xi.merit.BLADE_BASH] = 15 } },
    ['Chivalry']                                 = { ability = xi.jobAbility.CHIVALRY, merits = { [xi.merit.CHIVALRY] = 5 } },
    ['Clarion Call']                             = { ability = xi.jobAbility.CLARION_CALL },
    ['Consume Mana']                             = { ability = xi.jobAbility.CONSUME_MANA },
    ['Contradance']                              = { ability = xi.jobAbility.CONTRADANCE },
    ['Convergence']                              = { ability = xi.jobAbility.CONVERGENCE, merits = { [xi.merit.CONVERGENCE] = 5 } },
    ['Cutting Cards']                            = { ability = xi.jobAbility.CUTTING_CARDS },
    ['Dark Seal']                                = { ability = xi.jobAbility.DARK_SEAL, merits = { [xi.merit.DARK_SEAL] = 10 } },
    ['Deep Breathing']                           = { ability = xi.jobAbility.DEEP_BREATHING, merits = { [xi.merit.DEEP_BREATHING] = 1 } },
    ['Deus Ex Automata']                         = { ability = xi.jobAbility.DEUS_EX_AUTOMATA },
    ['Diabolic Eye']                             = { ability = xi.jobAbility.DIABOLIC_EYE, merits = { [xi.merit.DIABOLIC_EYE] = 1 } },
    ['Diffusion']                                = { ability = xi.jobAbility.DIFFUSION, merits = { [xi.merit.DIFFUSION] = 5 } },
    ['Divine Emblem']                            = { ability = xi.jobAbility.DIVINE_EMBLEM },
    ['Dragon Breaker']                           = { ability = xi.jobAbility.DRAGON_BREAKER },
    ['Efflux']                                   = { ability = xi.jobAbility.EFFLUX },
    ['Enlightenment']                            = { ability = xi.jobAbility.ENLIGHTENMENT, merits = { [xi.merit.ENLIGHTENMENT] = 5 } },
    ['Fan Dance']                                = { ability = xi.jobAbility.FAN_DANCE, merits = { [xi.merit.FAN_DANCE] = 5 } },
    ['Fealty']                                   = { ability = xi.jobAbility.FEALTY, merits = { [xi.merit.FEALTY] = 5 } },
    ['Feral Howl']                               = { ability = xi.jobAbility.FERAL_HOWL, merits = { [xi.merit.FERAL_HOWL] = 5 } },
    ['Fly High']                                 = { ability = xi.jobAbility.FLY_HIGH },
    ['Focalization']                             = { ability = xi.jobAbility.FOCALIZATION, merits = { [xi.merit.FOCALIZATION] = 5 } },
    ['Fold']                                     = { ability = xi.jobAbility.FOLD, merits = { [xi.merit.FOLD] = 10 } },
    ['Futae']                                    = { ability = xi.jobAbility.FUTAE },
    ['Grand Pas']                                = { ability = xi.jobAbility.GRAND_PAS },
    ['Hagakure']                                 = { ability = xi.jobAbility.HAGAKURE },
    ['Heady Artifice']                           = { ability = xi.jobAbility.HEADY_ARTIFICE },
    ['Immanence']                                = { ability = xi.jobAbility.IMMANENCE },
    ['Intervene']                                = { ability = xi.jobAbility.INTERVENE },
    ['Issekigan']                                = { ability = xi.jobAbility.ISSEKIGAN },
    ['Killer Instinct']                          = { ability = xi.jobAbility.KILLER_INSTINCT, merits = { [xi.merit.KILLER_INSTINCT] = 10 } },
    ['Konzen-ittai']                             = { ability = xi.jobAbility.KONZEN_ITTAI },
    ['Maintenance']                              = { ability = xi.jobAbility.MAINTENANCE },
    ['Majesty']                                  = { ability = xi.jobAbility.MAJESTY },
    ['Mana Cede']                                = { ability = xi.jobAbility.MANA_CEDE },
    ['Marcato']                                  = { ability = xi.jobAbility.MARCATO },
    ['Mikage']                                   = { ability = xi.jobAbility.MIKAGE },
    ['Nether Void']                              = { ability = xi.jobAbility.NETHER_VOID },
    ['Nightingale']                              = { ability = xi.jobAbility.NIGHTINGALE, merits = { [xi.merit.NIGHTINGALE] = 25 } },
    ['No Foot Rise']                             = { ability = xi.jobAbility.NO_FOOT_RISE, merits = { [xi.merit.NO_FOOT_RISE] = 1 } },
    ['Palisade']                                 = { ability = xi.jobAbility.PALISADE },
    ['Perpetuance']                              = { ability = xi.jobAbility.PERPETUANCE },
    ['Presto']                                   = { ability = xi.jobAbility.PRESTO },
    ['Role Reversal']                            = { ability = xi.jobAbility.ROLE_REVERSAL, merits = { [xi.merit.ROLE_REVERSAL] = 5 } },
    ['Run Wild']                                 = { ability = xi.jobAbility.RUN_WILD },
    ['Saber Dance']                              = { ability = xi.jobAbility.SABER_DANCE, merits = { [xi.merit.SABER_DANCE] = 5 } },
    ['Sange']                                    = { ability = xi.jobAbility.SANGE, merits = { [xi.merit.SANGE] = 1 } },
    ['Scarlet Delirium']                         = { ability = xi.jobAbility.SCARLET_DELIRIUM },
    ['Sengikori']                                = { ability = xi.jobAbility.SENGIKORI },
    ['Shikikoyo']                                = { ability = xi.jobAbility.SHIKIKOYO, merits = { [xi.merit.SHIKIKOYO] = 12 } },
    ['Snake Eye']                                = { ability = xi.jobAbility.SNAKE_EYE, merits = { [xi.merit.SNAKE_EYE] = 10 } },
    ['Soul Enslavement']                         = { ability = xi.jobAbility.SOUL_ENSLAVEMENT },
    ['Soul Jump']                                = { ability = xi.jobAbility.SOUL_JUMP },
    ['Spirit Jump']                              = { ability = xi.jobAbility.SPIRIT_JUMP },
    ['Spur']                                     = { ability = xi.jobAbility.SPUR },
    ['Tactical Switch']                          = { ability = xi.jobAbility.TACTICAL_SWITCH },
    ['Triple Shot']                              = { ability = xi.jobAbility.TRIPLE_SHOT },
    ['Troubadour']                               = { ability = xi.jobAbility.TROUBADOUR, merits = { [xi.merit.TROUBADOUR] = 25 } },
    ['Unbridled Wisdom']                         = { ability = xi.jobAbility.UNBRIDLED_WISDOM },
    ['Unleash']                                  = { ability = xi.jobAbility.UNLEASH },
    ['Ventriloquy']                              = { ability = xi.jobAbility.VENTRILOQUY, merits = { [xi.merit.VENTRILOQUY] = 5 } },
    ['Yaegasumi']                                = { ability = xi.jobAbility.YAEGASUMI },

    -- Shorter recasts of the later jobs
    ['"Activate": recast']                       = { recast = xi.jobAbility.ACTIVATE },
    ['"Apogee": recast']                         = { recast = xi.jobAbility.APOGEE },
    ['"Bestial Loyalty": recast']                = { recast = xi.jobAbility.BESTIAL_LOYALTY },
    ['"Burst Affinity": recast']                 = { recast = xi.jobAbility.BURST_AFFINITY },
    ['"Call Beast": recast']                     = { recast = xi.jobAbility.CALL_BEAST },
    ['"Call Wyvern": recast']                    = { recast = xi.jobAbility.CALL_WYVERN },
    ['"Chain Affinity": recast']                 = { recast = xi.jobAbility.CHAIN_AFFINITY },
    ['"Contradance": recast']                    = { recast = xi.jobAbility.CONTRADANCE },
    ['"Dark Seal": recast']                      = { recast = xi.jobAbility.DARK_SEAL },
    ['"Deep Breathing": recast']                 = { recast = xi.jobAbility.DEEP_BREATHING },
    ['"Deus Ex Automata": recast']               = { recast = xi.jobAbility.DEUS_EX_AUTOMATA },
    ['"Diffusion": recast']                      = { recast = xi.jobAbility.DIFFUSION },
    ['"Dragon Breaker": recast']                 = { recast = xi.jobAbility.DRAGON_BREAKER },
    ['"Efflux": recast']                         = { recast = xi.jobAbility.EFFLUX },
    ['"Elemental Siphon": recast']               = { recast = xi.jobAbility.ELEMENTAL_SIPHON },
    ['"Enlightenment": recast']                  = { recast = xi.jobAbility.ENLIGHTENMENT },
    ['"Fan Dance": recast']                      = { recast = xi.jobAbility.FAN_DANCE },
    ['"Feral Howl": recast']                     = { recast = xi.jobAbility.FERAL_HOWL },
    ['"Fold": recast']                           = { recast = xi.jobAbility.FOLD },
    ['"Futae": recast']                          = { recast = xi.jobAbility.FUTAE },
    ['"Hagakure": recast']                       = { recast = xi.jobAbility.HAGAKURE },
    ['"High Jump": recast']                      = { recast = xi.jobAbility.HIGH_JUMP },
    ['"Jump": recast']                           = { recast = xi.jobAbility.JUMP },
    ['"Maintenance": recast']                    = { recast = xi.jobAbility.MAINTENANCE },
    ['"Mana Cede": recast']                      = { recast = xi.jobAbility.MANA_CEDE },
    ['"Marcato": recast']                        = { recast = xi.jobAbility.MARCATO },
    ['"Meditate": recast']                       = { recast = xi.jobAbility.MEDITATE },
    ['"Nightingale": recast']                    = { recast = xi.jobAbility.NIGHTINGALE },
    ['"Palisade": recast']                       = { recast = xi.jobAbility.PALISADE },
    ['"Random Deal": recast']                    = { recast = xi.jobAbility.RANDOM_DEAL },
    ['"Repair": recast']                         = { recast = xi.jobAbility.REPAIR },
    ['"Reward": recast']                         = { recast = xi.jobAbility.REWARD },
    ['"Role Reversal": recast']                  = { recast = xi.jobAbility.ROLE_REVERSAL },
    ['"Saber Dance": recast']                    = { recast = xi.jobAbility.SABER_DANCE },
    ['"Sange": recast']                          = { recast = xi.jobAbility.SANGE },
    ['"Sekkanoki": recast']                      = { recast = xi.jobAbility.SEKKANOKI },
    ['"Sentinel": recast']                       = { recast = xi.jobAbility.SENTINEL },
    ['"Shield Bash": recast']                    = { recast = xi.jobAbility.SHIELD_BASH },
    ['"Snake Eye": recast']                      = { recast = xi.jobAbility.SNAKE_EYE },
    ['"Snarl": recast']                          = { recast = xi.jobAbility.SNARL },
    ['"Soul Jump": recast']                      = { recast = xi.jobAbility.SOUL_JUMP },
    ['"Souleater": recast']                      = { recast = xi.jobAbility.SOULEATER },
    ['"Spirit Link": recast']                    = { recast = xi.jobAbility.SPIRIT_LINK },
    ['"Super Jump": recast']                     = { recast = xi.jobAbility.SUPER_JUMP },
    ['"Tactical Switch": recast']                = { recast = xi.jobAbility.TACTICAL_SWITCH },
    ['"Third Eye": recast']                      = { recast = xi.jobAbility.THIRD_EYE },
    ['"Triple Shot": recast']                    = { recast = xi.jobAbility.TRIPLE_SHOT },
    ['"Troubadour": recast']                     = { recast = xi.jobAbility.TROUBADOUR },
    ['"Weapon Bash": recast']                    = { recast = xi.jobAbility.WEAPON_BASH },
}

-- The launcher sells these pairs as one
local abilityPairs =
{
    ['Accomplice and Collaborator']     = { xi.jobAbility.ACCOMPLICE, xi.jobAbility.COLLABORATOR },
    ['Afflatus Solace and Misery']      = { xi.jobAbility.AFFLATUS_SOLACE, xi.jobAbility.AFFLATUS_MISERY },
    ['Accession and Manifestation']     = { xi.jobAbility.ACCESSION, xi.jobAbility.MANIFESTATION },
    ['Celerity and Alacrity']           = { xi.jobAbility.CELERITY, xi.jobAbility.ALACRITY },
    ['Rapture and Ebullience']          = { xi.jobAbility.RAPTURE, xi.jobAbility.EBULLIENCE },
    ['Sic and Ready']                   = { xi.jobAbility.SIC, xi.jobAbility.READY },
    ['Yonin and Innin']                 = { xi.jobAbility.YONIN, xi.jobAbility.INNIN },
    -- The menus of the game client have entries of their own, such as Sambas
    ['Building Flourish']               = { xi.jobAbility.FLOURISHES_II, xi.jobAbility.BUILDING_FLOURISH },
    ['Curing Waltz']                    = { xi.jobAbility.WALTZES, xi.jobAbility.CURING_WALTZ },
    ['Drain Samba']                     = { xi.jobAbility.SAMBAS, xi.jobAbility.DRAIN_SAMBA },
    ['Haste Samba']                     = { xi.jobAbility.SAMBAS, xi.jobAbility.HASTE_SAMBA },
    ['Light Arts and Dark Arts']        = { xi.jobAbility.LIGHT_ARTS, xi.jobAbility.DARK_ARTS },
    ['Phantom Roll and Double-Up']      = { xi.jobAbility.PHANTOM_ROLL, xi.jobAbility.DOUBLE_UP, xi.jobAbility.CORSAIRS_ROLL },
    ['Quick Draw']                      =
    {
        xi.jobAbility.QUICK_DRAW,
        xi.jobAbility.FIRE_SHOT,
        xi.jobAbility.ICE_SHOT,
        xi.jobAbility.WIND_SHOT,
        xi.jobAbility.EARTH_SHOT,
        xi.jobAbility.THUNDER_SHOT,
        xi.jobAbility.WATER_SHOT,
        xi.jobAbility.LIGHT_SHOT,
        xi.jobAbility.DARK_SHOT,
    },
    ['Quickstep and Animated Flourish'] = { xi.jobAbility.STEPS, xi.jobAbility.QUICKSTEP, xi.jobAbility.FLOURISHES_I, xi.jobAbility.ANIMATED_FLOURISH },
    ['Spectral Jig']                    = { xi.jobAbility.JIGS, xi.jobAbility.SPECTRAL_JIG },
}

local skillByName =
{
    ['Archery']           = xi.skill.ARCHERY,
    ['Axe']               = xi.skill.AXE,
    ['Blue Magic']        = xi.skill.BLUE_MAGIC,
    ['Club']              = xi.skill.CLUB,
    ['Dagger']            = xi.skill.DAGGER,
    ['Dark Magic']        = xi.skill.DARK_MAGIC,
    ['Divine Magic']      = xi.skill.DIVINE_MAGIC,
    ['Elemental Magic']   = xi.skill.ELEMENTAL_MAGIC,
    ['Enfeebling Magic']  = xi.skill.ENFEEBLING_MAGIC,
    ['Enhancing Magic']   = xi.skill.ENHANCING_MAGIC,
    ['Evasion']           = xi.skill.EVASION,
    ['Great Axe']         = xi.skill.GREAT_AXE,
    ['Great Katana']      = xi.skill.GREAT_KATANA,
    ['Great Sword']       = xi.skill.GREAT_SWORD,
    ['Guarding']          = xi.skill.GUARD,
    ['Hand-to-Hand']      = xi.skill.HAND_TO_HAND,
    ['Healing Magic']     = xi.skill.HEALING_MAGIC,
    ['Katana']            = xi.skill.KATANA,
    ['Marksmanship']      = xi.skill.MARKSMANSHIP,
    ['Ninjutsu']          = xi.skill.NINJUTSU,
    ['Parrying']          = xi.skill.PARRY,
    ['Polearm']           = xi.skill.POLEARM,
    ['Scythe']            = xi.skill.SCYTHE,
    ['Shield']            = xi.skill.SHIELD,
    ['Singing']           = xi.skill.SINGING,
    ['Staff']             = xi.skill.STAFF,
    ['String Instrument'] = xi.skill.STRING_INSTRUMENT,
    ['Summoning Magic']   = xi.skill.SUMMONING_MAGIC,
    ['Sword']             = xi.skill.SWORD,
    ['Throwing']          = xi.skill.THROWING,
    ['Wind Instrument']   = xi.skill.WIND_INSTRUMENT,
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

-- The game only knows whether someone has a trait. The launcher gives free numbers the names of higher ranks, from
-- launcher/trait_ranks.txt. The list of traits in the game shows the highest rank that has one, and the run window and
-- !run traits tell the rank of every trait.
local higherRanks =
{
    [xi.trait.ACCURACY_BONUS]           = { 139, 140 },
    [xi.trait.EVASION_BONUS]            = { 141, 142 },
    [xi.trait.ATTACK_BONUS]             = { 143, 144 },
    [xi.trait.DEFENSE_BONUS]            = { 145, 146 },
    [xi.trait.MAGIC_ATTACK_BONUS]       = { 147, 148 },
    [xi.trait.MAGIC_DEFENSE_BONUS]      = { 149, 150 },
    [xi.trait.MAX_HP_BOOST]             = { xi.trait.MAX_HP_BOOST_II, 151 },
    [xi.trait.MAX_MP_BOOST]             = { 152, 153 },
    [xi.trait.AUTO_REGEN]               = { 154 },
    [xi.trait.RAPID_SHOT]               = { 155, 156 },
    [xi.trait.FAST_CAST]                = { 157, 158 },
    [xi.trait.CONSERVE_MP]              = { 159, 160 },
    [xi.trait.STORE_TP]                 = { 161, 162 },
    [xi.trait.DOUBLE_ATTACK]            = { 163, 164 },
    [xi.trait.TRIPLE_ATTACK]            = { 165, 166 },
    [xi.trait.COUNTER]                  = { 167, 168 },
    [xi.trait.DUAL_WIELD]               = { 169, 170 },
    [xi.trait.TREASURE_HUNTER]          = { xi.trait.TREASURE_HUNTER_II, xi.trait.TREASURE_HUNTER_III },
    [xi.trait.MARTIAL_ARTS]             = { 171, 172 },
    [xi.trait.CLEAR_MIND]               = { 173, 174 },
    [xi.trait.SHIELD_MASTERY]           = { 175 },
    [xi.trait.SUBTLE_BLOW]              = { 176, 177 },
    [xi.trait.ZANSHIN]                  = { 178, 179 },
    [xi.trait.AMBUSH]                   = { 180 },
    [xi.trait.SNAPSHOT]                 = { 181, 182 },
    [xi.trait.ASSIMILATION]             = { 183 },
    [xi.trait.CRITICAL_ATTACK_BONUS]    = { 184, 185 },
    [xi.trait.TACTICAL_PARRY]           = { 186, 187 },
    [xi.trait.SHIELD_DEFENSE_BONUS]     = { 188 },
    [xi.trait.SKILLCHAIN_BONUS]         = { 189, 190 },
    [xi.trait.FENCER]                   = { 191, 192 },
    [xi.trait.CONSERVE_TP]              = { 193 },
    [xi.trait.OCCULT_ACUMEN]            = { 194 },
    [xi.trait.MAGIC_BURST_BONUS]        = { 195 },
    [xi.trait.DIVINE_BENISON]           = { 196 },
    [xi.trait.ELEMENTAL_CELERITY]       = { 197, 198 },
    [xi.trait.DAKEN]                    = { 199, 200 },
    [xi.trait.MAGIC_ACCURACY_BONUS]     = { 201, 202 },
    [xi.trait.SMITE]                    = { 203, 204 },
    [xi.trait.WEAPONSKILL_DAMAGE_BOOST] = { 205, 206 },
    [xi.trait.TANDEM_STRIKE]            = { 207 },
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
            local ids = abilityPairs[ability.name] or { xi.jobAbility[string.gsub(string.gsub(string.upper(ability.name), '[ -]', '_'), "[':]", '')] }
            for _, id in ipairs(ids) do
                table.insert(known, id)
            end
        end
    end

    return known
end

-- Adds what a member bought under one name to what they get
local function addEffect(member, effect, total, mods, petMods, bonuses)
    for mod, factor in pairs(effect.mods or {}) do
        mods[mod] = (mods[mod] or 0) + math.floor(total * factor + 0.5)
    end

    for mod, factor in pairs(effect.petMods or {}) do
        petMods[mod] = (petMods[mod] or 0) + total * factor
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

    if effect.spell and not member:hasSpell(effect.spell) then
        member:addSpell(effect.spell, { silentLog = true, saveToDB = true, sendUpdate = true })
    end

    if effect.wideScan then
        bonuses.wideScan = 100 + 50 * total
    end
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

    for mod, value in pairs(applied and applied.petMods or {}) do
        member:delPetMod(mod, value)
    end

    for _, var in pairs(bonusVar) do
        member:setLocalVar(var, 0)
    end

    local mods    = {}
    local petMods = {}
    local bonuses =
    {
        traits       = {},
        hiddenTraits = {},
        abilities    = getEarlyAbilities(member, run.abilities),
        recasts      = {},
        merits       = {},
        skills       = getSkillPoints(member, run.skills),
        wideScan     = 0,
    }

    local totals, ranks = getTotals(member, run.bonuses)
    for trait, rank in pairs(ranks) do
        table.insert(bonuses.traits, trait)
        local shown = trait
        for i, higher in ipairs(higherRanks[trait] or {}) do
            if rank > i then
                -- The game needs Dual Wield itself for the second weapon
                if shown ~= xi.trait.DUAL_WIELD then
                    table.insert(bonuses.hiddenTraits, shown)
                end

                table.insert(bonuses.traits, higher)
                shown = higher
            end
        end
    end

    for name, total in pairs(totals) do
        local effect = xi.roguelite.jobEffects[name]
        if effect and (not effect.skill or effect.skill == weapon) then
            addEffect(member, effect, total, mods, petMods, bonuses)
        end
    end

    for mod, value in pairs(mods) do
        member:addMod(mod, value)
    end

    for mod, value in pairs(petMods) do
        member:addPetMod(mod, value)
    end

    -- The game keeps the time of the ability itself, so only the one of the main job matters
    local twoHour = xi.roguelite.twoHourAbilities[member:getMainJob()]
    if twoHour then
        bonuses.recasts[twoHour] = xi.roguelite.twoHourRecast * (run.upgrades.two_hour_recast or 0)
    end

    run.jobBonuses[member:getID()] = { key = key, mods = mods, petMods = petMods, ranks = ranks }
    member:setRunBonuses(bonuses)
    member:updateHealth()
end

-- Such as %, by the name of the effect
local function getUnits(run)
    local units = {}
    for _, bonus in ipairs(run.bonuses) do
        for name, unit in pairs(bonus.units or {}) do
            units[name] = unit
        end
    end

    return units
end

local function describeEffect(name, total, units)
    local effect   = xi.roguelite.jobEffects[name]
    local isNumber = units[name] or total ~= 1 or (effect and (effect.mods or effect.petMods))

    return isNumber and string.format('%s %+d%s', name, total, units[name] or '') or name
end

-- What the purchases of a member do now, added up, such as Max HP +20. For the job and the level that they have.
---@param member CBaseEntity
---@param run table
---@return string[]
xi.roguelite.describeJobBonuses = function(member, run)
    local units = getUnits(run)
    local texts = {}
    for name, total in pairs(getTotals(member, run.bonuses)) do
        table.insert(texts, describeEffect(name, total, units))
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
---@return string[] names
---@return string[] effects What all ranks of each do together, with ; between them
xi.roguelite.describeTraits = function(member, run)
    local ranks = (run.jobBonuses[member:getID()] or {}).ranks or {}
    local units = getUnits(run)
    local does  = {}
    for name, total in pairs(getTotals(member, run.bonuses)) do
        local trait = (xi.roguelite.jobEffects[name] or {}).trait
        if trait then
            does[trait] = does[trait] or {}
            table.insert(does[trait], describeEffect(name, total, units))
        end
    end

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

    local texts   = {}
    local effects = {}
    for _, entry in ipairs(known) do
        local lines = does[entry.trait] or {}
        table.sort(lines)
        table.insert(texts, entry.text)
        table.insert(effects, table.concat(lines, '; '))
    end

    return texts, effects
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
