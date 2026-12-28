/*
===========================================================================

  Copyright (c) 2026 LandSandBoat Dev Teams

  This program is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.

  This program is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.

  You should have received a copy of the GNU General Public License
  along with this program.  If not, see http://www.gnu.org/licenses/

===========================================================================
*/

#include "companionutils.h"

#include "common/database.h"
#include "common/logging.h"
#include "common/settings.h"
#include "common/utils.h"

#include "ai/ai_container.h"
#include "ai/controllers/trust_controller.h"
#include "ai/helpers/gambits_container.h"
#include "battleutils.h"
#include "charutils.h"
#include "entities/char_entity.h"
#include "entities/trust_entity.h"
#include "grades.h"
#include "item_container.h"
#include "items/item_weapon.h"
#include "items/transactions/item_claim.h"
#include "itemutils.h"
#include "lua/luautils.h"
#include "mob_spell_list.h"
#include "packets/entity_update.h"
#include "party.h"
#include "recast_container.h"
#include "spell.h"
#include "status_effect_container.h"
#include "trait.h"
#include "trustutils.h"
#include "weapon_skill.h"

#include <algorithm>
#include <cctype>
#include <optional>
#include <stdexcept>

namespace
{

using companionutils::Companion;
using companionutils::kGearSlots;
using companionutils::Result;

// Every trust captured on retail sends these
constexpr uint8 kCompanionSpeed          = 62;
constexpr uint8 kCompanionAnimationSpeed = 50;

constexpr uint8 kMaxFace  = 15; // 8 faces with 2 hair colors each
constexpr uint8 kMaxLevel = 99;

constexpr uint8 kMagicEvasionRank = 12;    // Rank G, like players
constexpr float kFollowDistance   = 20.0f; // A longer jump is a warp

constexpr uint16 kScrollOffset = 0x1200; // scroll item id of spell 0
constexpr uint8  kSkillModBase = 79;     // skill id to modifier id

// Script name, which picks scripts/actions/spells/trust/companion.lua. Players see packetName.
constexpr auto kScriptName = "companion";

enum class RaceGroup : uint8
{
    Hume     = 0,
    Elvaan   = 1,
    Tarutaru = 2,
    Mithra   = 3,
    Galka    = 4,
};

auto GetRaceGroup(const uint8 race) -> RaceGroup
{
    switch (static_cast<CharRace>(race))
    {
        case CharRace::ElvaanMale:
        case CharRace::ElvaanFemale:
            return RaceGroup::Elvaan;
        case CharRace::TarutaruMale:
        case CharRace::TarutaruFemale:
            return RaceGroup::Tarutaru;
        case CharRace::Mithra:
            return RaceGroup::Mithra;
        case CharRace::Galka:
            return RaceGroup::Galka;
        default:
            return RaceGroup::Hume;
    }
}

auto IsPlayableJob(const xi::Job job) -> bool
{
    return job > xi::Job::NONE && job <= xi::Job::RUN;
}

auto LevelCap(const CCharEntity* PMaster) -> uint8
{
    const auto serverCap = std::clamp<uint8>(settings::get<uint8>("main.MAX_LEVEL"), 1, kMaxLevel);

    return std::clamp<uint8>(PMaster->jobs.genkai, 1, serverCap);
}

auto AsWeapon(const CItemEquipment* PItem) -> const CItemWeapon*
{
    return dynamic_cast<const CItemWeapon*>(PItem);
}

auto IsGrip(const CItemEquipment* PItem) -> bool
{
    const auto* PWeapon = AsWeapon(PItem);
    return PWeapon != nullptr && PWeapon->getSkillType() == xi::SkillType::None;
}

auto IsOneHanded(const CItemWeapon* PWeapon) -> bool
{
    switch (PWeapon->getSkillType())
    {
        case xi::SkillType::Dagger:
        case xi::SkillType::Sword:
        case xi::SkillType::Axe:
        case xi::SkillType::Katana:
        case xi::SkillType::Club:
            return true;
        default:
            return false;
    }
}

// Traits the job gives at this level. The ones bought with merit points are left out, companions have none.
auto GetNaturalTraits(const xi::Job job, const uint8 level) -> TraitList_t
{
    TraitList_t result;
    if (job == xi::Job::NONE)
    {
        return result;
    }

    std::ranges::copy_if(*traits::GetTraits(job), std::back_inserter(result), [&](const CTrait* PTrait)
                         {
                             return PTrait->getMerit() == xi::Merit::None && PTrait->getLevel() > 0 && PTrait->getLevel() <= level;
                         });
    return result;
}

auto CanDualWield(const Companion& companion) -> bool
{
    const auto isDualWield = [](const CTrait* PTrait)
    {
        return PTrait->getID() == xi::Trait::DualWield;
    };

    return std::ranges::any_of(GetNaturalTraits(companion.mainJob, companion.mainLevel), isDualWield) ||
           std::ranges::any_of(GetNaturalTraits(companion.subJob, companion.subLevel), isDualWield);
}

// Bow with arrows, gun with bullets and so on, as in charutils::EquipArmor
auto AmmoFits(const CItemWeapon* PRanged, const CItemWeapon* PAmmo) -> bool
{
    if (PRanged->getSkillType() != PAmmo->getSkillType())
    {
        return false;
    }

    return PRanged->getSkillType() == xi::SkillType::Archery || PRanged->getSubSkillType() == PAmmo->getSubSkillType();
}

auto LoadGear(const uint32 companionId, const xi::Job job) -> std::array<std::unique_ptr<CItemEquipment>, kGearSlots>
{
    std::array<std::unique_ptr<CItemEquipment>, kGearSlots> gear{};

    const auto rset = db::preparedStmt("SELECT slot, itemid, signature, extra FROM companion_equip WHERE companionid = ? AND job = ?", companionId, job);
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        const auto slot  = rset->get<uint8>("slot");
        auto       PItem = xi::items::spawn(rset->get<uint16>("itemid"));
        if (slot >= kGearSlots || dynamic_cast<CItemEquipment*>(PItem.get()) == nullptr)
        {
            ShowWarningFmt("companionutils: companion {} has unusable gear in slot {}", companionId, slot);
            continue;
        }

        auto PGear = std::unique_ptr<CItemEquipment>(static_cast<CItemEquipment*>(PItem.release()));

        PGear->setQuantity(1);
        db::extractFromBlob(rset, "extra", PGear->m_extra);
        if (PGear->hasFlag(xi::ItemFlag::Inscribable))
        {
            PGear->setSignature(rset->get<std::string>("signature"));
        }

        if (!PGear->isSubType(ITEM_CHARGED))
        {
            for (uint8 augment = 0; augment < 4; ++augment)
            {
                if (PGear->getAugment(augment) != 0)
                {
                    PGear->ApplyAugment(augment);
                }
            }
        }

        gear[slot] = std::move(PGear);
    }

