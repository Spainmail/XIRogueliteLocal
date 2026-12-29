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
#include "common/logging.h"

#include "entities/char_entity.h"

#include <nlohmann/json.hpp>

#include <filesystem>
#include <fstream>

namespace
{

using Effects = HashMap<std::string, int32>;

// What the entry of each level does, by job
auto loadJobEffects() -> HashMap<uint8, HashMap<uint8, Effects>>
{
    HashMap<uint8, HashMap<uint8, Effects>> jobs;

    std::error_code error;
    for (const auto& file : std::filesystem::directory_iterator("data/roguelite/jobs", error))
    {
        std::ifstream stream(file.path());
        const auto    job = nlohmann::json::parse(stream, nullptr, false);
        if (job.is_discarded())
        {
            ShowErrorFmt("rogueliteutils: {} is not valid JSON", file.path().string());
            continue;
        }

        // Jobs without a list yet have none
        if (!job.contains("bonuses") || !job["bonuses"].is_array())
        {
            continue;
        }

        auto& levels = jobs[job["id"].get<uint8>()];
        for (const auto& bonus : job["bonuses"])
        {
            auto& effects = levels[bonus["level"].get<uint8>()];
            for (const auto* key : { "ability", "trait" })
            {
                if (bonus.contains(key))
                {
                    effects[bonus[key].get<std::string>()] = 1;
                }
            }

            if (bonus.contains("effects"))
            {
                for (const auto& effect : bonus["effects"])
                {
                    effects[effect["name"].get<std::string>()] = effect["value"].get<int32>();
                }
            }
        }
    }

    if (error)
    {
        ShowErrorFmt("rogueliteutils: Could not read data/roguelite/jobs: {}", error.message());
    }

    return jobs;
}

} // namespace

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

auto rogueliteutils::GetBonuses(const CCharEntity* PChar) -> std::vector<JobBonus>
{
    static const auto jobEffects = loadJobEffects();

    std::vector<JobBonus> bonuses;

    const auto rset = db::preparedStmt("SELECT job, level, support FROM roguelite_bonuses WHERE accid = ?", PChar->accid);
    while (rset && rset->next())
    {
        const auto job   = rset->get<uint8>("job");
        const auto level = rset->get<uint8>("level");

        const auto levels = jobEffects.find(job);
        if (levels == jobEffects.end())
        {
            continue;
        }

        const auto effects = levels->second.find(level);
        if (effects == levels->second.end())
        {
            continue;
        }

        bonuses.emplace_back(JobBonus{
            .job     = static_cast<xi::Job>(job),
            .level   = level,
            .support = rset->get<uint8>("support") != 0,
            .effects = effects->second,
        });
    }

    return bonuses;
}

auto rogueliteutils::UseUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool
{
    const auto rset = db::preparedStmt("DELETE FROM roguelite_upgrades WHERE accid = ? AND upgrade = ?", PChar->accid, upgrade);

    return rset && rset->rowsAffected() > 0;
}
