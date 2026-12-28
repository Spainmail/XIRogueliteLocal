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
#include "data/enums/job.h"
#include "entities/battle_entity.h"

#include <array>
#include <memory>
#include <string>
#include <vector>

class CCharEntity;
class CItemEquipment;
class CTrustEntity;

// Companions are party members a player makes, levels and dresses. They have a race, jobs and real gear
// like a player, and fight through the trust controller and gambits.
//
// The idea, and several fixes this relies on (the equipped-model packet layout, player formulas for
// player-like trusts), come from the squad system of XI: Forever Offline (GPL v3).

namespace companionutils
{

// Mirrored by xi.companion.result in scripts/globals/companion.lua
enum class Result : uint8
{
    Ok             = 0,
    NotFound       = 1,  // the player has no such companion
    InvalidName    = 2,  // not 3 to 15 letters
    NameTaken      = 3,  // the player already has a companion with this name
    InvalidLook    = 4,  // no such race or face
    InvalidJob     = 5,  // no such job, or main and sub are the same
    CalledOut      = 6,  // has to be dismissed first
    WearsGear      = 7,  // has to give its gear back first
    ItemMissing    = 8,  // not in the inventory, or in use
    CannotWear     = 9,  // wrong job, race or slot
    LevelTooLow    = 10, // the item needs a higher level
    NeedsDualWield = 11, // second weapon without the trait
    SlotConflict   = 12, // does not go with the main weapon
    InventoryFull  = 13, // the player can't take back what comes off
    SlotEmpty      = 14, // nothing to take off
    Failed         = 15, // the database refused
};

constexpr uint8 kGearSlots = SLOT_BACK + 1;

struct Companion
{
    uint32      id{};
    std::string name;
    uint8       race{};
    uint8       face{};
    xi::Job     mainJob{ xi::Job::NONE };
    xi::Job     subJob{ xi::Job::NONE };
    uint8       mainLevel{ 1 };
    uint8       subLevel{ 0 };
    uint32      exp{ 0 };
    uint8       position{ 0 }; // order in the party, 0 if not called

    std::array<std::unique_ptr<CItemEquipment>, kGearSlots> gear{};
};

struct ExpGain
{
    uint8 oldLevel{};
    uint8 newLevel{};
};

auto LoadAll(const CCharEntity* PMaster) -> std::vector<Companion>;

auto Create(const CCharEntity* PMaster, const std::string& name, uint8 race, uint8 face, xi::Job mainJob) -> Result;
auto Remove(const CCharEntity* PMaster, uint32 companionId) -> Result;
auto SetJobs(const CCharEntity* PMaster, uint32 companionId, xi::Job mainJob, xi::Job subJob) -> Result;
auto SetLevel(const CCharEntity* PMaster, uint32 companionId, uint8 level) -> Result;
auto AddExp(const CCharEntity* PMaster, uint32 companionId, uint32 exp) -> ExpGain;

// Moves one item from the player's inventory to the companion. Whatever it replaces goes back to the player.
auto Equip(CCharEntity* PMaster, uint32 companionId, uint8 slot, uint16 itemId) -> Result;
auto Unequip(CCharEntity* PMaster, uint32 companionId, uint8 slot) -> Result;

auto IsCalledOut(const CCharEntity* PMaster, uint32 companionId) -> bool;
auto Spawn(CCharEntity* PMaster, uint32 companionId) -> CTrustEntity*;
auto Dismiss(CCharEntity* PMaster, uint32 companionId) -> bool;

// A called companion follows the player between zones. Its state waits in the database meanwhile, and
// Spawn puts it back.
void SaveState(CTrustEntity* PTrust);
void Forget(uint32 companionId); // Dismissed or defeated
void ForgetAll(const CCharEntity* PMaster);
void Follow(const CCharEntity* PMaster); // After a warp inside the zone
void RefreshLevel(CCharEntity* PMaster, uint32 companionId);

} // namespace companionutils
