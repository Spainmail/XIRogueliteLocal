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

#include "ability.h"
#include "ai/ai_container.h"
#include "ai/controllers/companion_controller.h"
#include "ai/helpers/gambits_container.h"
#include "ai/helpers/pathfind.h"
#include "battleutils.h"
#include "charutils.h"
#include "data/enums/title.h"
#include "entities/char_entity.h"
#include "item_container.h"
#include "items.h"
#include "items/item_weapon.h"
#include "items/transactions/gear_handover.h"
#include "itemutils.h"
#include "lua/luautils.h"
#include "map_session.h"
#include "mob_spell_container.h"
#include "packets/c2s/0x00a_login.h"
#include "packets/c2s/0x100_myroom_job.h"
#include "party.h"
#include "petutils.h"
#include "spell.h"
#include "status_effect_container.h"
#include "weapon_skill.h"
#include "zone.h"
#include "zoneutils.h"

#include <algorithm>
#include <cctype>
#include <memory>
#include <optional>
#include <stdexcept>
#include <unordered_map>

namespace
{

using companionutils::Companion;
using companionutils::kGearSlots;
using companionutils::Result;

constexpr uint8  kMaxFace       = 15; // 8 faces with 2 hair colors each
constexpr uint8  kMaxLevel      = 99;
constexpr uint16 kFull          = 9999;   // HP and MP, cut to the maximum when the character loads
constexpr uint16 kScrollOffset  = 0x1200; // scroll item id of spell 0
constexpr float  kArrivalOffset = 2.0f;

// Besides the player. Each rank of the party size upgrade adds one.
constexpr uint8 kStartingCompanions = 2;
constexpr uint8 kMaxCompanions      = 5;

// Long enough for a party change to reach everyone
constexpr auto kLeavePartyAfter = 5s;

// Columns of char_jobs and char_exp, by job id
constexpr auto kJobColumns = std::to_array<const char*>({
    "",
    "war",
    "mnk",
    "whm",
    "blm",
    "rdm",
    "thf",
    "pld",
    "drk",
    "bst",
    "brd",
    "rng",
    "sam",
    "nin",
    "drg",
    "smn",
    "blu",
    "cor",
    "pup",
    "dnc",
    "sch",
    "geo",
    "run",
});

// A summoner learns these without the fights that a player has them from
constexpr auto kAvatars = std::to_array<std::pair<uint8, xi::Spell>>({
    { 1, xi::Spell::Carbuncle },
    { 20, xi::Spell::Ifrit },
    { 20, xi::Spell::Titan },
    { 20, xi::Spell::Leviathan },
    { 20, xi::Spell::Garuda },
    { 20, xi::Spell::Shiva },
    { 20, xi::Spell::Ramuh },
    { 65, xi::Spell::Fenrir },
    { 65, xi::Spell::Diabolos },
});

struct CalledCompanion
{
    std::unique_ptr<MapSession> session;
    timer::time_point           lastInParty{};
};

// One row of the party page in the launcher
struct ChosenCompanion
{
    uint32      rowId{};
    uint32      companionId{}; // 0 until it has a character
    std::string name;
    uint8       race{};
    uint8       face{};
    xi::Job     job{ xi::Job::NONE };
    xi::Job     subJob{ xi::Job::NONE };
    bool        inParty{};
};

std::unordered_map<uint32, std::vector<CalledCompanion>> calledByMaster;

auto isPlayableJob(const xi::Job job) -> bool
{
    return job > xi::Job::NONE && job <= xi::Job::RUN;
}

auto nameIsValid(const std::string& name) -> bool
{
    const auto isLetter = [](const char letter)
    {
        return std::isalpha(static_cast<unsigned char>(letter)) != 0;
    };

    return name.size() >= 3 && name.size() <= 15 && std::ranges::all_of(name, isLetter);
}

auto findCalled(const uint32 masterId, const uint32 companionId) -> CCharEntity*
{
    for (auto* PChar : companionutils::GetCalled(masterId))
    {
        if (PChar->id == companionId)
        {
            return PChar;
        }
    }

    return nullptr;
}

// Also while it is still leaving, when its character is yet to be saved
auto isLoggedIn(const uint32 masterId, const uint32 companionId) -> bool
{
    const auto it = calledByMaster.find(masterId);
    if (it == calledByMaster.end())
    {
        return false;
    }

    return std::ranges::any_of(it->second, [&](const CalledCompanion& called)
                               {
                                   return called.session->charID == companionId;
                               });
}

// The database is behind for one that is logged in
void readLive(Companion& companion, const CCharEntity* PChar)
{
    companion.mainJob   = PChar->GetMJob();
    companion.subJob    = PChar->GetSJob();
    companion.mainLevel = PChar->jobs.job[static_cast<uint8>(PChar->GetMJob())];
    companion.subLevel  = PChar->GetSLevel();
    companion.exp       = PChar->jobs.exp[static_cast<uint8>(PChar->GetMJob())];

    for (uint8 slot = 0; slot < kGearSlots; ++slot)
    {
        const auto* PItem    = PChar->getEquip(static_cast<SLOTTYPE>(slot));
        companion.gear[slot] = 0;
        if (PItem != nullptr)
        {
            companion.gear[slot] = PItem->getID();
        }
    }
}

void readSaved(Companion& companion)
{
    const auto levels = db::preparedStmt("SELECT * FROM char_jobs WHERE charid = ?", companion.id);
    FOR_DB_SINGLE_RESULT(levels)
    {
        companion.mainLevel = levels->get<uint8>(kJobColumns[static_cast<uint8>(companion.mainJob)]);
        if (companion.subJob != xi::Job::NONE)
        {
            companion.subLevel = std::min<uint8>(levels->get<uint8>(kJobColumns[static_cast<uint8>(companion.subJob)]), std::max<uint8>(companion.mainLevel / 2, 1));
        }
    }

    const auto exp = db::preparedStmt("SELECT * FROM char_exp WHERE charid = ?", companion.id);
    FOR_DB_SINGLE_RESULT(exp)
    {
        companion.exp = exp->get<uint32>(kJobColumns[static_cast<uint8>(companion.mainJob)]);
    }

    const auto gear = db::preparedStmt("SELECT e.equipslotid, i.itemId FROM char_equip AS e "
                                       "INNER JOIN char_inventory AS i ON i.charid = e.charid AND i.location = e.containerid AND i.slot = e.slotid "
                                       "WHERE e.charid = ? AND e.equipslotid < ?",
                                       companion.id,
                                       kGearSlots);
    FOR_DB_MULTIPLE_RESULTS(gear)
    {
        companion.gear[gear->get<uint8>("equipslotid")] = gear->get<uint16>("itemId");
    }
}

auto find(const uint32 masterId, const uint32 companionId) -> std::optional<Companion>
{
    for (auto& companion : companionutils::LoadAll(masterId))
    {
        if (companion.id == companionId)
        {
            return companion;
        }
    }

    return std::nullopt;
}

// The accounts of companions whose player was deleted
void removeOrphans()
{
    std::vector<uint32> accounts;

    const auto rset = db::preparedStmt("SELECT a.id FROM accounts AS a "
                                       "LEFT JOIN chars AS c ON c.accid = a.id "
                                       "LEFT JOIN char_companions AS p ON p.charid = c.charid "
                                       "WHERE a.login LIKE 'CMP\\_%' AND p.charid IS NULL");
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        accounts.emplace_back(rset->get<uint32>("id"));
    }

