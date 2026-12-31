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

#include "persist_batch.h"

#include <algorithm>
#include <atomic>
#include <unordered_map>

#include "entities/char_entity.h"
#include "status_effect_container.h"
#include "utils/charutils.h"
#include "utils/zoneutils.h"
#include "zone.h"

#include <common/database.h>
#include <common/synchronized.h>
#include <common/tracy.h>

namespace
{

// Characters already updated by teardown, with the number of the batch that did it. Only sweeps that were collected
// before it are outdated. Held for the duration of any write so sweeps and teardowns can't interleave.
Synchronized<std::unordered_map<uint32, uint32>> flushedAtTeardown;

void writeRows(const PersistBatch& batch)
{
    charutils::SaveCharPositions(batch.positions);
    effects::SaveEffectRows(batch.replaceEffectsFor, batch.effectRows);
    charutils::SaveCharEquips(batch.replaceEquipFor, batch.equipRows);
    charutils::SaveCharAppearances(batch.appearances);
    charutils::PersistCharVars(batch.charVars);
}

} // namespace

void PersistBatch::add(CCharEntity* PChar, const IsLogout logout)
{
    const auto pending = PChar->persist();
    PChar->clearPersist(pending);

    if ((pending & CharPersist::Position) != CharPersist::None)
    {
        positions.push_back({
            .charid   = PChar->id,
            .rotation = PChar->loc.p.rotation,
            .x        = PChar->loc.p.x,
            .y        = PChar->loc.p.y,
            .z        = PChar->loc.p.z,
            .boundary = PChar->loc.boundary,
        });
    }

    if ((pending & CharPersist::Effects) != CharPersist::None)
    {
        replaceEffectsFor.push_back(PChar->id);

        const auto rows = PChar->StatusEffectContainer->BuildPersistRows(logout);
        effectRows.insert(effectRows.end(), rows.begin(), rows.end());
    }

    if ((pending & CharPersist::Equip) != CharPersist::None)
    {
        replaceEquipFor.push_back(PChar->id);

        const auto slots = charutils::BuildCharEquipSlots(PChar);
        equipRows.insert(equipRows.end(), slots.begin(), slots.end());
    }

    if ((pending & CharPersist::Look) != CharPersist::None)
    {
        appearances.push_back(charutils::BuildCharAppearance(PChar));
    }

    PChar->takeCharVarChanges(charVars);
}

void PersistBatch::write()
{
    TracyZoneScoped;

    flushedAtTeardown.write(
        [this](std::unordered_map<uint32, uint32>& flushed)
        {
            if (!flushed.empty())
            {
                const auto dropKey = [&](const uint32 charid)
                {
                    const auto entry = flushed.find(charid);

                    return entry != flushed.end() && entry->second > number;
                };

                const auto dropRow = [&](const auto& row)
                {
                    return dropKey(row.charid);
                };

                std::erase_if(positions, dropRow);
                std::erase_if(replaceEffectsFor, dropKey);
                std::erase_if(effectRows, dropRow);
                std::erase_if(replaceEquipFor, dropKey);
                std::erase_if(equipRows, dropRow);
                std::erase_if(appearances, dropRow);
                std::erase_if(charVars, dropRow);

                // Later sweeps are newer than these
                std::erase_if(flushed,
                              [&](const auto& entry)
                              {
                                  return entry.second < number;
                              });
            }

            std::ranges::stable_sort(positions, {}, &CharPosition::charid);
            std::ranges::sort(replaceEffectsFor);
            std::ranges::stable_sort(effectRows, {}, &PersistedEffect::charid);
            std::ranges::sort(replaceEquipFor);
            std::ranges::stable_sort(equipRows, {}, &CharEquipSlot::charid);
            std::ranges::stable_sort(appearances, {}, &CharAppearance::charid);
            std::ranges::stable_sort(charVars, {}, &CharVarChange::charid);

            writeRows(*this);
        });
}

auto persist::nextBatchNumber() -> uint32
{
    static std::atomic<uint32> lastNumber = 0;

    return ++lastNumber;
}

auto persist::collect() -> PersistBatch
{
    TracyZoneScoped;

    PersistBatch batch;

    zoneutils::ForEachZone(
        [&](CZone* PZone)
        {
            PZone->ForEachChar(
                [&](CCharEntity* PChar)
                {
                    // mid-teardown characters are written by persist::flush instead
                    if (PChar->status == xi::Status::Disappear || PChar->status == xi::Status::Shutdown)
                    {
                        return;
                    }

                    batch.add(PChar);
                });
        });

    return batch;
}

void persist::flush(CCharEntity* PChar, const IsLogout logout)
{
    TracyZoneScoped;

    PChar->StatusEffectContainer->DropEffectsForTransition(logout);

    // durations tick down without anything flagging the character, so rewrite them on the way out
    PChar->setPersist(CharPersist::Effects);

    PersistBatch batch;
    batch.add(PChar, logout);

    flushedAtTeardown.write(
        [&](std::unordered_map<uint32, uint32>& flushed)
        {
            writeRows(batch);
            flushed[PChar->id] = batch.number;
        });
}
