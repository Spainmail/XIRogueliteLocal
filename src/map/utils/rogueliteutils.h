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

#pragma once

#include "common/cbasetypes.h"
#include "common/types/hash_map.h"
#include "common/types/maybe.h"

#include "data/enums/job.h"

#include <string>
#include <utility>
#include <vector>

class CCharEntity;

// What an account keeps between roguelite runs. The launcher sells upgrades from the same tables while the
// server runs, so amounts are only ever added to, never written back. See docs/roguelite_upgrades.md
namespace rogueliteutils
{

void AddJobPoints(const CCharEntity* PChar, xi::Job job, uint32 points);
void AddMerits(const CCharEntity* PChar, uint32 merits);

// Nothing if the account has never earned any
auto GetMerits(const CCharEntity* PChar) -> Maybe<uint32>;

// Purchased merit upgrades by their id in data/roguelite/rules.json, with their rank
auto GetUpgrades(const CCharEntity* PChar) -> HashMap<std::string, uint8>;

// Jobs that the account can play: those everyone starts with, and those that were bought
auto GetJobs(const CCharEntity* PChar) -> std::vector<xi::Job>;

struct JobBonus
{
    xi::Job                           job{};
    uint8                             level{};
    bool                              support{}; // Bought for use as a support job
    HashMap<std::string, int32>       effects;   // Value by name. Something without a number has 1
    HashMap<std::string, std::string> units;     // Such as %, by name. Not everything has one
};

// Purchased level bonuses of all jobs, with what they do from data/roguelite/jobs
auto GetBonuses(const CCharEntity* PChar) -> std::vector<JobBonus>;

struct JobSkill
{
    xi::Job                  job{};
    std::string              name;
    std::string              start; // Rank without upgrades, such as B+
    std::vector<std::string> ranks; // Bought ranks, in order
};

// Purchased skill ranks of all jobs
auto GetSkills(const CCharEntity* PChar) -> std::vector<JobSkill>;

struct JobAbility
{
    xi::Job     job{};
    std::string name;
    bool        support{}; // Bought for use as a support job
    uint8       level{};   // Learned at
};

// Abilities of all jobs that were bought for a lower level
auto GetAbilities(const CCharEntity* PChar) -> std::vector<JobAbility>;

// Adds something that can't be bought, such as the first win of a chapter. Returns false if the account has it already
auto AddUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool;

// Main and support job that the launcher chose for the next run while the game was open. They are read only once
auto TakeJobs(uint32 charId) -> Maybe<std::pair<xi::Job, xi::Job>>;

// Uses up an upgrade that lasts for one run. Returns false if the account doesn't own it
auto UseUpgrade(const CCharEntity* PChar, const std::string& upgrade) -> bool;

} // namespace rogueliteutils