    for (const auto id : accounts)
    {
        db::preparedStmt("DELETE FROM accounts WHERE id = ?", id);
    }
}

void insertCompanion(const CCharEntity* PMaster, const std::string& name, const uint8 race, const uint8 face, const xi::Job job)
{
    const auto nextId = [](const auto& rset) -> uint32
    {
        if (!rset || !rset->next())
        {
            throw std::runtime_error("could not find a free id");
        }

        return rset->template get<uint32>("id");
    };

    const auto accountId = nextId(db::preparedStmt("SELECT COALESCE(MAX(id), 0) + 1 AS id FROM accounts"));
    const auto charId    = nextId(db::preparedStmt("SELECT COALESCE(MAX(charid), 0) + 1 AS id FROM chars"));

    // The title and play time skip the first login. A trigger adds the rows of the other tables.
    uint8 titles[sizeof(CCharEntity::m_TitleList)]{};
    addBit(static_cast<uint16>(xi::Title::NewAdventurer), titles, sizeof(titles));

    // Only one character per account can be logged in, so each has its own. No password matches '!'.
    const bool saved =
        db::preparedStmt("INSERT INTO accounts (id, login, password) VALUES (?, ?, '!')", accountId, fmt::format("CMP_{}", accountId)) &&
        db::preparedStmt("INSERT INTO chars (charid, accid, charname, pos_zone, playtime, titles) VALUES (?, ?, ?, ?, 60, ?)", charId, accountId, name, PMaster->getZone(), titles) &&
        db::preparedStmt("INSERT INTO char_look (charid, face, race, size) VALUES (?, ?, ?, 1)", charId, face, race) &&
        db::preparedStmt("INSERT INTO char_stats (charid, mjob, mlvl, hp, mp) VALUES (?, ?, 1, ?, ?)", charId, job, kFull, kFull) &&
        db::preparedStmt("REPLACE INTO char_flags (charid) VALUES (?)", charId) &&
        db::preparedStmt("INSERT INTO char_companions (charid, ownerid) VALUES (?, ?)", charId, PMaster->id);
    if (!saved)
    {
        throw std::runtime_error("could not save the companion");
    }
}

void unlockJob(CCharEntity* PChar, const xi::Job job)
{
    const auto index = static_cast<uint8>(job);
    if (job == xi::Job::NONE || PChar->jobs.job[index] > 0)
    {
        return;
    }

    PChar->jobs.unlocked |= 1 << index;
    PChar->jobs.job[index] = 1;
    charutils::SaveCharJob(PChar, job);
}

