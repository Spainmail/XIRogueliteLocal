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

#include <algorithm>
#include <filesystem>
#include <fstream>

namespace
{

// What the launcher writes: main job + 256 * support job
constexpr auto   kJobsVar = "[Run]Jobs";
constexpr uint32 kLastJob = std::to_underlying(xi::Job::RUN);

using Effects = HashMap<std::string, int32>;
using Units   = HashMap<std::string, std::string>;

// What a job sells in steps: a skill or an ability
struct Steps
{
    std::string              start; // Rank of a skill
    std::vector<std::string> ranks;
    std::vector<uint8>       levels;
};

// A file of data/roguelite/jobs
struct JobData
{
    bool                        isStarter{}; // Everyone has it from the beginning
    HashMap<uint8, Effects>     levels;      // What the entry of each level does
    Units                       units;       // By name, for those that have one
    HashMap<std::string, Steps> skills;      // By name
    HashMap<std::string, Steps> abilities;   // By name
};

auto readUnits(const nlohmann::json& bonuses) -> Units
{
    Units units;
    for (const auto& bonus : bonuses)
    {
        if (!bonus.contains("effects"))
        {
            continue;
        }

        for (const auto& effect : bonus["effects"])
        {
            if (effect.contains("unit"))
            {
                units[effect["name"].get<std::string>()] = effect["unit"].get<std::string>();
            }
        }
    }

    return units;
}

auto readLevels(const nlohmann::json& bonuses) -> HashMap<uint8, Effects>
{
    HashMap<uint8, Effects> levels;
    for (const auto& bonus : bonuses)
    {
        auto& effects = levels[bonus["level"].get<uint8>()];

        // One more rank of a trait that has several
        const auto* named = bonus.contains("rank") ? "rank" : "trait";
        for (const auto* key : { "ability", named })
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

    return levels;
}

auto readSteps(const nlohmann::json& entries) -> HashMap<std::string, Steps>
{
    HashMap<std::string, Steps> all;
    for (const auto& entry : entries)
    {
        auto& steps = all[entry["name"].get<std::string>()];
        steps.start = entry.value("rank", "");
        for (const auto& step : entry["steps"])
        {
            if (step.contains("rank"))
            {
                steps.ranks.emplace_back(step["rank"].get<std::string>());
            }

            if (step.contains("level"))
            {
                steps.levels.emplace_back(step["level"].get<uint8>());
            }
        }
    }

    return all;
}

auto loadJobs() -> HashMap<uint8, JobData>
{
    HashMap<uint8, JobData> jobs;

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
        const auto has = [&](const char* key)
        {
            return job.contains(key) && job[key].is_array();
        };

        auto& data     = jobs[job["id"].get<uint8>()];
        data.isStarter = job.value("starter", false);
        if (has("bonuses"))
        {
            data.levels = readLevels(job["bonuses"]);
            data.units  = readUnits(job["bonuses"]);
        }

        if (has("skills"))
        {
            data.skills = readSteps(job["skills"]);
        }

        if (has("abilities"))
        {
            data.abilities = readSteps(job["abilities"]);
        }
    }

    if (error)
    {
        ShowErrorFmt("rogueliteutils: Could not read data/roguelite/jobs: {}", error.message());
    }

    return jobs;
}

auto allJobs() -> const HashMap<uint8, JobData>&
{
    static const auto jobs = loadJobs();

    return jobs;
}

auto jobData(const uint8 job) -> const JobData&
{
    static const JobData kNothing;

    const auto& jobs = allJobs();
    const auto  data = jobs.find(job);
    if (data == jobs.end())
    {
        return kNothing;
    }

    return data->second;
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

auto rogueliteutils::GetJobs(const CCharEntity* PChar) -> std::vector<xi::Job>
{
    std::vector<xi::Job> jobs;
    for (const auto& [job, data] : allJobs())
    {
        if (data.isStarter)
        {
            jobs.emplace_back(static_cast<xi::Job>(job));
        }
    }

    const auto rset = db::preparedStmt("SELECT job FROM roguelite_jobs WHERE accid = ? AND unlocked = 1", PChar->accid);
    FOR_DB_MULTIPLE_RESULTS(rset)
    {
        jobs.emplace_back(static_cast<xi::Job>(rset->get<uint8>("job")));
    }

    return jobs;
}

auto rogueliteutils::GetBonuses(const CCharEntity* PChar) -> std::vector<JobBonus>
{
    std::vector<JobBonus> bonuses;

    const auto rset = db::preparedStmt("SELECT job, level, support FROM roguelite_bonuses WHERE accid = ?", PChar->accid);
    while (rset && rset->next())
    {
        const auto job   = rset->get<uint8>("job");
        const auto level = rset->get<uint8>("level");

        const auto& data    = jobData(job);
        const auto& levels  = data.levels;
        const auto  effects = levels.find(level);
        if (effects == levels.end())
        {
            continue;
        }

        bonuses.emplace_back(JobBonus{
            .job     = static_cast<xi::Job>(job),
            .level   = level,
            .support = rset->get<uint8>("support") != 0,
            .effects = effects->second,
            .units   = data.units,
        });
    }

    return bonuses;
}

auto rogueliteutils::GetSkills(const CCharEntity* PChar) -> std::vector<JobSkill>
{
    std::vector<JobSkill> skills;

    const auto rset = db::preparedStmt("SELECT job, skill, steps FROM roguelite_skills WHERE accid = ?", PChar->accid);
    while (rset && rset->next())
    {
        const auto  job   = rset->get<uint8>("job");
        const auto  name  = rset->get<std::string>("skill");
        const auto& known = jobData(job).skills;
        const auto  skill = known.find(name);
        if (skill == known.end())
        {
            continue;
        }

        const auto& ranks  = skill->second.ranks;
        const auto  bought = std::min<std::size_t>(rset->get<uint8>("steps"), ranks.size());
        skills.emplace_back(JobSkill{
            .job   = static_cast<xi::Job>(job),
            .name  = name,
            .start = skill->second.start,
            .ranks = { ranks.begin(), ranks.begin() + bought },
        });
    }

    return skills;
}

auto rogueliteutils::GetAbilities(const CCharEntity* PChar) -> std::vector<JobAbility>
{
    std::vector<JobAbility> abilities;

    const auto rset = db::preparedStmt("SELECT job, ability, support, steps FROM roguelite_abilities WHERE accid = ?", PChar->accid);
    while (rset && rset->next())
    {
        const auto  job     = rset->get<uint8>("job");
        const auto  name    = rset->get<std::string>("ability");
        const auto& known   = jobData(job).abilities;
        const auto  ability = known.find(name);
        if (ability == known.end())
        {
            continue;
        }

        const auto& levels = ability->second.levels;
        const auto  bought = std::min<std::size_t>(rset->get<uint8>("steps"), levels.size());
        if (bought == 0)
        {
            continue;
        }

        abilities.emplace_back(JobAbility{
            .job     = static_cast<xi::Job>(job),
            .name    = name,
            .support = rset->get<uint8>("support") != 0,
            .level   = levels[bought - 1],
        });
    }

    return abilities;
}

auto rogueliteutils::AddUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool
{
    const auto rset = db::preparedStmt("INSERT IGNORE INTO roguelite_upgrades (accid, upgrade) VALUES (?, ?)", PChar->accid, upgrade);

    return rset && rset->rowsAffected() > 0;
}

auto rogueliteutils::TakeJobs(const uint32 charId) -> Maybe<std::pair<xi::Job, xi::Job>>
{
    // Not through the variables in memory, which don't see what the launcher writes
    const auto rset = db::preparedStmt("SELECT value FROM char_vars WHERE charid = ? AND varname = ?", charId, kJobsVar);
    if (!rset || !rset->next())
    {
        return std::nullopt;
    }

    const auto value = rset->get<uint32>("value");
    db::preparedStmt("DELETE FROM char_vars WHERE charid = ? AND varname = ?", charId, kJobsVar);

    const auto mainJob = value % 256;
    const auto subJob  = value / 256;
    if (mainJob == 0 || mainJob > kLastJob || subJob > kLastJob || mainJob == subJob)
    {
        ShowWarningFmt("rogueliteutils: {} is no choice of jobs for character {}", value, charId);
        return std::nullopt;
    }

    return std::pair{ static_cast<xi::Job>(mainJob), static_cast<xi::Job>(subJob) };
}

auto rogueliteutils::UseUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool
{
    const auto rset = db::preparedStmt("DELETE FROM roguelite_upgrades WHERE accid = ? AND upgrade = ?", PChar->accid, upgrade);

    return rset && rset->rowsAffected() > 0;
}
