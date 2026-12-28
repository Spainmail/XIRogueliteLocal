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

#include "player_controller.h"

class CBattleEntity;

// Plays a character that no game client controls. A prototype: it follows, fights with weapon skills and
// takes raises, but has no gambits.
class CCompanionController final : public CPlayerController
{
public:
    CCompanionController(CCharEntity* PChar, uint32 masterId);

    auto Tick(timer::time_point tick) -> Task<void> override;

private:
    void syncBattlefield(CCharEntity* PMaster) const;
    void followToZone(const CCharEntity* PMaster) const;
    auto findTarget(const CCharEntity* PMaster) const -> CBattleEntity*;
    void fight(CBattleEntity* PTarget);
    void moveInRange(const CBattleEntity* PTarget, float range, timer::time_point tick) const;

    uint32 m_masterId;
};
