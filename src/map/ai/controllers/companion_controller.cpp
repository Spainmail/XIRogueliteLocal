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

#include "companion_controller.h"

#include "ai/ai_container.h"
#include "ai/helpers/pathfind.h"
#include "battlefield.h"
#include "entities/char_entity.h"
#include "entities/mob_entity.h"
#include "map_session.h"
#include "utils/charutils.h"
#include "utils/zoneutils.h"
#include "zone.h"

namespace
{

constexpr float  kFollowRange      = 3.0f;
constexpr float  kWarpRange        = 30.0f;
constexpr float  kAssistRange      = 30.0f;
constexpr uint16 kWeaponSkillTP    = 1000;
constexpr uint16 kWeaponSkillCount = 256;

} // namespace

CCompanionController::CCompanionController(CCharEntity* PChar, const uint32 masterId)
: CPlayerController(PChar)
, m_masterId(masterId)
{
}

auto CCompanionController::Tick(const timer::time_point tick) -> Task<void>
{
    TracyZoneScoped;

    auto* PChar = static_cast<CCharEntity*>(POwner);

    // Nobody reads these
    while (!PChar->isPacketListEmpty())
    {
        std::ignore = PChar->popPacket();
    }

    if (PChar->status != xi::Status::Normal || PChar->requestedZoneChange)
    {
        co_return;
    }

    if (PChar->isInEvent())
    {
        PChar->endCurrentEvent();
    }

    // The player is not in any zone while the client loads the next one
    auto* PMaster = zoneutils::GetChar(m_masterId);
    if (PMaster == nullptr || !PMaster->PSession->hasLoadedZone())
    {
        co_return;
    }

    if (PMaster->loc.zone != PChar->loc.zone)
    {
        followToZone(PMaster);
        co_return;
    }

    syncBattlefield(PMaster);

    if (PChar->isDead())
    {
        if (PChar->m_hasRaise)
        {
            PChar->Raise();
        }

        co_return;
    }

    if (auto* PTarget = findTarget(PMaster))
    {
        if (!PChar->PAI->IsEngaged())
        {
            Engage(PTarget->entityId());
        }
        else if (PChar->battleTarget() != PTarget->entityId())
        {
            ChangeTarget(PTarget->entityId());
        }

        moveInRange(PTarget, PChar->GetMeleeRange(PTarget) - 0.5f, tick);
        fight(PTarget);
        co_return;
    }

    if (PChar->PAI->IsEngaged())
    {
        Disengage();
    }

    moveInRange(PMaster, kFollowRange, tick);
}

void CCompanionController::syncBattlefield(CCharEntity* PMaster) const
{
    auto* PBattlefield = PMaster->PBattlefield;
    if (POwner->PBattlefield != nullptr && POwner->PBattlefield != PBattlefield)
    {
        POwner->PBattlefield->RemoveEntity(POwner, BATTLEFIELD_LEAVE_CODE_EXIT);
        return;
    }

    if (PBattlefield == nullptr || POwner->PBattlefield != nullptr || !PBattlefield->isEntered(PMaster))
    {
        return;
    }

    if (PBattlefield->InsertEntity(POwner, true))
    {
        POwner->PAI->PathFind->WarpTo(PMaster->loc.p);
    }
}

void CCompanionController::followToZone(const CCharEntity* PMaster) const
{
    auto* PChar = static_cast<CCharEntity*>(POwner);

    PChar->loc.destination     = PMaster->getZone();
    PChar->loc.boundary        = 0;
    PChar->m_moghouseID        = 0;
    PChar->status              = xi::Status::Disappear;
    PChar->requestedZoneChange = true;
}

auto CCompanionController::findTarget(const CCharEntity* PMaster) const -> CBattleEntity*
{
    if (PMaster->isAlive() && PMaster->PAI->IsEngaged())
    {
        return PMaster->GetBattleTarget();
    }

    // Whatever attacks the party, so that a fight goes on after the player falls
    CBattleEntity* PFound = nullptr;
    POwner->loc.zone->ForEachMob(
        [&](CMobEntity* PMob)
        {
            if (PFound != nullptr || !PMob->isAlive() || !PMob->PAI->IsEngaged() || !isWithinDistance(PMob->loc.p, POwner->loc.p, kAssistRange))
            {
                return;
            }

            const auto* PVictim = PMob->GetBattleTarget();
            if (PVictim != nullptr && PVictim->PParty != nullptr && PVictim->PParty == POwner->PParty)
            {
                PFound = PMob;
            }
        });

    return PFound;
}

void CCompanionController::fight(CBattleEntity* PTarget)
{
    auto* PChar = static_cast<CCharEntity*>(POwner);
    if (PChar->health.tp < kWeaponSkillTP || !PChar->PAI->IsEngaged() || !PChar->PAI->CanChangeState())
    {
        return;
    }

    for (uint16 id = 1; id < kWeaponSkillCount; ++id)
    {
        if (charutils::hasWeaponSkill(PChar, id) && charutils::canUseWeaponSkill(PChar, id))
        {
            WeaponSkill(PTarget->entityId(), id);
            return;
        }
    }
}

void CCompanionController::moveInRange(const CBattleEntity* PTarget, const float range, const timer::time_point tick) const
{
    auto*      PathFind = POwner->PAI->PathFind.get();
    const auto apart    = distance(POwner->loc.p, PTarget->loc.p);

    if (apart <= range)
    {
        PathFind->Clear();
        PathFind->LookAt(PTarget->loc.p);
        return;
    }

    if (!POwner->PAI->CanFollowPath())
    {
        return;
    }

    if (apart > kWarpRange)
    {
        PathFind->WarpTo(PTarget->loc.p);
    }
    else if (PathFind->PathInRange(PTarget->loc.p, range, PATHFLAG_RUN))
    {
        PathFind->FollowPath(tick);
    }
}
