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

#include <string>

class CCharEntity;

// Prototype: companions as real characters. Each one has its own account and character rows, and a session
// that no game client is behind, so the server treats it like any other player.
//
// The idea comes from the bots of XI: Forever Offline (GPL v3).

namespace companioncharutils
{

// Logs the named companion in next to the player and adds it to the player's party. Creates it if needed.
auto Call(CCharEntity* PMaster, const std::string& name, uint8 race, uint8 face, xi::Job job, uint8 level) -> CCharEntity*;

// Finishes zone changes and logouts. Runs on the player's tick, when the companion is not in any zone.
void Tick(CCharEntity* PMaster);

void DismissAll(uint32 masterId); // The player logged out
void Shutdown();

} // namespace companioncharutils
