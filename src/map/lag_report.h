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

#include "common/timer.h"

#include <cstddef>
#include <string>

struct MapSession;

// Finds what makes the server answer late, see LAG_REPORT in settings/default/logging.lua. While someone plays it logs
// each long wait at once, and the worst values of every minute.
namespace lagreport
{

constexpr auto kHeartbeat = std::chrono::milliseconds(100);

void heartbeat(); // Runs every kHeartbeat on the main thread, and is late when something else holds the thread
void zoneTicked(const std::string& zone, timer::duration took);
void received(MapSession& session);
void sent(MapSession& session, std::size_t messages, std::size_t bytes, std::size_t waiting);

} // namespace lagreport