// Does what the client's zone-in packets make the server do
auto logIn(CalledCompanion& called, CCharEntity* PMaster) -> CCharEntity*
{
    auto& session = *called.session;

    session.PChar           = charutils::LoadChar(session.charID);
    session.blowfish.status = BLOWFISH_PENDING_ZONE;
    session.shuttingDown    = 0;

    auto* PChar                  = session.PChar.get();
    PChar->PSession              = &session;
    PChar->loc.destination       = PMaster->getZone();
    PChar->loc.p                 = PMaster->loc.p;
    PChar->PInstance             = PMaster->PInstance; // Enters the same copy of an instanced zone
    PChar->m_moghouseID          = 0;
    PChar->jobs.genkai           = PMaster->jobs.genkai;
    PChar->m_LearnedWeaponskills = PMaster->m_LearnedWeaponskills;
    PChar->PAI->PathFind         = std::make_unique<CPathFind>(PChar);
    PChar->PAI->SetController(std::make_unique<CCompanionController>(PChar, PMaster->id));

    GP_CLI_COMMAND_LOGIN login{};
    login.UniqueNo = PChar->id;
    login.process(&session, PChar);

    if (PChar->loc.zone == nullptr)
    {
        return nullptr;
    }

    session.hasSentGameOk = true;
    session.gameOkTime    = timer::now();
    called.lastInParty    = timer::now();

    const auto position = calledByMaster[PMaster->id].size();

    PChar->loc.p = nearPosition(PMaster->loc.p, kArrivalOffset * static_cast<float>(position), static_cast<float>(M_PI));
    if (!PChar->PAI->PathFind->ValidPosition(PChar->loc.p))
    {
        PChar->loc.p = PMaster->loc.p;
    }

    PChar->loc.zone->onEntityMoved(PChar);
    PChar->ReloadPartyInc();

    if (PChar->loc.zone->CanUseMisc(xi::ZoneMisc::Pet))
    {
        if (PChar->shouldPetPersistThroughZoning())
        {
            petutils::SpawnPet(PChar, PChar->petZoningInfo.petID, true);
        }

        PChar->resetPetZoningInfo();
    }

    return PChar;
}

auto startSession(CCharEntity* PMaster, const Companion& companion) -> CCharEntity*
{
    // Party rows hang off this one, so it stays until the companion leaves for good
    const uint8 key[20]{};
    db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", companion.id);
    db::preparedStmt("INSERT INTO accounts_sessions (accid, charid, session_key, server_addr, server_port, client_addr, version_mismatch) "
                     "VALUES (?, ?, ?, 0, 0, 0, 0)",
                     companion.accountId,
                     companion.id,
                     key);

    auto session       = std::make_unique<MapSession>();
    session->scheduler = PMaster->PSession->scheduler;
    session->charID    = companion.id;
    session->accountID = companion.accountId;

    auto& called = calledByMaster[PMaster->id].emplace_back(std::move(session));
    auto* PChar  = logIn(called, PMaster);
    if (PChar == nullptr)
    {
        db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", companion.id);
        calledByMaster[PMaster->id].pop_back();
        return nullptr;
    }

    if (PMaster->PParty == nullptr)
    {
        PMaster->PParty = new CParty(PMaster);
    }

    PMaster->PParty->AddMember(PChar);
    PMaster->PParty->ReloadParty();

    return PChar;
}

void setPosition(const uint32 companionId, const uint8 position)
{
    db::preparedStmt("UPDATE char_companions SET position = ? WHERE charid = ?", position, companionId);
}

// So that one that was away comes at full strength, and standing
void rest(const uint32 companionId)
{
    db::preparedStmt("UPDATE char_stats SET hp = ?, mp = ?, death = 0, zoning = 0 WHERE charid = ?", kFull, kFull, companionId);
    db::preparedStmt("DELETE FROM char_effects WHERE charid = ?", companionId);
}

// It keeps its place in the party, and comes back in the next zone
void leave(CCharEntity* PChar)
{
    // The zone logs it out on its next tick. Between zones, Tick does.
    PChar->loc.destination     = ZONE_NO_DESTINATION;
    PChar->status              = xi::Status::Shutdown;
    PChar->requestedZoneChange = true;
}

auto findItem(const CCharEntity* PChar, const uint16 itemId) -> CItemEquipment*
{
    auto* PItem = PChar->getStorage(xi::Container::Inventory)->FindItem([&](CItem* PCandidate)
                                                                        {
                                                                            return PCandidate->getID() == itemId && !PCandidate->isBusy();
                                                                        });

    return dynamic_cast<CItemEquipment*>(PItem);
}

// charutils::EquipItem refuses without a reason, so this finds it first
auto checkGear(CCharEntity* PChar, const CItemEquipment* PItem, const uint8 slot) -> Result
{
    const auto jobBit = 1U << (static_cast<uint8>(PChar->GetMJob()) - 1);
    if ((PItem->getEquipSlotId() & (1 << slot)) == 0 ||
        (PItem->getJobs() & jobBit) == 0 ||
        PItem->getSuperiorLevel() > PChar->getMod(xi::Mod::SUPERIOR_LEVEL) ||
        !PItem->isEquippableByRace(PChar->look.race))
    {
        return Result::CannotWear;
    }

    if (PItem->getReqLvl() > PChar->GetMLevel())
    {
        return Result::LevelTooLow;
    }

    const auto* PWeapon = dynamic_cast<const CItemWeapon*>(PItem);
    if (slot != SLOT_SUB || PWeapon == nullptr)
    {
        return Result::Ok;
    }

    const auto* PMain  = dynamic_cast<CItemWeapon*>(PChar->getEquip(SLOT_MAIN));
    const bool  isGrip = PWeapon->getSkillType() == xi::SkillType::None;
    if (PMain == nullptr || PMain->isHandToHand() || PMain->isTwoHanded() != isGrip)
    {
        return Result::SlotConflict;
    }

    if (!isGrip && !PChar->hasTrait(xi::Trait::DualWield))
    {
        return Result::NeedsDualWield;
    }

    return Result::Ok;
}

// One item in a transaction of its own, so that a refusal leaves everything else alone
auto handOver(CCharEntity* PGiver, const uint8 slot, CCharEntity* PReceiver) -> std::optional<uint8>
{
    const auto transaction = GearHandoverTransaction::start();
    const auto newSlot     = transaction->move(PGiver, slot, PReceiver);
    if (!newSlot || !transaction->commit())
    {
        return std::nullopt;
    }

    return newSlot;
}