    return gear;
}

auto Load(const CCharEntity* PMaster, const uint32 companionId) -> std::optional<Companion>
{
    const auto rset = db::preparedStmt("SELECT c.id, c.name, c.race, c.face, c.mjob, c.sjob, "
                                       "COALESCE(m.level, 1) AS mlvl, COALESCE(m.exp, 0) AS mexp, COALESCE(s.level, 0) AS slvl, COALESCE(p.position, 0) AS position "
                                       "FROM companions AS c "
                                       "LEFT JOIN companion_jobs AS m ON m.companionid = c.id AND m.job = c.mjob "
                                       "LEFT JOIN companion_jobs AS s ON s.companionid = c.id AND s.job = c.sjob "
                                       "LEFT JOIN companion_called AS p ON p.companionid = c.id "
                                       "WHERE c.charid = ? AND c.id = ?",
                                       PMaster->id,
                                       companionId);
    if (!rset || !rset->next())
    {
        return std::nullopt;
    }

    Companion companion;

    companion.id        = rset->get<uint32>("id");
    companion.name      = rset->get<std::string>("name");
    companion.race      = rset->get<uint8>("race");
    companion.face      = rset->get<uint8>("face");
    companion.mainJob   = static_cast<xi::Job>(rset->get<uint8>("mjob"));
    companion.subJob    = static_cast<xi::Job>(rset->get<uint8>("sjob"));
    companion.mainLevel = std::clamp<uint8>(rset->get<uint8>("mlvl"), 1, kMaxLevel);
    companion.subLevel  = std::min<uint8>(rset->get<uint8>("slvl"), std::max<uint8>(companion.mainLevel / 2, 1));
    companion.exp       = rset->get<uint32>("mexp");
    companion.position  = rset->get<uint8>("position");
    companion.gear      = LoadGear(companion.id, companion.mainJob);

    return companion;
}

void AddJob(const uint32 companionId, const xi::Job job)
{
    if (!db::preparedStmt("INSERT IGNORE INTO companion_jobs (companionid, job, level, exp) VALUES (?, ?, 1, 0)", companionId, job))
    {
        throw std::runtime_error("could not add the companion's job");
    }
}

auto NameIsValid(const std::string& name) -> bool
{
    const auto isLetter = [](const char letter)
    {
        return std::isalpha(static_cast<unsigned char>(letter)) != 0;
    };

    return name.size() >= 3 && name.size() <= 15 && std::ranges::all_of(name, isLetter);
}

// Slots that have to be emptied for the item to go on, or why it can't
struct GearChange
{
    Result             result{ Result::Ok };
    std::vector<uint8> displaced{};
};

auto CheckMainWeapon(const Companion& companion, const CItemEquipment* PItem, GearChange& change) -> Result
{
    const auto* PWeapon = AsWeapon(PItem);
    const auto* PSub    = companion.gear[SLOT_SUB].get();
    if (PWeapon == nullptr)
    {
        return Result::CannotWear;
    }

    if (PSub == nullptr)
    {
        return Result::Ok;
    }

    const bool subStays = [&]() -> bool
    {
        if (IsOneHanded(PWeapon))
        {
            return !IsGrip(PSub);
        }

        return IsGrip(PSub) && PWeapon->getSkillType() != xi::SkillType::HandToHand;
    }();

    if (!subStays)
    {
        change.displaced.emplace_back(SLOT_SUB);
    }

    return Result::Ok;
}

auto CheckSub(const Companion& companion, const CItemEquipment* PItem, GearChange& change) -> Result
{
    const auto* PMain = AsWeapon(companion.gear[SLOT_MAIN].get());

    if (AsWeapon(PItem) == nullptr) // Shield
    {
        if (PMain != nullptr && !IsOneHanded(PMain))
        {
            change.displaced.emplace_back(SLOT_MAIN);
        }

        return Result::Ok;
    }

    if (PMain == nullptr || PMain->getSkillType() == xi::SkillType::HandToHand)
    {
        return Result::SlotConflict;
    }

    if (IsOneHanded(PMain) == IsGrip(PItem))
    {
        return Result::SlotConflict;
    }

    if (!IsGrip(PItem) && !CanDualWield(companion))
    {
        return Result::NeedsDualWield;
    }

    return Result::Ok;
}

