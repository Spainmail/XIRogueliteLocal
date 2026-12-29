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
#include <string>
#include <vector>

class CCharEntity;
class CCompanionController;
class CWeaponSkill;

// Companions are party members a player makes, levels and dresses. Each is a character with an account of
// its own, which the server logs in without a game client. CCompanionController plays them.
//
// The idea comes from the squad system of XI: Forever Offline (GPL v3).

namespace companionutils
{

// Mirrored by xi.companion.result in scripts/globals/companion.lua
enum class Result : uint8
{
    Ok             = 0,
    NotFound       = 1,  // the player has no such companion
    InvalidName    = 2,  // not 3 to 15 letters
    NameTaken      = 3,  // another character has this name
    InvalidLook    = 4,  // no such race or face
    InvalidJob     = 5,  // no such job, or main and sub are the same
    CalledOut      = 6,  // has to be dismissed first
    WearsGear      = 7,  // has to give its items back first
    ItemMissing    = 8,  // not in the inventory, or in use
    CannotWear     = 9,  // wrong job, race or slot
    LevelTooLow    = 10, // the item needs a higher level
    NeedsDualWield = 11, // second weapon without the trait
    SlotConflict   = 12, // does not go with the main weapon
    InventoryFull  = 13, // no room for what is handed over
    SlotEmpty      = 14, // nothing to take off
    Failed         = 15, // the server or the database refused
    NotCalled      = 16, // has to be called first
};

constexpr uint8 kGearSlots = SLOT_BACK + 1;

struct Companion
{
    uint32      id{}; // Its character id
    uint32      accountId{};
    std::string name;
    uint8       race{};
    uint8       face{};
    xi::Job     mainJob{ xi::Job::NONE };
    xi::Job     subJob{ xi::Job::NONE };
    uint8       mainLevel{ 1 };
    uint8       subLevel{ 0 };
    uint32      exp{ 0 };
    uint8       position{ 0 }; // Place in the party, 0 if it stays home

    std::array<uint16, kGearSlots> gear{}; // Item ids
};

auto LoadAll(uint32 masterId) -> std::vector<Companion>;

auto Create(const CCharEntity* PMaster, const std::string& name, uint8 race, uint8 face, xi::Job mainJob) -> Result;
auto Remove(const CCharEntity* PMaster, uint32 companionId) -> Result;
auto SetJobs(const CCharEntity* PMaster, uint32 companionId, xi::Job mainJob, xi::Job subJob) -> Result;
auto SetLevel(const CCharEntity* PMaster, uint32 companionId, uint8 level) -> Result;

// Moves one item from the player's inventory to a called companion and puts it on. An item the companion
// already carries is used first. What comes off goes back to the player if there is room.
auto Equip(CCharEntity* PMaster, uint32 companionId, uint8 slot, uint16 itemId) -> Result;
auto Unequip(CCharEntity* PMaster, uint32 companionId, uint8 slot) -> Result;

// Takes back everything a called companion wears and carries
auto Strip(CCharEntity* PMaster, uint32 companionId) -> Result;

auto Call(CCharEntity* PMaster, uint32 companionId) -> CCharEntity*;
auto Dismiss(const CCharEntity* PMaster, uint32 companionId) -> bool;

auto IsCompanion(const CBaseEntity* PEntity) -> bool;

// The zone the party list shows. A companion on its way counts as being where the player is.
auto ListedZone(uint32 charId, xi::ZoneId zone) -> xi::ZoneId;

// In the order they were called. One that is changing zones is in no zone.
auto GetCalled(uint32 masterId) -> std::vector<CCharEntity*>;

// Sets skills, spells, weapon skills and tactics for the current jobs, levels and weapons
void Prepare(CCharEntity* PChar, CCompanionController& controller);

// Those that this character knows, for the weapon that they fight with. Works for players too.
auto GetUsableWeaponSkills(CCharEntity* PChar) -> std::vector<CWeaponSkill*>;

// They get up when the player returns to the home point
void Restore(uint32 masterId);

void Tick(CCharEntity* PMaster);

// The player logged in or changed zones. Makes and calls the party chosen in the launcher, and calls whoever
// in the party is missing.
void EnterZone(CCharEntity* PMaster);

// The player leaves the game. They stay called.
void LogOut(uint32 masterId);
void LogOutAll();

} // namespace companionutils