// The inventory slots of everything it wears
auto wornSlots(const CCharEntity* PChar) -> std::vector<uint8>
{
    std::vector<uint8> slots;
    for (uint8 slot = 0; slot < kGearSlots; ++slot)
    {
        if (const auto* PItem = PChar->getEquip(static_cast<SLOTTYPE>(slot)))
        {
            slots.emplace_back(PItem->getSlotID());
        }
    }

    return slots;
}

// Hands over what the companion wore before and doesn't wear now
auto returnTakenOff(CCharEntity* PChar, const std::vector<uint8>& wornBefore, CCharEntity* PMaster) -> bool
{
    const auto wornNow = wornSlots(PChar);

    bool allFit = true;
    for (const auto slot : wornBefore)
    {
        if (!std::ranges::contains(wornNow, slot) && !handOver(PChar, slot, PMaster))
        {
            allFit = false;
        }
    }

    return allFit;
}

void capSkills(CCharEntity* PChar)
{
    for (auto index = static_cast<uint8>(xi::SkillType::HandToHand); index <= static_cast<uint8>(xi::SkillType::Handbell); ++index)
    {
        const auto skill   = static_cast<xi::SkillType>(index);
        const auto mainCap = battleutils::GetMaxSkill(skill, PChar->GetMJob(), PChar->GetMLevel());
        const auto cap     = [&]() -> uint16
        {
            if (mainCap != 0)
            {
                return mainCap;
            }

            return battleutils::GetMaxSkill(skill, PChar->GetSJob(), PChar->GetSLevel());
        }();

        PChar->RealSkills.skill[index] = cap * 10; // In tenths
    }

    charutils::BuildingCharSkillsTable(PChar);
    charutils::BuildingCharWeaponSkills(PChar);
}

// Every spell its jobs and levels could have learned from a scroll. The gambits take the last fitting spell
// as the best one, so the spells go in the order they are learned.
void learnSpells(CCharEntity* PChar, CMobSpellContainer& spells)
{
    // Companions don't use Tabula Rasa
    const auto levelNeeded = [&](CSpell* PSpell, const xi::Job job, const uint8 level) -> Maybe<uint8>
    {
        const auto required         = PSpell->getJob(job);
        const auto needsTwoHourMode = job == xi::Job::SCH && (PSpell->getRequirements() & xi::SpellRequirement::TabulaRasa) != xi::SpellRequirement::None;
        if (job == xi::Job::NONE || needsTwoHourMode || required == 0 || required > level)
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

        const auto asMain = levelNeeded(PSpell, PChar->GetMJob(), PChar->GetMLevel());
        const auto asSub  = [&]() -> Maybe<uint8>
        {
            if ((PSpell->getRequirements() & xi::SpellRequirement::MainJobOnly) != xi::SpellRequirement::None)
            {
                return std::nullopt;
            }

            return levelNeeded(PSpell, PChar->GetSJob(), PChar->GetSLevel());
        }();

        if (asMain || asSub)
        {
            known.emplace_back(std::min(asMain.value_or(kMaxLevel), asSub.value_or(kMaxLevel)), spellId);
        }
    }

    std::ranges::sort(known);

    spells.ClearSpells();
    for (const auto& [level, spellId] : known)
    {
        charutils::addSpell(PChar, static_cast<uint16>(spellId));
        spells.AddSpell(spellId);
    }

    if (PChar->GetMJob() == xi::Job::SMN)
    {
        for (const auto& [level, spellId] : kAvatars)
        {
            if (PChar->GetMLevel() >= level)
            {
                charutils::addSpell(PChar, static_cast<uint16>(spellId));
            }
        }
    }
}

// The rolls that a corsair has from dice
void learnRolls(CCharEntity* PChar)
{
    if (PChar->GetMJob() != xi::Job::COR && PChar->GetSJob() != xi::Job::COR)
    {
        return;
    }

    for (const auto* PAbility : ability::GetAbilities(xi::Job::COR))
    {
        if (PAbility != nullptr && PAbility->hasAddType(xi::AbilityAddType::Learned))
        {
            charutils::addLearnedAbility(PChar, std::to_underlying(PAbility->getID()));
        }
    }

    charutils::BuildingCharAbilityTable(PChar);
}

void chooseWeaponSkills(CCharEntity* PChar, gambits::CGambitsContainer& gambitsContainer)
{
    using namespace gambits;

    gambitsContainer.tp_skills.clear();
    gambitsContainer.tp_trigger = G_TP_TRIGGER::ASAP;
    gambitsContainer.tp_select  = G_SELECT::RANDOM;

    for (auto* PSkill : companionutils::GetUsableWeaponSkills(PChar))
    {
        const auto target = [&]
        {
            if (battleutils::isValidSelfTargetWeaponskill(PSkill->getID()))
            {
                return xi::TargetType::Self;
            }

            return xi::TargetType::Enemy;
        }();

        gambitsContainer.tp_skills.emplace_back(TrustSkill_t{
            G_REACTION::WS,
            PSkill->getID(),
            PSkill->getPrimarySkillchain(),
            PSkill->getSecondarySkillchain(),
            PSkill->getTertiarySkillchain(),
            target,
        });
    }
}

// How many companions the player's merit upgrades allow
auto partyLimit(const CCharEntity* PMaster) -> uint8
{
    const auto rset = db::preparedStmt("SELECT u.`rank` FROM roguelite_upgrades AS u "
                                       "INNER JOIN chars AS c ON c.accid = u.accid "
                                       "WHERE c.charid = ? AND u.upgrade = 'party_size'",
                                       PMaster->id);
    FOR_DB_SINGLE_RESULT(rset)
    {
        return std::min<uint8>(kStartingCompanions + rset->get<uint8>("rank"), kMaxCompanions);
    }

    return kStartingCompanions;
}