auto CheckGear(const Companion& companion, const CItemEquipment* PItem, const uint8 slot) -> GearChange
{
    GearChange change;

    const auto jobBit = 1U << (static_cast<uint8>(companion.mainJob) - 1);
    if (slot >= kGearSlots ||
        (PItem->getEquipSlotId() & (1 << slot)) == 0 ||
        (PItem->getJobs() & jobBit) == 0 ||
        PItem->getSuperiorLevel() > 0 ||
        !PItem->isEquippableByRace(companion.race))
    {
        change.result = Result::CannotWear;
        return change;
    }

    if (PItem->getReqLvl() > companion.mainLevel)
    {
        change.result = Result::LevelTooLow;
        return change;
    }

    if (companion.gear[slot])
    {
        change.displaced.emplace_back(slot);
    }

    switch (slot)
    {
        case SLOT_MAIN:
            change.result = CheckMainWeapon(companion, PItem, change);
            break;
        case SLOT_SUB:
            change.result = CheckSub(companion, PItem, change);
            break;
        case SLOT_RANGED:
        {
            const auto* PRanged = AsWeapon(PItem);
            const auto* PAmmo   = AsWeapon(companion.gear[SLOT_AMMO].get());
            if (PRanged != nullptr && PAmmo != nullptr && !AmmoFits(PRanged, PAmmo))
            {
                change.displaced.emplace_back(SLOT_AMMO);
            }
            break;
        }
        case SLOT_AMMO:
        {
            const auto* PRanged = AsWeapon(companion.gear[SLOT_RANGED].get());
            const auto* PAmmo   = AsWeapon(PItem);
            if (PRanged != nullptr && PAmmo != nullptr && !AmmoFits(PRanged, PAmmo))
            {
                change.displaced.emplace_back(SLOT_RANGED);
            }
            break;
        }
        default:
            break;
    }

    // Pieces that cover other slots, such as cloaks, in both directions
    for (uint8 other = 0; other < kGearSlots; ++other)
    {
        const auto* PWorn = companion.gear[other].get();
        if (other == slot || PWorn == nullptr)
        {
            continue;
        }

        const bool covered = (PItem->getRemoveSlotId() & (1 << other)) != 0;
        const bool covers  = (PWorn->getRemoveSlotId() & (1 << slot)) != 0;
        if ((covered || covers) && std::ranges::find(change.displaced, other) == change.displaced.end())
        {
            change.displaced.emplace_back(other);
        }
    }

    return change;
}

// Inventory slot of a copy the player isn't using
auto FindFreeItem(CCharEntity* PMaster, const uint16 itemId) -> CItemEquipment*
{
    auto* PInventory = PMaster->getStorage(xi::Container::Inventory);
    for (uint8 slot = 1; slot <= PInventory->GetSize(); ++slot)
    {
        auto* PItem = PInventory->GetItem(slot);
        if (PItem != nullptr && PItem->getID() == itemId && !PItem->isBusy())
        {
            return dynamic_cast<CItemEquipment*>(PItem);
        }
    }

    return nullptr;
}

// Moves the slots' items into the player's inventory within the open claim. The rows are left to the caller.
auto ReturnGear(ItemClaimTransaction& claim, const Companion& companion, const std::vector<uint8>& slots) -> bool
{
    return std::ranges::all_of(slots, [&](const uint8 slot)
                               {
                                   return claim.give(xi::Container::Inventory, xi::items::clone(*companion.gear[slot]), Silence::Yes).has_value();
                               });
}

void DeleteGearRows(const Companion& companion, const std::vector<uint8>& slots)
{
    for (const auto slot : slots)
    {
        if (!db::preparedStmt("DELETE FROM companion_equip WHERE companionid = ? AND job = ? AND slot = ?", companion.id, companion.mainJob, slot))
        {
            throw std::runtime_error("could not take off companion gear");
        }
    }
}

auto FindCalled(const CCharEntity* PMaster, const uint32 companionId) -> CTrustEntity*
{
    const auto entry = std::ranges::find_if(PMaster->PTrusts, [&](const CTrustEntity* PTrust)
                                            {
                                                return PTrust->companionId() == companionId;
                                            });
    if (companionId == 0 || entry == PMaster->PTrusts.end())
    {
        return nullptr;
    }

    return *entry;
}

void ApplyLevels(const CCharEntity* PMaster, CTrustEntity* PTrust, const Companion& companion)
{
    const auto level = [&]() -> uint8
    {
        if (PMaster->m_LevelRestriction == 0)
        {
            return companion.mainLevel;
        }

        return std::min<uint8>(companion.mainLevel, static_cast<uint8>(PMaster->m_LevelRestriction));
    }();

    PTrust->SetMLevel(level);
    PTrust->SetSLevel(companion.subLevel);
}

// Undoes what ApplyStats added. The rest of it is set anew every time.
void RemoveStats(CTrustEntity* PTrust, const uint8 oldLevel)
{
    PTrust->delModifier(xi::Mod::MEVA, battleutils::GetMaxSkill(kMagicEvasionRank, oldLevel));

    const auto traits = PTrust->TraitList;
    for (auto* PTrait : traits)
    {
        PTrust->delTrait(PTrait);
    }
}

// What SaveState wrote before the last zone change
void LoadState(CTrustEntity* PTrust)
{
    const auto companionId = PTrust->companionId();

    const auto effects = db::preparedStmt("SELECT effectid, icon, power, tick, "
                                          "duration, subid, subpower, tier, "
                                          "flags, timestamp, sourcetype, sourcetypeparam, originid "
                                          "FROM companion_effects "
                                          "WHERE companionid = ?",
                                          companionId);
    PTrust->StatusEffectContainer->AddPersistedEffects(effects);
    PTrust->UpdateHealth();

    const auto recasts = db::preparedStmt("SELECT id, time, recast FROM companion_recasts WHERE companionid = ?", companionId);
    FOR_DB_MULTIPLE_RESULTS(recasts)
    {
        const auto readyAt   = timer::from_utc(earth_time::time_point(std::chrono::seconds(recasts->get<uint32>("time") + recasts->get<uint32>("recast"))));
        const auto remaining = readyAt - timer::now();
        if (remaining > 0s)
        {
            PTrust->PRecastContainer->Load(xi::RecastType::Ability, recasts->get<xi::Recast>("id"), remaining);
        }
    }

    const auto called = db::preparedStmt("SELECT hp, mp, tp FROM companion_called WHERE companionid = ?", companionId);
    if (called && called->next())
    {
        // The next tick lays it down if it was knocked out
        PTrust->health.hp = std::min(called->get<int32>("hp"), PTrust->GetMaxHP());
        PTrust->health.mp = std::min(called->get<int32>("mp"), PTrust->GetMaxMP());
        PTrust->health.tp = called->get<uint16>("tp");
        PTrust->updatemask |= UPDATE_HP;
    }
}

