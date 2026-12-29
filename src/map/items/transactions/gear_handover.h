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

#include "common/types/badge.h"

#include "items/transaction.h"

#include <memory>
#include <optional>

class CCharEntity;

// Moves items between the inventories of a player and a companion. Undone as a unit unless committed.
class GearHandoverTransaction final : public Transaction
{
public:
    static auto start() -> std::unique_ptr<GearHandoverTransaction>;

    explicit GearHandoverTransaction(xi::Badge<GearHandoverTransaction>);
    ~GearHandoverTransaction() override;

    DISALLOW_COPY_AND_MOVE(GearHandoverTransaction);

    // One of the stack. Returns the receiver's inventory slot, unset if the item is in use or doesn't fit
    [[nodiscard]] auto move(CCharEntity* PGiver, uint8 slot, CCharEntity* PReceiver) -> std::optional<uint8>;

protected:
    auto doCommit() -> bool override;
    void doRollback() override;
};