// Makes the companion if needed, and changes its jobs
auto readyChosen(const CCharEntity* PMaster, const ChosenCompanion& chosen) -> std::optional<Companion>
{
    const auto findChosen = [&]() -> std::optional<Companion>
    {
        for (auto& companion : companionutils::LoadAll(PMaster->id))
        {
            if (companion.id == chosen.companionId || companion.name == chosen.name)
            {
                return companion;
            }
        }

        return std::nullopt;
    };

    auto companion = findChosen();
    if (!companion)
    {
        const auto result = companionutils::Create(PMaster, chosen.name, chosen.race, chosen.face, chosen.job);

        companion = findChosen();
        if (!companion)
        {
            ShowWarningFmt("companionutils: could not make {}, chosen by {} (result {})", chosen.name, PMaster->getName(), static_cast<uint8>(result));
            return std::nullopt;
        }
    }

    if (chosen.companionId != companion->id)
    {
        db::preparedStmt("UPDATE roguelite_party SET charid = ? WHERE id = ?", companion->id, chosen.rowId);
    }

    const bool otherJobs = companion->mainJob != chosen.job || companion->subJob != chosen.subJob;
    if (otherJobs && !isLoggedIn(PMaster->id, companion->id))
    {
        if (const auto result = companionutils::SetJobs(PMaster, companion->id, chosen.job, chosen.subJob); result != Result::Ok)
        {
            ShowWarningFmt("companionutils: could not change the jobs of {} (result {})", companion->name, static_cast<uint8>(result));
        }
    }

    return companion;
}

// The launcher saves the party for the whole account. Without any rows, only the commands decide.
void applyChosenParty(const CCharEntity* PMaster)
{
    std::vector<ChosenCompanion> party;

    const auto rset = db::preparedStmt("SELECT r.id, r.name, r.race, r.face, r.job, r.subjob, r.position, r.charid FROM roguelite_party AS r "
                                       "INNER JOIN chars AS c ON c.accid = r.accid "
                                       "WHERE c.charid = ? ORDER BY r.position, r.id",
                                       PMaster->id);
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        party.emplace_back(ChosenCompanion{
            .rowId       = rset->get<uint32>("id"),
            .companionId = rset->get<uint32>("charid"),
            .name        = rset->get<std::string>("name"),
            .race        = rset->get<uint8>("race"),
            .face        = rset->get<uint8>("face"),
            .job         = static_cast<xi::Job>(rset->get<uint8>("job")),
            .subJob      = static_cast<xi::Job>(rset->get<uint8>("subjob")),
            .inParty     = rset->get<uint8>("position") > 0,
        });
    }

    if (party.empty())
    {
        return;
    }

    // They belong to whichever character of the account is playing, also after the one before was deleted
    db::preparedStmt("INSERT INTO char_companions (charid, ownerid) "
                     "SELECT c.charid, p.charid FROM chars AS p "
                     "INNER JOIN roguelite_party AS r ON r.accid = p.accid "
                     "INNER JOIN chars AS c ON c.charid = r.charid "
                     "INNER JOIN accounts AS a ON a.id = c.accid "
                     "WHERE p.charid = ? AND a.login LIKE 'CMP\\_%' "
                     "ON DUPLICATE KEY UPDATE ownerid = VALUES(ownerid)",
                     PMaster->id);

    const auto                        limit = partyLimit(PMaster);
    std::unordered_map<uint32, uint8> positions;
    for (const auto& chosen : party)
    {
        const auto companion = readyChosen(PMaster, chosen);
        if (companion && chosen.inParty && positions.size() < limit)
        {
            positions.emplace(companion->id, static_cast<uint8>(positions.size() + 1));
        }
    }

    for (const auto& companion : companionutils::LoadAll(PMaster->id))
    {
        const auto it = positions.find(companion.id);
        if (it == positions.end())
        {
            std::ignore = companionutils::Dismiss(PMaster, companion.id);
            setPosition(companion.id, 0);
            continue;
        }

        if (companion.position == 0 && !isLoggedIn(PMaster->id, companion.id))
        {
            rest(companion.id);
        }

        setPosition(companion.id, it->second);
    }
}

// The same rules as xi.companion.whyNotCall, for a player that just entered a zone
auto canCallParty(const CCharEntity* PMaster) -> bool
{
    if (PMaster->inMogHouse() || PMaster->PBattlefield != nullptr)
    {
        return false;
    }

    return PMaster->PParty == nullptr || (PMaster->PParty->GetLeader() == PMaster && PMaster->PParty->m_PAlliance == nullptr);
}

} // namespace