void ApplyStats(CTrustEntity* PTrust, const Companion& companion)
{
    const auto raceGroup = static_cast<uint8>(GetRaceGroup(companion.race));
    const auto mainLevel = PTrust->GetMLevel();
    const auto subLevel  = PTrust->GetSLevel();
    const auto mainJob   = companion.mainJob;
    const auto subJob    = companion.subJob;

    PTrust->health.maxhp = grade::GetBaseHP(raceGroup, grade::GetJobGrade(mainJob, 0), mainLevel, grade::GetJobGrade(subJob, 0), subLevel);
    PTrust->health.maxmp = grade::GetBaseMP(raceGroup, grade::GetJobGrade(mainJob, 1), mainLevel, grade::GetJobGrade(subJob, 1), subLevel);

    const auto baseStat = [&](const uint8 stat) -> uint16
    {
        return grade::GetBaseStat(grade::GetRaceGrades(raceGroup, stat), grade::GetJobGrade(mainJob, stat), mainLevel, grade::GetJobGrade(subJob, stat), subLevel);
    };

    PTrust->stats.STR = baseStat(2);
    PTrust->stats.DEX = baseStat(3);
    PTrust->stats.VIT = baseStat(4);
    PTrust->stats.AGI = baseStat(5);
    PTrust->stats.INT = baseStat(6);
    PTrust->stats.MND = baseStat(7);
    PTrust->stats.CHR = baseStat(8);

    PTrust->addModifier(xi::Mod::MEVA, battleutils::GetMaxSkill(kMagicEvasionRank, mainLevel));

    auto mainTraits = GetNaturalTraits(mainJob, mainLevel);
    auto subTraits  = GetNaturalTraits(subJob, subLevel);
    battleutils::AddTraits(PTrust, &mainTraits, mainLevel);
    battleutils::AddTraits(PTrust, &subTraits, subLevel);
}

// Companions have every skill at its cap for the level. Gear has to be on already.
void ApplySkills(CTrustEntity* PTrust)
{
    for (auto skill = static_cast<uint8>(xi::SkillType::HandToHand); skill <= static_cast<uint8>(xi::SkillType::Handbell); ++skill)
    {
        // The ids between Staff and Archery are unused or belong to automatons
        if (skill > static_cast<uint8>(xi::SkillType::Staff) && skill < static_cast<uint8>(xi::SkillType::Archery))
        {
            continue;
        }

        const auto type    = static_cast<xi::SkillType>(skill);
        const auto mainCap = battleutils::GetMaxSkill(type, PTrust->GetMJob(), PTrust->GetMLevel());
        const auto cap     = [&]() -> uint16
        {
            if (mainCap != 0)
            {
                return mainCap;
            }

            return battleutils::GetMaxSkill(type, PTrust->GetSJob(), PTrust->GetSLevel());
        }();

        const auto bonus = PTrust->getMod(static_cast<xi::Mod>(skill + kSkillModBase));

        PTrust->WorkingSkills.skill[skill] = static_cast<uint16>(std::max(cap + bonus, 0));
    }
}

void SetWeapon(CTrustEntity* PTrust, const SLOTTYPE slot, std::unique_ptr<CItem> PItem)
{
    destroy(PTrust->m_Weapons[slot]);
    PTrust->m_Weapons[slot] = static_cast<CItemEquipment*>(PItem.release());
}

void ApplyGear(CTrustEntity* PTrust, const Companion& companion)
{
    std::array<bool, kGearSlots> worn{};
    for (uint8 slot = 0; slot < kGearSlots; ++slot)
    {
        worn[slot] = companion.gear[slot] != nullptr;
    }

    // The trait goes away with a sub job change or a level cap. The weapon stays in the bag until it is back.
    const bool secondWeapon = worn[SLOT_SUB] && AsWeapon(companion.gear[SLOT_SUB].get()) != nullptr && !IsGrip(companion.gear[SLOT_SUB].get());
    if (secondWeapon && PTrust->getMod(xi::Mod::DUAL_WIELD) == 0)
    {
        worn[SLOT_SUB] = false;
    }

    PTrust->m_dualWield = secondWeapon && worn[SLOT_SUB];

    for (const auto slot : { SLOT_MAIN, SLOT_SUB, SLOT_RANGED, SLOT_AMMO })
    {
        auto PWeapon = [&]() -> std::unique_ptr<CItem>
        {
            if (!worn[slot])
            {
                return nullptr;
            }

            return xi::items::clone(*companion.gear[slot]);
        }();

        SetWeapon(PTrust, slot, std::move(PWeapon));
    }

    const bool knowsFists = battleutils::GetSkillRank(xi::SkillType::HandToHand, companion.mainJob) > 0 ||
                            battleutils::GetSkillRank(xi::SkillType::HandToHand, companion.subJob) > 0;
    if (!worn[SLOT_MAIN])
    {
        const auto* PFists = [&]() -> const CItemWeapon*
        {
            if (knowsFists && !worn[SLOT_SUB])
            {
                return xi::items::unarmedH2H();
            }

            return xi::items::unarmed();
        }();

        SetWeapon(PTrust, SLOT_MAIN, std::make_unique<CItemWeapon>(*PFists));
    }

    for (uint8 slot = 0; slot < kGearSlots; ++slot)
    {
        if (worn[slot])
        {
            PTrust->addEquipModifiers(companion.gear[slot].get());
        }
    }
}

