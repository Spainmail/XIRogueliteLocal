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

#include "rogueliteutils.h"

#include "common/database.h"

#include "entities/char_entity.h"

void rogueliteutils::AddJobPoints(const CCharEntity* PChar, const xi::Job job, const uint32 points)
{
    db::preparedStmt("INSERT INTO roguelite_jobs (accid, job, points) VALUES (?, ?, ?) "
                     "ON DUPLICATE KEY UPDATE points = points + VALUES(points)",
                     PChar->accid,
                     static_cast<uint8>(job),
                     points);
}

void rogueliteutils::AddMerits(const CCharEntity* PChar, const uint32 merits)
{
    db::preparedStmt("INSERT INTO roguelite_merits (accid, merits) VALUES (?, ?) "
                     "ON DUPLICATE KEY UPDATE merits = merits + VALUES(merits)",
                     PChar->accid,
                     merits);
}

auto rogueliteutils::GetMerits(const CCharEntity* PChar) -> Maybe<uint32>
{
    const auto rset = db::preparedStmt("SELECT merits FROM roguelite_merits WHERE accid = ? LIMIT 1", PChar->accid);
    if (rset && rset->rowsCount() && rset->next())
    {
        return rset->get<uint32>("merits");
    }

    return std::nullopt;
}

auto rogueliteutils::GetUpgrades(const CCharEntity* PChar) -> HashMap<std::string, uint8>
{
    HashMap<std::string, uint8> upgrades;

    const auto rset = db::preparedStmt("SELECT upgrade, `rank` FROM roguelite_upgrades WHERE accid = ?", PChar->accid);
    while (rset && rset->next())
    {
        upgrades[rset->get<std::string>("upgrade")] = rset->get<uint8>("rank");
    }

    return upgrades;
}

auto rogueliteutils::UseUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool
{
    const auto rset = db::preparedStmt("DELETE FROM roguelite_upgrades WHERE accid = ? AND upgrade = ?", PChar->accid, upgrade);

    return rset && rset->rowsAffected() > 0;
}
