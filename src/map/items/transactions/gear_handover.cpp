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

#include "gear_handover.h"

#include "entities/char_entity.h"
#include "item_container.h"
#include "items/item.h"
#include "utils/itemutils.h"

GearHandoverTransaction::GearHandoverTransaction(xi::Badge<GearHandoverTransaction>)
{
}

GearHandoverTransaction::~GearHandoverTransaction()
{
    this->rollbackIfOpen();
}

auto GearHandoverTransaction::start() -> std::unique_ptr<GearHandoverTransaction>
{
    return std::unique_ptr<GearHandoverTransaction>(new GearHandoverTransaction(xi::Badge<GearHandoverTransaction>{}));
}

auto GearHandoverTransaction::move(CCharEntity* PGiver, const uint8 slot, CCharEntity* PReceiver) -> std::optional<uint8>
{
    const auto* PItem = PGiver->getStorage(xi::Container::Inventory)->GetItem(slot);
    if (PItem == nullptr || PItem->isBusy())
    {
        return std::nullopt;
    }

    // Copied first, since taking the last one frees it. Keeps augments and signatures.
    auto PCopy = xi::items::clone(*PItem);
    PCopy->setQuantity(1);

    if (!this->take(PGiver, xi::Container::Inventory, slot, 1))
    {
        return std::nullopt;
    }

    return this->give(PReceiver, xi::Container::Inventory, std::move(PCopy), Silence::Yes);
}

// The base releases the claims and runs the undos
auto GearHandoverTransaction::doCommit() -> bool
{
    return true;
}

void GearHandoverTransaction::doRollback()
{
}