// Same model numbers a player would send, with the slot in the top bits as entity packets want them
void ApplyLook(CTrustEntity* PTrust, const Companion& companion)
{
    constexpr uint16 kFistsModel = 21; // charutils::CheckUnarmedWeapon

    std::array<uint16, kGearSlots> models{};
    for (uint8 slot = SLOT_HEAD; slot <= SLOT_FEET; ++slot)
    {
        if (companion.gear[slot])
        {
            models[slot] = companion.gear[slot]->getModelId();
        }
    }

    // Cloaks and the like show in the slots they cover
    for (uint8 slot = SLOT_HEAD; slot <= SLOT_FEET; ++slot)
    {
        const auto* PItem = companion.gear[slot].get();
        if (PItem == nullptr)
        {
            continue;
        }

        const auto covered = PItem->getRemoveSlotId() | PItem->getRemoveSlotLookId();
        for (uint8 other = SLOT_HEAD; other <= SLOT_FEET; ++other)
        {
            if ((covered & (1 << other)) != 0)
            {
                models[other] = PItem->getModelId();
            }
        }
    }

    const auto weaponModel = [&](const SLOTTYPE slot) -> uint16
    {
        const auto* PItem = PTrust->m_Weapons[slot];
        if (PItem == nullptr || PItem->getID() == 0)
        {
            return 0;
        }

        return PItem->getModelId();
    };

    auto mainModel   = weaponModel(SLOT_MAIN);
    auto subModel    = weaponModel(SLOT_SUB);
    auto rangedModel = weaponModel(SLOT_RANGED);

    if (const auto* PMain = AsWeapon(PTrust->m_Weapons[SLOT_MAIN]); PMain != nullptr && PMain->isHandToHand())
    {
        if (mainModel == 0)
        {
            mainModel = kFistsModel;
        }

        subModel = mainModel;
    }

    if (rangedModel == 0)
    {
        rangedModel = weaponModel(SLOT_AMMO);
    }

    look_t look;

    look.size   = MODEL_EQUIPPED;
    look.face   = companion.face;
    look.race   = companion.race;
    look.head   = models[SLOT_HEAD] + 0x1000;
    look.body   = models[SLOT_BODY] + 0x2000;
    look.hands  = models[SLOT_HANDS] + 0x3000;
    look.legs   = models[SLOT_LEGS] + 0x4000;
    look.feet   = models[SLOT_FEET] + 0x5000;
    look.main   = mainModel + 0x6000;
    look.sub    = subModel + 0x7000;
    look.ranged = rangedModel + 0x8000;

    PTrust->look = look;
}

// Every spell a player of these jobs and levels could have learned from a scroll. The gambits take the
// last fitting spell as the best one, so the spells go in the order they are learned.
void ApplySpells(CTrustEntity* PTrust)
{
    const auto mainJob = PTrust->GetMJob();
    const auto subJob  = PTrust->GetSJob();

    // These need Tabula Rasa or an addendum, which nothing checks for trusts
    constexpr auto kBook = xi::SpellRequirement::TabulaRasa | xi::SpellRequirement::AddendumBlack | xi::SpellRequirement::AddendumWhite;

    const auto levelNeeded = [&](CSpell* PSpell, const xi::Job job, const uint8 level) -> Maybe<uint8>
    {
        const auto required  = PSpell->getJob(job);
        const auto needsBook = job == xi::Job::SCH && (PSpell->getRequirements() & kBook) != xi::SpellRequirement::None;
        if (job == xi::Job::NONE || needsBook || required == 0 || required > level)
        {
            return std::nullopt;
        }

        return required;
    };

    std::vector<std::pair<uint8, xi::Spell>> known;
    for (uint16 id = 1; id < MAX_SPELL_ID; ++id)
    {
        const auto spellId = static_cast<xi::Spell>(id);
        auto*      PSpell  = spell::GetSpell(spellId);
        if (PSpell == nullptr || xi::items::lookup(kScrollOffset + id) == nullptr)
        {
            continue;
        }

        const auto group       = PSpell->getSpellGroup();
        const auto needsLuopan = spellId >= xi::Spell::GeoRegen && spellId <= xi::Spell::GeoGravity;
        const auto needsMerits = (PSpell->getRequirements() & xi::SpellRequirement::Merit) != xi::SpellRequirement::None;

        // Two of these empty a black mage's MP, and the gambits would prefer them to everything else
        const auto isAncientMagic = spellId >= xi::Spell::Flare && spellId <= xi::Spell::FloodIi;
        if (group == xi::SpellGroup::Trust || group == xi::SpellGroup::Summoning || group == xi::SpellGroup::Blue || needsLuopan || needsMerits || isAncientMagic)
        {
            continue;
        }

        const auto asMain = levelNeeded(PSpell, mainJob, PTrust->GetMLevel());
        const auto asSub  = [&]() -> Maybe<uint8>
        {
            if ((PSpell->getRequirements() & xi::SpellRequirement::MainJobOnly) != xi::SpellRequirement::None)
            {
                return std::nullopt;
            }

            return levelNeeded(PSpell, subJob, PTrust->GetSLevel());
        }();

        if (asMain || asSub)
        {
            known.emplace_back(std::min(asMain.value_or(kMaxLevel), asSub.value_or(kMaxLevel)), spellId);
        }
    }

    std::ranges::sort(known);

    auto spells = std::make_unique<CMobSpellList>(std::nullopt);
    for (const auto& [level, spellId] : known)
    {
        spells->AddSpell(spellId, 1, kMaxLevel);
    }

    PTrust->setCompanionSpells(std::move(spells));
}

// Same rules as battleutils::CanUseWeaponskill. Quested ones follow what the player has learned.
auto CanUseWeaponSkill(CCharEntity* PMaster, CTrustEntity* PTrust, CWeaponSkill* PSkill) -> bool
{
    const bool jobFits = PSkill->getJob(PTrust->GetMJob()) > 0 || (PSkill->getJob(PTrust->GetSJob()) > 0 && !PSkill->mainOnly());
    if (!jobFits)
    {
        return false;
    }

    const bool learned = PSkill->getUnlockId() == 0 || charutils::hasLearnedWeaponskill(PMaster, PSkill->getUnlockId());
    if (PSkill->getSkillLevel() > 0)
    {
        return learned && PTrust->GetSkill(static_cast<xi::SkillType>(PSkill->getType())) >= PSkill->getSkillLevel();
    }

    return learned && (PSkill->getUnlockId() == 0 || PTrust->GetMLevel() >= 75);
}