auto companionutils::GetUsableWeaponSkills(CCharEntity* PChar) -> std::vector<CWeaponSkill*>
{
    std::vector<CWeaponSkill*> skills;

    // Rangers and corsairs stay at a distance, so they use what they shoot with
    const auto* PWeapon = [&]() -> const CItemWeapon*
    {
        const auto* PRanged = dynamic_cast<CItemWeapon*>(PChar->getEquip(SLOT_RANGED));
        const bool  shoots  = PChar->GetMJob() == xi::Job::RNG || PChar->GetMJob() == xi::Job::COR;
        if (shoots && PRanged != nullptr && PRanged->getSkillType() != xi::SkillType::Throwing)
        {
            return PRanged;
        }

        return dynamic_cast<CItemWeapon*>(PChar->m_Weapons[SLOT_MAIN]);
    }();

    if (PWeapon == nullptr || PWeapon->getSkillType() == xi::SkillType::None)
    {
        return skills;
    }

    for (auto* PSkill : battleutils::GetWeaponSkills(static_cast<uint8>(PWeapon->getSkillType())))
    {
        if (charutils::hasWeaponSkill(PChar, PSkill->getID()) && charutils::canUseWeaponSkill(PChar, PSkill->getID()))
        {
            skills.emplace_back(PSkill);
        }
    }

    return skills;
}

auto companionutils::LoadAll(const uint32 masterId) -> std::vector<Companion>
{
    std::vector<Companion> companions;

    const auto rset = db::preparedStmt("SELECT p.charid, p.position, c.accid, c.charname, l.race, l.face, s.mjob, s.sjob FROM char_companions AS p "
                                       "INNER JOIN chars AS c ON c.charid = p.charid "
                                       "INNER JOIN char_look AS l ON l.charid = p.charid "
                                       "INNER JOIN char_stats AS s ON s.charid = p.charid "
                                       "WHERE p.ownerid = ? ORDER BY p.charid",
                                       masterId);
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        companions.emplace_back(Companion{
            .id        = rset->get<uint32>("charid"),
            .accountId = rset->get<uint32>("accid"),
            .name      = rset->get<std::string>("charname"),
            .race      = rset->get<uint8>("race"),
            .face      = rset->get<uint8>("face"),
            .mainJob   = static_cast<xi::Job>(rset->get<uint8>("mjob")),
            .subJob    = static_cast<xi::Job>(rset->get<uint8>("sjob")),
            .position  = rset->get<uint8>("position"),
        });
    }

    for (auto& companion : companions)
    {
        if (const auto* PChar = findCalled(masterId, companion.id))
        {
            readLive(companion, PChar);
        }
        else
        {
            readSaved(companion);
        }
    }

    return companions;
}

auto companionutils::Create(const CCharEntity* PMaster, const std::string& name, const uint8 race, const uint8 face, const xi::Job mainJob) -> Result
{
    if (!nameIsValid(name))
    {
        return Result::InvalidName;
    }

    if (race < static_cast<uint8>(CharRace::HumeMale) || race > static_cast<uint8>(CharRace::Galka) || face > kMaxFace)
    {
        return Result::InvalidLook;
    }

    if (!isPlayableJob(mainJob))
    {
        return Result::InvalidJob;
    }

    removeOrphans();

    if (const auto rset = db::preparedStmt("SELECT charid FROM chars WHERE charname = ? LIMIT 1", name); !rset || rset->rowsCount() > 0)
    {
        return Result::NameTaken;
    }

    const auto created = db::transaction(
        [&]
        {
            insertCompanion(PMaster, name, race, face, mainJob);
        });

    if (!created)
    {
        return Result::Failed;
    }

    const auto rset = db::preparedStmt("SELECT charid FROM chars WHERE charname = ? LIMIT 1", name);
    FOR_DB_SINGLE_RESULT(rset)
    {
        unlockJob(charutils::LoadChar(rset->get<uint32>("charid")).get(), mainJob);
    }

    return Result::Ok;
}

auto companionutils::Remove(const CCharEntity* PMaster, const uint32 companionId) -> Result
{
    const auto companion = find(PMaster->id, companionId);
    if (!companion)
    {
        return Result::NotFound;
    }

    if (isLoggedIn(PMaster->id, companionId))
    {
        return Result::CalledOut;
    }

    if (const auto rset = db::preparedStmt("SELECT itemId FROM char_inventory WHERE charid = ? AND itemId != ? LIMIT 1", companionId, static_cast<uint16>(ITEMID::GIL)); !rset || rset->rowsCount() > 0)
    {
        return Result::WearsGear;
    }

    // Triggers remove the character and all of its rows
    if (!db::preparedStmt("DELETE FROM accounts WHERE id = ?", companion->accountId))
    {
        return Result::Failed;
    }

    return Result::Ok;
}

auto companionutils::SetJobs(const CCharEntity* PMaster, const uint32 companionId, const xi::Job mainJob, const xi::Job subJob) -> Result
{
    if (!isPlayableJob(mainJob) || mainJob == subJob || (subJob != xi::Job::NONE && !isPlayableJob(subJob)))
    {
        return Result::InvalidJob;
    }

    if (!find(PMaster->id, companionId))
    {
        return Result::NotFound;
    }

    if (isLoggedIn(PMaster->id, companionId))
    {
        return Result::CalledOut;
    }

    const auto PLoaded = charutils::LoadChar(companionId);
    auto*      PChar   = PLoaded.get();

    unlockJob(PChar, mainJob);
    unlockJob(PChar, subJob);

    // The packet can't take a support job away
    PChar->SetSJob(static_cast<uint8>(xi::Job::NONE));
    PChar->SetSLevel(0);

    // Keeps the gear of each main job, like the job change menu in a mog house
    GP_CLI_COMMAND_MYROOM_JOB change{};
    change.MainJobIndex    = static_cast<uint8>(mainJob);
    change.SupportJobIndex = static_cast<uint8>(subJob);
    change.process(nullptr, PChar);
    charutils::SaveCharEquip(PChar);

    return Result::Ok;
}

