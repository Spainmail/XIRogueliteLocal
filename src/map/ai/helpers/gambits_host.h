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
#include "data/enums/spell.h"

#include <vector>

class CBaseEntity;
class CBattleEntity;
class CCharEntity;
class CMobSpellContainer;

namespace gambits
{

class CGambitsContainer;

// What the gambit engine needs to know about its owner, so that it runs trusts and characters alike.
// The idea comes from the unified gambits of XI: Forever Offline (GPL v3).
class IGambitsHost
{
public:
    virtual ~IGambitsHost() = default;

    virtual auto GetGambits() const -> CGambitsContainer* = 0;

    // The player the owner fights for
    virtual auto GetMaster() const -> CCharEntity* = 0;

    // Staggers the actions of the owners in one party
    virtual auto GetPartyPosition() const -> uint8 = 0;

    // Who the enemy is after
    virtual auto GetTopEnmity() const -> CBattleEntity* = 0;

    // Who can take a raise from the owner now
    virtual auto GetFallenMembers() const -> std::vector<CBattleEntity*> = 0;

    // The spells the owner may choose from
    virtual auto GetSpells() const -> CMobSpellContainer* = 0;
};

// The host of a trust or companion, or nullptr
auto HostOf(const CBaseEntity* PEntity) -> IGambitsHost*;

// Whether another trust or companion in the party is casting something that makes this spell pointless
auto IsSpellCovered(const IGambitsHost& host, xi::Spell spellId, const CBattleEntity* PTarget) -> bool;

} // namespace gambits