void ApplyWeaponSkills(CCharEntity* PMaster, CTrustEntity* PTrust)
{
    using namespace gambits;

    auto* PController = dynamic_cast<CTrustController*>(PTrust->PAI->GetController());
    if (PController == nullptr)
    {
        ShowWarning("companionutils: companion has no trust controller");
        return;
    }

    PController->m_GambitsContainer->tp_skills.clear();
    PController->m_GambitsContainer->tp_trigger = G_TP_TRIGGER::ASAP;
    PController->m_GambitsContainer->tp_select  = G_SELECT::RANDOM;

    // Rangers and corsairs stay at a distance, so they use what they shoot with
    const auto* PWeapon = [&]() -> const CItemWeapon*
    {
        const auto* PRanged = AsWeapon(PTrust->m_Weapons[SLOT_RANGED]);
        const bool  shoots  = PTrust->GetMJob() == xi::Job::RNG || PTrust->GetMJob() == xi::Job::COR;
        if (shoots && PRanged != nullptr && PRanged->getSkillType() != xi::SkillType::Throwing)
        {
            return PRanged;
        }

        return AsWeapon(PTrust->m_Weapons[SLOT_MAIN]);
    }();

    if (PWeapon == nullptr || PWeapon->getSkillType() == xi::SkillType::None)
    {
        return;
    }

    const auto granted = [&]() -> uint16
    {
        if (PWeapon->isUnlockable() && !PWeapon->isUnlocked())
        {
            return 0;
        }

        return PWeapon->getModifier(xi::Mod::ADDS_WEAPONSKILL);
    }();

    for (auto* PSkill : battleutils::GetWeaponSkills(static_cast<uint8>(PWeapon->getSkillType())))
    {
        if (PSkill->getID() != granted && !CanUseWeaponSkill(PMaster, PTrust, PSkill))
        {
            continue;
        }

        const auto target = [&]() -> xi::TargetType
        {
            if (battleutils::isValidSelfTargetWeaponskill(PSkill->getID()))
            {
                return xi::TargetType::Self;
            }

            return xi::TargetType::Enemy;
        }();

        PController->m_GambitsContainer->tp_skills.emplace_back(TrustSkill_t{
            G_REACTION::WS,
            PSkill->getID(),
            PSkill->getPrimarySkillchain(),
            PSkill->getSecondarySkillchain(),
            PSkill->getTertiarySkillchain(),
            target,
        });
    }
}

} // namespace

auto companionutils::LoadAll(const CCharEntity* PMaster) -> std::vector<Companion>
{
    std::vector<uint32> ids;

    const auto rset = db::preparedStmt("SELECT id FROM companions WHERE charid = ? ORDER BY id", PMaster->id);
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        ids.emplace_back(rset->get<uint32>("id"));
    }

    std::vector<Companion> companions;
    for (const auto id : ids)
    {
        if (auto companion = Load(PMaster, id))
        {
            companions.emplace_back(std::move(*companion));
        }
    }

    return companions;
}