auto companionutils::SetLevel(const CCharEntity* PMaster, const uint32 companionId, const uint8 level) -> Result
{
    if (!find(PMaster->id, companionId))
    {
        return Result::NotFound;
    }

    if (isLoggedIn(PMaster->id, companionId))
    {
        return Result::CalledOut;
    }

    const auto PLoaded = charutils::LoadChar(companionId);
    auto*      PChar   = PLoaded.get();
    const auto job     = PChar->GetMJob();

    PChar->jobs.job[static_cast<uint8>(job)] = std::clamp<uint8>(level, 1, kMaxLevel);
    PChar->jobs.exp[static_cast<uint8>(job)] = 0;

    charutils::RemoveAllEquipMods(PChar);
    PChar->SetMLevel(PChar->jobs.job[static_cast<uint8>(job)]);
    PChar->SetSLevel(PChar->jobs.job[static_cast<uint8>(PChar->GetSJob())]);
    charutils::ApplyAllEquipMods(PChar);
    charutils::CalculateStats(PChar);
    charutils::CheckValidEquipment(PChar);

    charutils::SaveCharJob(PChar, job);
    charutils::SaveCharExp(PChar, job);
    charutils::SaveCharStats(PChar);

    return Result::Ok;
}

auto companionutils::Equip(CCharEntity* PMaster, const uint32 companionId, const uint8 slot, const uint16 itemId) -> Result
{
    if (!find(PMaster->id, companionId))
    {
        return Result::NotFound;
    }

    auto* PChar = findCalled(PMaster->id, companionId);
    if (PChar == nullptr || PChar->loc.zone == nullptr)
    {
        return Result::NotCalled;
    }

    if (slot >= kGearSlots)
    {
        return Result::CannotWear;
    }

    const auto* PCarried = findItem(PChar, itemId);
    const auto* PItem    = PCarried;
    if (PItem == nullptr)
    {
        PItem = findItem(PMaster, itemId);
    }

    if (PItem == nullptr)
    {
        return Result::ItemMissing;
    }

    if (const auto result = checkGear(PChar, PItem, slot); result != Result::Ok)
    {
        return result;
    }

    const auto wornBefore = wornSlots(PChar);
    const auto itemSlot   = [&]() -> std::optional<uint8>
    {
        if (PCarried != nullptr)
        {
            return PCarried->getSlotID();
        }

        return handOver(PMaster, PItem->getSlotID(), PChar);
    }();

    if (!itemSlot)
    {
        return Result::InventoryFull;
    }

    charutils::EquipItem(PChar, *itemSlot, slot, xi::Container::Inventory);
    charutils::SaveCharEquip(PChar);

    const auto* PWorn = PChar->getEquip(static_cast<SLOTTYPE>(slot));
    if (PWorn == nullptr || PWorn->getSlotID() != *itemSlot)
    {
        // In the middle of a shot or weapon skill, for example
        handOver(PChar, *itemSlot, PMaster);
        return Result::Failed;
    }

    // What doesn't fit stays in the companion's bag
    std::ignore = returnTakenOff(PChar, wornBefore, PMaster);

    return Result::Ok;
}

auto companionutils::Unequip(CCharEntity* PMaster, const uint32 companionId, const uint8 slot) -> Result
{
    if (!find(PMaster->id, companionId))
    {
        return Result::NotFound;
    }

    auto* PChar = findCalled(PMaster->id, companionId);
    if (PChar == nullptr || PChar->loc.zone == nullptr)
    {
        return Result::NotCalled;
    }

    if (slot >= kGearSlots || PChar->getEquip(static_cast<SLOTTYPE>(slot)) == nullptr)
    {
        return Result::SlotEmpty;
    }

    if (PMaster->getStorage(xi::Container::Inventory)->GetFreeSlotsCount() == 0)
    {
        return Result::InventoryFull;
    }

    const auto wornBefore = wornSlots(PChar);
    charutils::EquipItem(PChar, 0, slot, xi::Container::Inventory);
    charutils::SaveCharEquip(PChar);

    if (!returnTakenOff(PChar, wornBefore, PMaster))
    {
        return Result::InventoryFull;
    }

    return Result::Ok;
}

auto companionutils::Strip(CCharEntity* PMaster, const uint32 companionId) -> Result
{
    for (uint8 slot = 0; slot < kGearSlots; ++slot)
    {
        const auto result = Unequip(PMaster, companionId, slot);
        if (result != Result::Ok && result != Result::SlotEmpty)
        {
            return result;
        }
    }

    // Gear of its other jobs
    auto*       PChar = findCalled(PMaster->id, companionId);
    const auto* PBag  = PChar->getStorage(xi::Container::Inventory);
    for (uint8 slot = 1; slot <= PBag->GetSize(); ++slot)
    {
        while (PBag->GetItem(slot) != nullptr)
        {
            if (!handOver(PChar, slot, PMaster))
            {
                return Result::InventoryFull;
            }
        }
    }

    return Result::Ok;
}

auto companionutils::Call(CCharEntity* PMaster, const uint32 companionId) -> CCharEntity*
{
    const auto companion = find(PMaster->id, companionId);
    if (!companion || PMaster->loc.zone == nullptr)
    {
        return nullptr;
    }

    if (isLoggedIn(PMaster->id, companionId))
    {
        return nullptr;
    }

    rest(companionId);

    auto* PChar = startSession(PMaster, *companion);
    if (PChar != nullptr)
    {
        db::preparedStmt("UPDATE char_companions SET position = (SELECT COALESCE(MAX(o.position), 0) + 1 FROM char_companions AS o WHERE o.ownerid = ?) WHERE charid = ?", PMaster->id, companionId);
    }

    return PChar;
}

