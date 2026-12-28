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

#include "companioncharutils.h"

#include "common/database.h"
#include "common/logging.h"

#include "ai/ai_container.h"
#include "ai/controllers/companion_controller.h"
#include "ai/helpers/pathfind.h"
#include "charutils.h"
#include "data/enums/title.h"
#include "entities/char_entity.h"
#include "map_session.h"
#include "packets/c2s/0x00a_login.h"
#include "party.h"
#include "zone.h"
#include "zoneutils.h"

#include <array>
#include <memory>
#include <unordered_map>
#include <vector>

namespace
{

using Sessions = std::vector<std::unique_ptr<MapSession>>;

std::unordered_map<uint32, Sessions> sessions; // by the player's character id

// The jobs unlocked from the start, by job id
constexpr auto kSetLevel = std::to_array<db::Query>({
    "UPDATE char_jobs SET war = ? WHERE charid = ?",
    "UPDATE char_jobs SET mnk = ? WHERE charid = ?",
    "UPDATE char_jobs SET whm = ? WHERE charid = ?",
    "UPDATE char_jobs SET blm = ? WHERE charid = ?",
    "UPDATE char_jobs SET rdm = ? WHERE charid = ?",
    "UPDATE char_jobs SET thf = ? WHERE charid = ?",
});

struct Ids
{
    uint32 account{};
    uint32 character{};
};

auto find(const std::string& name) -> Ids
{
    const auto rset = db::preparedStmt("SELECT accid, charid FROM chars WHERE charname = ? LIMIT 1", name);
    FOR_DB_SINGLE_RESULT(rset)
    {
        return { .account = rset->get<uint32>("accid"), .character = rset->get<uint32>("charid") };
    }

    return {};
}

auto create(const std::string& name, const uint8 race, const uint8 face, const xi::Job job, const uint8 level, const xi::ZoneId zoneId) -> Ids
{
    Ids ids{};

    const auto created = db::transaction(
        [&]
        {
            const auto accounts = db::preparedStmt("SELECT COALESCE(MAX(id), 0) + 1 AS id FROM accounts");
            FOR_DB_SINGLE_RESULT(accounts)
            {
                ids.account = accounts->get<uint32>("id");
            }

            const auto chars = db::preparedStmt("SELECT COALESCE(MAX(charid), 0) + 1 AS id FROM chars");
            FOR_DB_SINGLE_RESULT(chars)
            {
                ids.character = chars->get<uint32>("id");
            }

            // An account of its own, since only one character per account can be logged in. No password matches '!'
            db::preparedStmt("INSERT INTO accounts (id, login, password) VALUES (?, ?, '!')", ids.account, fmt::format("CMP_{}", ids.account));

            // The title and play time skip the first login. A trigger adds the rows of the other tables
            uint8 titles[sizeof(CCharEntity::m_TitleList)]{};
            addBit(static_cast<uint16>(xi::Title::NewAdventurer), titles, sizeof(titles));
            db::preparedStmt("INSERT INTO chars (charid, accid, charname, pos_zone, playtime, titles) VALUES (?, ?, ?, ?, 60, ?)", ids.character, ids.account, name, zoneId, titles);
            db::preparedStmt("INSERT INTO char_look (charid, face, race, size) VALUES (?, ?, ?, 1)", ids.character, face, race);
            db::preparedStmt("INSERT INTO char_stats (charid, mjob, mlvl, hp, mp) VALUES (?, ?, ?, 9999, 9999)", ids.character, job, level);
            db::preparedStmt("INSERT INTO char_flags (charid) VALUES (?)", ids.character);
        });

    if (!created)
    {
        return {};
    }

    return ids;
}

// Does what the client's zone-in packets make the server do
auto logIn(MapSession& session, const CCharEntity* PMaster) -> CCharEntity*
{
    session.PChar           = charutils::LoadChar(session.charID);
    session.blowfish.status = BLOWFISH_PENDING_ZONE;
    session.shuttingDown    = 0;
    auto* PChar             = session.PChar.get();
    PChar->PSession         = &session;
    PChar->loc.destination  = PMaster->getZone();
    PChar->loc.p            = PMaster->loc.p;
    PChar->m_moghouseID     = 0;
    PChar->PAI->PathFind    = std::make_unique<CPathFind>(PChar);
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

    PChar->loc.p = PMaster->loc.p;
    PChar->loc.zone->onEntityMoved(PChar);
    PChar->ReloadPartyInc();

    return PChar;
}

} // namespace

namespace companioncharutils
{

auto Call(CCharEntity* PMaster, const std::string& name, const uint8 race, const uint8 face, const xi::Job job, const uint8 level) -> CCharEntity*
{
    if (job < xi::Job::WAR || job > xi::Job::THF)
    {
        return nullptr;
    }

    const auto ids = [&]
    {
        const auto known = find(name);
        if (known.character != 0)
        {
            return known;
        }

        return create(name, race, face, job, level, PMaster->getZone());
    }();

    if (ids.character == 0 || zoneutils::GetChar(ids.character) != nullptr)
    {
        return nullptr;
    }

    const auto jobIndex = static_cast<std::size_t>(job) - static_cast<std::size_t>(xi::Job::WAR);
    db::preparedStmt(db::selected(kSetLevel[jobIndex]), level, ids.character);

    // Party rows hang off this one, so it stays until the companion leaves for good
    const uint8 key[20]{};
    db::preparedStmt("INSERT INTO accounts_sessions (accid, charid, session_key, server_addr, server_port, client_addr, version_mismatch) "
                     "VALUES (?, ?, ?, 0, 0, 0, 0) ON DUPLICATE KEY UPDATE charid = charid",
                     ids.account,
                     ids.character,
                     key);

    auto session       = std::make_unique<MapSession>();
    session->scheduler = PMaster->PSession->scheduler;
    session->charID    = ids.character;
    session->accountID = ids.account;

    auto* PChar = logIn(*session, PMaster);
    sessions[PMaster->id].emplace_back(std::move(session));
    if (PChar == nullptr)
    {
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

void Tick(CCharEntity* PMaster)
{
    const auto it = sessions.find(PMaster->id);
    if (it == sessions.end() || !PMaster->PSession->hasLoadedZone())
    {
        return;
    }

    std::erase_if(it->second,
                  [&](const auto& session)
                  {
                      if (session->PChar && session->PChar->loc.zone != nullptr)
                      {
                          return false;
                      }

                      if (session->shuttingDown == 1)
                      {
                          db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", session->charID);
                          return true;
                      }

                      logIn(*session, PMaster);
                      return false;
                  });

    if (it->second.empty())
    {
        sessions.erase(it);
    }
}

void DismissAll(const uint32 masterId)
{
    const auto it = sessions.find(masterId);
    if (it == sessions.end())
    {
        return;
    }

    for (const auto& session : it->second)
    {
        auto* PChar = session->PChar.get();
        if (PChar->loc.zone != nullptr)
        {
            PChar->status = xi::Status::Shutdown;
            charutils::removeCharFromZone(PChar);
        }

        db::preparedStmt("DELETE FROM accounts_sessions WHERE charid = ?", session->charID);
    }

    sessions.erase(it);
}

void Shutdown()
{
    while (!sessions.empty())
    {
        DismissAll(sessions.begin()->first);
    }
}

} // namespace companioncharutils