auto companionutils::Create(const CCharEntity* PMaster, const std::string& name, const uint8 race, const uint8 face, const xi::Job mainJob) -> Result
{
    if (!NameIsValid(name))
    {
        return Result::InvalidName;
    }

    if (race < static_cast<uint8>(CharRace::HumeMale) || race > static_cast<uint8>(CharRace::Galka) || face > kMaxFace)
    {
        return Result::InvalidLook;
    }

    if (!IsPlayableJob(mainJob))
    {
        return Result::InvalidJob;
    }

    if (const auto rset = db::preparedStmt("SELECT id FROM companions WHERE charid = ? AND name = ?", PMaster->id, name); !rset || rset->rowsCount() > 0)
    {
        return Result::NameTaken;
    }

    const auto created = db::transaction(
        [&]
        {
            const auto inserted = db::preparedStmt("INSERT INTO companions (charid, name, race, face, mjob) VALUES (?, ?, ?, ?, ?)",
                                                   PMaster->id,
                                                   name,
                                                   race,
                                                   face,
                                                   mainJob);
            const auto rset     = db::preparedStmt("SELECT id FROM companions WHERE charid = ? AND name = ?", PMaster->id, name);
            if (!inserted || !rset || !rset->next())
            {
                throw std::runtime_error("could not save the companion");
            }

            AddJob(rset->get<uint32>("id"), mainJob);
        });

    if (!created)
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::Remove(const CCharEntity* PMaster, const uint32 companionId) -> Result
{
    if (!Load(PMaster, companionId))
    {
        return Result::NotFound;
    }

    if (IsCalledOut(PMaster, companionId))
    {
        return Result::CalledOut;
    }

    // Gear of every job, not only the current one
    if (const auto rset = db::preparedStmt("SELECT slot FROM companion_equip WHERE companionid = ? LIMIT 1", companionId); !rset || rset->rowsCount() > 0)
    {
        return Result::WearsGear;
    }

    const auto removed = db::transaction(
        [&]
        {
            Forget(companionId);
            if (!db::preparedStmt("DELETE FROM companion_jobs WHERE companionid = ?", companionId) ||
                !db::preparedStmt("DELETE FROM companions WHERE id = ?", companionId))
            {
                throw std::runtime_error("could not delete the companion");
            }
        });

    if (!removed)
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::SetJobs(const CCharEntity* PMaster, const uint32 companionId, const xi::Job mainJob, const xi::Job subJob) -> Result
{
    if (!IsPlayableJob(mainJob) || mainJob == subJob || (subJob != xi::Job::NONE && !IsPlayableJob(subJob)))
    {
        return Result::InvalidJob;
    }

    if (!Load(PMaster, companionId))
    {
        return Result::NotFound;
    }

    if (IsCalledOut(PMaster, companionId))
    {
        return Result::CalledOut;
    }

    const auto changed = db::transaction(
        [&]
        {
            AddJob(companionId, mainJob);
            if (subJob != xi::Job::NONE)
            {
                AddJob(companionId, subJob);
            }

            if (!db::preparedStmt("UPDATE companions SET mjob = ?, sjob = ? WHERE id = ?", mainJob, subJob, companionId))
            {
                throw std::runtime_error("could not change the companion's jobs");
            }
        });

    if (!changed)
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::SetLevel(const CCharEntity* PMaster, const uint32 companionId, const uint8 level) -> Result
{
    const auto companion = Load(PMaster, companionId);
    if (!companion)
    {
        return Result::NotFound;
    }

    if (IsCalledOut(PMaster, companionId))
    {
        return Result::CalledOut;
    }

    if (!db::preparedStmt("UPDATE companion_jobs SET level = ?, exp = 0 WHERE companionid = ? AND job = ?",
                          std::clamp<uint8>(level, 1, kMaxLevel),
                          companionId,
                          companion->mainJob))
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::AddExp(const CCharEntity* PMaster, const uint32 companionId, const uint32 exp) -> ExpGain
{
    const auto companion = Load(PMaster, companionId);
    if (!companion)
    {
        return {};
    }

    const auto cap   = LevelCap(PMaster);
    auto       level = companion->mainLevel;
    auto       total = companion->exp + exp;

    while (level < cap && total >= charutils::GetExpNEXTLevel(level))
    {
        total -= charutils::GetExpNEXTLevel(level);
        ++level;
    }

    // At the cap the bar fills up and stays one point short
    if (level >= cap)
    {
        total = std::min(total, std::max<uint32>(charutils::GetExpNEXTLevel(level), 1) - 1);
    }

    if (!db::preparedStmt("UPDATE companion_jobs SET level = ?, exp = ? WHERE companionid = ? AND job = ?", level, total, companionId, companion->mainJob))
    {
        return { companion->mainLevel, companion->mainLevel };
    }

    return { companion->mainLevel, level };
}

auto companionutils::Equip(CCharEntity* PMaster, const uint32 companionId, const uint8 slot, const uint16 itemId) -> Result
{
    const auto companion = Load(PMaster, companionId);
    if (!companion)
    {
        return Result::NotFound;
    }

    if (IsCalledOut(PMaster, companionId))
    {
        return Result::CalledOut;
    }

    const auto* PItem = FindFreeItem(PMaster, itemId);
    if (PItem == nullptr)
    {
        return Result::ItemMissing;
    }

    const auto change = CheckGear(*companion, PItem, slot);
    if (change.result != Result::Ok)
    {
        return change.result;
    }

    // The claim puts the items back if it is dropped before the commit
    const auto claim = ItemClaimTransaction::start(PMaster);
    if (!claim)
    {
        return Result::Failed;
    }

    const auto inventorySlot = PItem->getSlotID();
    const auto signature     = PItem->getSignature();
    auto       extra         = std::to_array(PItem->m_extra);

    if (!claim->take(xi::Container::Inventory, inventorySlot, 1))
    {
        return Result::ItemMissing;
    }

    if (!ReturnGear(*claim, *companion, change.displaced))
    {
        return Result::InventoryFull;
    }

    const auto saved = db::transaction(
        [&]
        {
            DeleteGearRows(*companion, change.displaced);
            if (!db::preparedStmt("INSERT INTO companion_equip (companionid, job, slot, itemid, signature, extra) VALUES (?, ?, ?, ?, ?, ?)",
                                  companionId,
                                  companion->mainJob,
                                  slot,
                                  itemId,
                                  signature,
                                  extra))
            {
                throw std::runtime_error("could not save companion gear");
            }
        });

    if (!saved || !claim->commit())
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::Unequip(CCharEntity* PMaster, const uint32 companionId, const uint8 slot) -> Result
{
    const auto companion = Load(PMaster, companionId);
    if (!companion)
    {
        return Result::NotFound;
    }

    if (IsCalledOut(PMaster, companionId))
    {
        return Result::CalledOut;
    }

    if (slot >= kGearSlots || !companion->gear[slot])
    {
        return Result::SlotEmpty;
    }

    const auto claim = ItemClaimTransaction::start(PMaster);
    if (!claim)
    {
        return Result::Failed;
    }

    // A second weapon can't stay without the first
    std::vector<uint8> slots{ slot };
    if (slot == SLOT_MAIN && AsWeapon(companion->gear[SLOT_SUB].get()) != nullptr)
    {
        slots.emplace_back(SLOT_SUB);
    }

    if (!ReturnGear(*claim, *companion, slots))
    {
        return Result::InventoryFull;
    }

    const auto saved = db::transaction(
        [&]
        {
            DeleteGearRows(*companion, slots);
        });

    if (!saved || !claim->commit())
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::IsCalledOut(const CCharEntity* PMaster, const uint32 companionId) -> bool
{
    return std::ranges::any_of(PMaster->PTrusts, [&](const CTrustEntity* PTrust)
                               {
                                   return PTrust->companionId() == companionId;
                               });
}

auto companionutils::Spawn(CCharEntity* PMaster, const uint32 companionId) -> CTrustEntity*
{
    const auto companion = Load(PMaster, companionId);
    if (!companion || PMaster->loc.zone == nullptr || IsCalledOut(PMaster, companionId))
    {
        return nullptr;
    }

    auto* PTrust = new CTrustEntity(PMaster, 0, IsPassiveTrust::No);

    PTrust->setCompanionId(companion->id);

    const auto distance = CTrustController::SpawnDistance * static_cast<float>(PMaster->PTrusts.size() + 1);

    PTrust->loc       = PMaster->loc;
    PTrust->loc.p     = nearPosition(PMaster->loc.p, distance, static_cast<float>(M_PI));
    PTrust->m_OwnerID = EntityId(PMaster);

    PTrust->name           = kScriptName;
    PTrust->packetName     = companion->name;
    PTrust->isRenamed      = true;
    PTrust->m_EcoSystem    = xi::Ecosystem::Humanoid;
    PTrust->status         = xi::Status::Normal;
    PTrust->m_Behavior     = xi::Behavior::Raisable;
    PTrust->baseSpeed      = kCompanionSpeed;
    PTrust->animationSpeed = kCompanionAnimationSpeed;
    PTrust->UpdateSpeed();

    PTrust->SetMJob(static_cast<uint8>(companion->mainJob));
    PTrust->SetSJob(static_cast<uint8>(companion->subJob));
    ApplyLevels(PMaster, PTrust, *companion);

    ApplyStats(PTrust, *companion);
    ApplyGear(PTrust, *companion);
    ApplySkills(PTrust);
    ApplyLook(PTrust, *companion);
    ApplySpells(PTrust);
    ApplyWeaponSkills(PMaster, PTrust);

    PTrust->UpdateHealth();
    PTrust->health.hp = PTrust->GetMaxHP();
    PTrust->health.mp = PTrust->GetMaxMP();

    // No spell with this name exists, so nothing else loads the script
    luautils::OnEntityLoad(PTrust);

    trustutils::AddTrustToParty(PMaster, PTrust);

    if (companion->position == 0)
    {
        db::preparedStmt("INSERT INTO companion_called (companionid, position, hp, mp) "
                         "SELECT ?, COALESCE(MAX(p.position), 0) + 1, ?, ? FROM companions AS c INNER JOIN companion_called AS p ON p.companionid = c.id WHERE c.charid = ?",
                         companionId,
                         PTrust->health.hp,
                         PTrust->health.mp,
                         PMaster->id);
    }
    else
    {
        LoadState(PTrust);
    }

    return PTrust;
}

auto companionutils::Dismiss(CCharEntity* PMaster, const uint32 companionId) -> bool
{
    if (auto* PTrust = FindCalled(PMaster, companionId))
    {
        PMaster->RemoveTrust(PTrust);
        return true;
    }

    // It may be waiting for a zone that it can enter
    const auto companion = Load(PMaster, companionId);
    if (!companion || companion->position == 0)
    {
        return false;
    }

    Forget(companionId);
    return true;
}

void companionutils::SaveState(CTrustEntity* PTrust)
{
    const auto companionId = PTrust->companionId();
    const auto effects     = PTrust->StatusEffectContainer->BuildPersistRows(IsLogout::No);
    const auto recasts     = *PTrust->PRecastContainer->GetRecastList(xi::RecastType::Ability);

    db::transaction(
        [&]
        {
            // Only updates, so that one that was dismissed meanwhile stays away
            db::preparedStmt("UPDATE companion_called SET hp = ?, mp = ?, tp = ? WHERE companionid = ?",
                             PTrust->health.hp,
                             PTrust->health.mp,
                             PTrust->health.tp,
                             companionId);

            db::preparedStmt("DELETE FROM companion_effects WHERE companionid = ?", companionId);
            db::executeBulk(
                "INSERT INTO companion_effects (companionid, effectid, icon, power, tick, duration, subid, subpower, tier, flags, timestamp, sourcetype, sourcetypeparam, originid) "
                "VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                effects,
                [&](const PersistedEffect& row)
                {
                    return std::make_tuple(companionId, row.effectId, row.icon, row.power, row.tick, row.duration, row.subId, row.subPower, row.tier, row.flags, row.timestamp, row.sourceType, row.sourceTypeParam, row.originId);
                });

            db::preparedStmt("DELETE FROM companion_recasts WHERE companionid = ?", companionId);
            for (const auto& recast : recasts)
            {
                db::preparedStmt("INSERT INTO companion_recasts (companionid, id, time, recast) VALUES (?, ?, ?, ?)",
                                 companionId,
                                 recast.ID,
                                 earth_time::timestamp(timer::to_utc(recast.TimeStamp)),
                                 static_cast<uint32>(timer::count_seconds(recast.RecastTime)));
            }
        });
}

void companionutils::Forget(const uint32 companionId)
{
    db::preparedStmt("DELETE FROM companion_effects WHERE companionid = ?", companionId);
    db::preparedStmt("DELETE FROM companion_recasts WHERE companionid = ?", companionId);
    db::preparedStmt("DELETE FROM companion_called WHERE companionid = ?", companionId);
}

void companionutils::ForgetAll(const CCharEntity* PMaster)
{
    for (const auto& companion : LoadAll(PMaster))
    {
        if (companion.position != 0)
        {
            Forget(companion.id);
        }
    }
}

void companionutils::Follow(const CCharEntity* PMaster)
{
    float distanceBehind = 0.0f;
    for (auto* PTrust : PMaster->PTrusts)
    {
        distanceBehind += CTrustController::SpawnDistance;
        if (!PTrust->isCompanion() || distance(PTrust->loc.p, PMaster->loc.p) <= kFollowDistance)
        {
            continue;
        }

        if (PTrust->PAI->IsEngaged())
        {
            PTrust->PAI->Internal_Disengage();
        }

        PTrust->PAI->PathFind->WarpTo(nearPosition(PMaster->loc.p, distanceBehind, static_cast<float>(M_PI)));
    }
}

void companionutils::RefreshLevel(CCharEntity* PMaster, const uint32 companionId)
{
    auto*      PTrust    = FindCalled(PMaster, companionId);
    const auto companion = Load(PMaster, companionId);
    if (PTrust == nullptr || !companion)
    {
        return;
    }

    const auto oldLevel = PTrust->GetMLevel();
    ApplyLevels(PMaster, PTrust, *companion);
    if (PTrust->GetMLevel() == oldLevel)
    {
        return;
    }

    // Gear counts the same at every level, so it stays as it is
    RemoveStats(PTrust, oldLevel);
    ApplyStats(PTrust, *companion);
    ApplySkills(PTrust);
    ApplySpells(PTrust);
    ApplyWeaponSkills(PMaster, PTrust);

    // Like a player who levels up
    PTrust->UpdateHealth();
    if (PTrust->isAlive())
    {
        PTrust->health.hp = PTrust->GetMaxHP();
        PTrust->health.mp = PTrust->GetMaxMP();
    }

    PTrust->updatemask |= UPDATE_HP;

    if (PMaster->PParty != nullptr)
    {
        PMaster->PParty->ReloadParty();
    }
}