auto companionutils::Dismiss(const CCharEntity* PMaster, const uint32 companionId) -> bool
{
    auto* PChar = findCalled(PMaster->id, companionId);
    if (PChar == nullptr)
    {
        return false;
    }

    setPosition(companionId, 0);
    leave(PChar);
    return true;
}

auto companionutils::IsCompanion(const CBaseEntity* PEntity) -> bool
{
    return PEntity != nullptr && PEntity->objtype == TYPE_PC && PEntity->PAI != nullptr && dynamic_cast<CCompanionController*>(PEntity->PAI->GetController()) != nullptr;
}

auto companionutils::ListedZone(const uint32 charId, const xi::ZoneId zone) -> xi::ZoneId
{
    for (const auto& [masterId, companions] : calledByMaster)
    {
        if (!isLoggedIn(masterId, charId))
        {
            continue;
        }

        if (const auto* PMaster = zoneutils::GetChar(masterId))
        {
            return PMaster->getZone();
        }

        return zone;
    }

    return zone;
}

auto companionutils::GetCalled(const uint32 masterId) -> std::vector<CCharEntity*>
{
    std::vector<CCharEntity*> companions;

    const auto it = calledByMaster.find(masterId);
    if (it == calledByMaster.end())
    {
        return companions;
    }

    for (const auto& called : it->second)
    {
        auto* PChar = called.session->PChar.get();
        if (PChar != nullptr && PChar->status != xi::Status::Shutdown && called.session->shuttingDown != 1)
        {
            companions.emplace_back(PChar);
        }
    }

    return companions;
}

void companionutils::Prepare(CCharEntity* PChar, CCompanionController& controller)
{
    capSkills(PChar);
    learnSpells(PChar, *controller.GetSpells());
    learnRolls(PChar);

    auto& gambitsContainer = *controller.GetGambits();
    gambitsContainer.RemoveAllGambits();
    chooseWeaponSkills(PChar, gambitsContainer);

    luautils::callGlobal<void>("xi.companion.tactics.set", PChar);
}

void companionutils::Restore(const uint32 masterId)
{
    for (auto* PChar : GetCalled(masterId))
    {
        if (PChar->loc.zone == nullptr)
        {
            continue;
        }

        if (PChar->isDead())
        {
            PChar->m_hasRaise = 1;
            PChar->Raise();
        }

        PChar->health.hp = PChar->GetMaxHP();
        PChar->health.mp = PChar->GetMaxMP();
        PChar->updatemask |= UPDATE_HP;
    }
}

void companionutils::Tick(CCharEntity* PMaster)
{
    const auto it = calledByMaster.find(PMaster->id);
    if (it == calledByMaster.end() || PMaster->loc.zone == nullptr || !PMaster->PSession->hasLoadedZone())
    {
        return;
    }

    for (auto& called : it->second)
    {
        auto* PChar = called.session->PChar.get();
        if (PChar->status == xi::Status::Shutdown || called.session->shuttingDown == 1)
        {
            continue;
        }

        if (PChar->loc.zone == nullptr)
        {
            logIn(called, PMaster);
            continue;
        }

        const bool together = PMaster->PParty != nullptr && PChar->PParty == PMaster->PParty;
        if (together || PChar->loc.zone != PMaster->loc.zone)
        {
            called.lastInParty = timer::now();
        }
        else if (timer::now() - called.lastInParty > kLeavePartyAfter)
        {
            // Left the party, or the player did
            leave(PChar);
        }
    }

    std::erase_if(it->second, [](const CalledCompanion& called)
                  {
                      const auto* PChar = called.session->PChar.get();
                      const bool  gone  = PChar->loc.zone == nullptr && (called.session->shuttingDown == 1 || PChar->status == xi::Status::Shutdown);
                      if (gone)
                      {
                          db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", called.session->charID);
                      }

                      return gone;
                  });

    if (it->second.empty())
    {
        calledByMaster.erase(it);
    }
}

void companionutils::EnterZone(CCharEntity* PMaster)
{
    if (!settings::get<bool>("main.ENABLE_COMPANIONS"))
    {
        return;
    }

    applyChosenParty(PMaster);

    if (!canCallParty(PMaster))
    {
        return;
    }

    auto companions = LoadAll(PMaster->id);
    std::erase_if(companions, [&](const Companion& companion)
                  {
                      return companion.position == 0 || isLoggedIn(PMaster->id, companion.id);
                  });
    std::ranges::sort(companions, {}, &Companion::position);

    for (const auto& companion : companions)
    {
        const bool isFull = PMaster->PParty != nullptr && PMaster->PParty->IsFull();
        if (isFull || GetCalled(PMaster->id).size() >= settings::get<uint8>("main.COMPANION_PARTY_LIMIT"))
        {
            return;
        }

        startSession(PMaster, companion);
    }
}

void companionutils::LogOut(const uint32 masterId)
{
    const auto it = calledByMaster.find(masterId);
    if (it == calledByMaster.end())
    {
        return;
    }

    for (const auto& called : it->second)
    {
        auto* PChar = called.session->PChar.get();
        if (PChar->loc.zone != nullptr)
        {
            PChar->status = xi::Status::Shutdown;
            charutils::removeCharFromZone(PChar);
        }

        db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", called.session->charID);
    }

    calledByMaster.erase(it);
}

void companionutils::LogOutAll()
{
    while (!calledByMaster.empty())
    {
        LogOut(calledByMaster.begin()->first);
    }
}
