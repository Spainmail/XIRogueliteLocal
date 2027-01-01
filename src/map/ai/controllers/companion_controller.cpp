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

#include "common/settings.h"
#include "common/utils.h"

#include "ai/ai_container.h"
#include "ai/helpers/gambits_container.h"
#include "ai/helpers/pathfind.h"
#include "ai/states/ability_state.h"
#include "ai/states/magic_state.h"
#include "ai/states/range_state.h"
#include "ai/states/weaponskill_state.h"
#include "battlefield.h"
#include "enmity_container.h"
#include "entities/char_entity.h"
#include "entities/mob_entity.h"
#include "items/item_weapon.h"
#include "lua/luautils.h"
#include "map_session.h"
#include "mob_spell_container.h"
#include "notoriety_container.h"
#include "party.h"
#include "status_effect_container.h"
#include "utils/charutils.h"
#include "utils/companionutils.h"
#include "utils/zoneutils.h"
#include "zone.h"

#include <algorithm>
#include <array>

namespace
{

constexpr float kFollowRange   = 3.0f;
constexpr float kCatchUpRange  = 5.0f;
constexpr float kCatchUpFactor = 1.3f;
constexpr float kCastingRange  = 15.0f;
constexpr float kWarpRange     = 30.0f;
constexpr float kSpacing       = 1.5f; // Between two companions in a fight

// xi.trust.movementType. Anything above 0 is a distance.
constexpr float kStandStill       = -1.0f;
constexpr float kMelee            = 0.0f;
constexpr float kStandStillRange  = 9.0f; // Where it goes from out of casting range
constexpr auto  kRepositionPeriod = 3s;

constexpr float kMeleeGap       = 0.5f; // Nearer than melee range, so that the enemy can move a little
constexpr float kNearestGap     = 1.3f;
constexpr float kShotGap        = 2.0f; // Nearer than a shot reaches
constexpr float kPlaceRadius    = 1.5f; // As good as the place itself
constexpr float kLineRadius     = 0.4f;
constexpr float kShotLineRadius = 0.15f; // Of the distance to the enemy
constexpr float kPlaceSpacing   = 0.35f; // In radians
constexpr auto  kShotParts      = std::to_array<float>({ 1.0f, 0.8f, 0.6f, 0.4f, 0.25f });
constexpr auto  kShotTurns      = std::to_array<float>({ 0.0f, 0.15f, -0.15f, 0.3f, -0.3f });

// Straight away from the enemy first, then further and further to the sides
constexpr float kEighthTurn   = static_cast<float>(M_PI) / 4.0f;
constexpr auto  kRetreatTurns = std::to_array<float>({ 0.0f, kEighthTurn, -kEighthTurn, 2 * kEighthTurn, -2 * kEighthTurn, 3 * kEighthTurn, -3 * kEighthTurn });

constexpr auto kRestAfter       = 5s; // Without a step from the player
constexpr auto kJobActionPeriod = 2s;
constexpr auto kAggroPeriod     = 1s;
constexpr auto kHealAfter       = 1s; // Without a step from the player
constexpr auto kHealPause       = 3s; // From one spell to the next

constexpr uint8 kHealAgainMPP = 50; // Those who rest get up to heal from here on

} // namespace

CCompanionController::CCompanionController(CCharEntity* PChar, const uint32 masterId)
: CPlayerController(PChar)
, m_masterId(masterId)
, m_gambits(std::make_unique<gambits::CGambitsContainer>(PChar, this))
, m_spells(std::make_unique<CMobSpellContainer>(PChar))
{
}

CCompanionController::~CCompanionController() = default;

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
    const auto* PMaster = GetMaster();
    if (PMaster == nullptr || !PMaster->PSession->hasLoadedZone())
    {
        co_return;
    }

    if (PMaster->loc.zone != PChar->loc.zone)
    {
        followToZone();
        co_return;
    }

    if (PMaster->loc.p.x != m_masterPosition.x || PMaster->loc.p.z != m_masterPosition.z)
    {
        m_masterPosition = PMaster->loc.p;
        m_masterMoved    = tick;
    }

    syncBattlefield();

    if (PChar->isDead())
    {
        answerRaise();
        co_return;
    }

    updateBuild();
    updateFightsAlone();

    // Enemies leave it alone until it is part of a fight
    if (tick >= m_nextAggroCheck && PChar->PNotorietyContainer->hasEnmity())
    {
        m_nextAggroCheck = tick + kAggroPeriod;
        PChar->loc.zone->CheckAggro(PChar);
    }

    if (PChar->PAI->IsEngaged())
    {
        co_await combatTick(tick);
    }
    else
    {
        co_await idleTick(tick);
    }
}

void CCompanionController::updateBuild()
{
    auto* PChar = static_cast<CCharEntity*>(POwner);

    const Build build{
        .mainJob   = PChar->GetMJob(),
        .subJob    = PChar->GetSJob(),
        .mainLevel = PChar->GetMLevel(),
        .subLevel  = PChar->GetSLevel(),
        .PMain     = PChar->getEquip(SLOT_MAIN),
        .PSub      = PChar->getEquip(SLOT_SUB),
        .PRanged   = PChar->getEquip(SLOT_RANGED),
        .PAmmo     = PChar->getEquip(SLOT_AMMO),
    };

    if (build == m_build)
    {
        return;
    }

    m_build = build;
    companionutils::Prepare(PChar, *this);
}

void CCompanionController::syncBattlefield() const
{
    auto* PMaster      = GetMaster();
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

void CCompanionController::followToZone() const
{
    auto* PChar = static_cast<CCharEntity*>(POwner);

    PChar->loc.destination     = GetMaster()->getZone();
    PChar->loc.boundary        = 0;
    PChar->m_moghouseID        = 0;
    PChar->status              = xi::Status::Disappear;
    PChar->requestedZoneChange = true;
}

void CCompanionController::answerRaise() const
{
    auto* PChar = static_cast<CCharEntity*>(POwner);
    if (PChar->m_hasRaise)
    {
        PChar->Raise();
    }
    else if (PChar->m_hasTractor)
    {
        PChar->m_hasTractor = 0;
        PChar->loc.p        = PChar->m_StartActionPos;
        PChar->updatemask |= UPDATE_POS;
        PChar->loc.zone->onEntityMoved(PChar);
    }
}

auto CCompanionController::combatTick(const timer::time_point tick) -> Task<void>
{
    const auto* PMaster       = GetMaster();
    const bool  masterEngaged = PMaster->PAI->IsEngaged();

    if (!masterEngaged && (!m_fightsAlone || findAttacker() == nullptr))
    {
        Disengage();
        co_return;
    }

    // A warp took the player away from the fight
    if (const auto* PEnemy = POwner->GetBattleTarget(); PEnemy != nullptr && PMaster->isAlive() && distance(PMaster->loc.p, PEnemy->loc.p) > kWarpRange)
    {
        Disengage();
        co_return;
    }

    const auto* PExtra = [&]() -> const CBattleEntity*
    {
        if (!m_guards || !masterEngaged)
        {
            return nullptr;
        }

        const auto* PCurrent = POwner->GetBattleTarget();
        if (PCurrent != nullptr && PCurrent != PMaster->GetBattleTarget() && !PCurrent->isDead() && PCurrent->PAI->IsEngaged())
        {
            return PCurrent;
        }

        return findAttacker(PMaster->GetBattleTarget());
    }();

    // Follows to another target once the player has hit it
    if (PExtra != nullptr)
    {
        if (PExtra != POwner->GetBattleTarget())
        {
            ChangeTarget(PExtra->entityId());
        }
    }
    else if (const auto* PMob = dynamic_cast<CMobEntity*>(PMaster->GetBattleTarget()); masterEngaged && PMob && POwner->battleTarget() != PMaster->battleTarget() && PMob->PEnmityContainer->HasID(PMaster->id))
    {
        ChangeTarget(PMaster->battleTarget());
    }

    const auto* PTarget = POwner->GetBattleTarget();
    if (PTarget == nullptr || POwner->PAI->IsCurrentState<CMagicState>() || POwner->PAI->IsCurrentState<CRangeState>())
    {
        co_return;
    }

    POwner->baseSpeed = settings::get<uint8>("map.BASE_SPEED");
    positionForCombat(PTarget, tick);
    if (!jobTick(tick))
    {
        co_await m_gambits->Tick(tick);
    }

    co_return;
}

// Pets, rolls, blue magic and the rest that is too involved for gambits, in Lua. Whether it did anything.
auto CCompanionController::jobTick(const timer::time_point tick) -> bool
{
    if (tick < m_nextJobAction || !POwner->PAI->CanChangeState() || POwner->PAI->IsCurrentState<CAbilityState>() || POwner->PAI->IsCurrentState<CWeaponSkillState>())
    {
        return false;
    }

    m_nextJobAction = tick + kJobActionPeriod;
    return luautils::callGlobal<bool>("xi.companion.jobs.act", POwner, POwner->GetBattleTarget());
}

auto CCompanionController::idleTick(const timer::time_point tick) -> Task<void>
{
    // Walking would interrupt a raise
    if (POwner->PAI->IsCurrentState<CMagicState>())
    {
        co_return;
    }

    if (wantsToEngage())
    {
        standUp();
        Engage(GetMaster()->battleTarget());
        co_return;
    }

    if (m_fightsAlone)
    {
        if (const auto* PAttacker = findAttacker())
        {
            standUp();
            Engage(PAttacker->entityId());
            co_return;
        }
    }

    if (co_await raiseTick(tick))
    {
        co_return;
    }

    const auto* PFollowTarget = followTarget();
    if (const auto apart = distance(POwner->loc.p, PFollowTarget->loc.p); !m_stays && apart > kFollowRange)
    {
        standUp();
        matchSpeed(apart);
        moveInRange(PFollowTarget, kFollowRange - 0.5f, tick);
        co_return;
    }

    POwner->PAI->PathFind->Clear();
    if (co_await recoverTick(tick))
    {
        co_return;
    }

    if (POwner->animation != xi::Animation::Healing && jobTick(tick))
    {
        co_return;
    }

    restTick(tick);
}

// Runs like the player, also with a movement bonus, and a little faster when it fell behind
void CCompanionController::matchSpeed(const float apart) const
{
    const auto speed = std::max(settings::get<uint8>("map.BASE_SPEED"), GetMaster()->GetSpeed());

    POwner->baseSpeed = [&]() -> uint8
    {
        if (apart > kCatchUpRange)
        {
            return static_cast<uint8>(std::min(speed * kCatchUpFactor, 255.0f));
        }

        return speed;
    }();
}

// Heals the party while the player stands still, with the rules for a fight. Whether it is at it, and should not rest.
auto CCompanionController::recoverTick(const timer::time_point tick) -> Task<bool>
{
    const bool resting = POwner->animation == xi::Animation::Healing;
    if (tick - m_masterMoved < kHealAfter || (resting && POwner->GetMPP() < kHealAgainMPP))
    {
        co_return false;
    }

    if (tick - m_lastRecovery < kHealPause)
    {
        co_return true;
    }

    for (const auto scope : { gambits::GambitScope::RemoveEffects, gambits::GambitScope::Cure })
    {
        co_await m_gambits->Tick(tick, scope);
        if (POwner->PAI->IsCurrentState<CMagicState>())
        {
            m_lastRecovery = tick;
            co_return true;
        }
    }

    co_return false;
}

// After a fight, or with nothing near. Goes up to the fallen if needed.
auto CCompanionController::raiseTick(const timer::time_point tick) -> Task<bool>
{
    if (!m_spells->GetBestAvailable(xi::SpellFamily::Raise))
    {
        co_return false;
    }

    // Stays with the player instead when the player goes far away
    const auto* PMaster = GetMaster();
    auto        fallen  = findFallen(kWarpRange);
    std::erase_if(fallen, [&](const CBattleEntity* PMember)
                  {
                      return distance(PMaster->loc.p, PMember->loc.p) > kWarpRange;
                  });
    if (fallen.empty())
    {
        co_return false;
    }

    const auto* PNearest = *std::ranges::min_element(fallen, {}, [&](const CBattleEntity* PMember)
                                                     {
                                                         return distance(POwner->loc.p, PMember->loc.p);
                                                     });

    const bool tooFar = distance(POwner->loc.p, PNearest->loc.p) > kCastingRange;
    if (tooFar && m_stays)
    {
        co_return false;
    }

    standUp();
    if (tooFar)
    {
        moveInRange(PNearest, kCastingRange - 1.0f, tick);
        co_return true;
    }

    POwner->PAI->PathFind->Clear();
    co_await m_gambits->Tick(tick, gambits::GambitScope::RaiseOnly);
    co_return true;
}

// Kneels down like a player who uses /heal
void CCompanionController::restTick(const timer::time_point tick)
{
    const bool resting = POwner->animation == xi::Animation::Healing;
    const bool rested  = POwner->health.hp >= POwner->GetMaxHP() && POwner->health.mp >= POwner->GetMaxMP();
    if (rested || findAttacker() != nullptr)
    {
        standUp();
        return;
    }

    // At once when the player rests, otherwise when nobody has moved for a while
    const bool playerRests = GetMaster()->animation == xi::Animation::Healing;
    if (resting || !POwner->CanRest() || POwner->StatusEffectContainer->HasPreventActionEffect() || (!playerRests && tick - m_masterMoved < kRestAfter))
    {
        return;
    }

    const auto tickDelay = std::chrono::seconds(settings::get<uint8>("map.HEALING_TICK_DELAY"));
    POwner->StatusEffectContainer->AddStatusEffect(xi::StatusEffect::Healing, 0, 0, tickDelay, 0s);
}

void CCompanionController::standUp() const
{
    if (POwner->animation == xi::Animation::Healing)
    {
        POwner->StatusEffectContainer->DelStatusEffectSilent(xi::StatusEffect::Healing);
    }
}

// Trusts follow the same rule and setting
auto CCompanionController::wantsToEngage() const -> bool
{
    auto* PMaster = GetMaster();
    if (!PMaster->isAlive() || !PMaster->PAI->IsEngaged() || PMaster->GetBattleTarget() == nullptr || distance(PMaster->loc.p, PMaster->GetBattleTarget()->loc.p) > kWarpRange)
    {
        return false;
    }

    // Engaging is refused from there, it has to catch up with the player first
    return distance(POwner->loc.p, PMaster->GetBattleTarget()->loc.p) < kWarpRange;
}

void CCompanionController::updateFightsAlone()
{
    const auto* PMaster = GetMaster();
    if (PMaster->isDead())
    {
        m_fightsAlone = true;
    }
    else if (m_fightsAlone && (PMaster->PAI->IsEngaged() || findAttacker() == nullptr))
    {
        m_fightsAlone = false;
    }
}

// The nearest enemy that fights anyone in the party
auto CCompanionController::findAttacker(const CBattleEntity* PExcept) const -> CBattleEntity*
{
    TracyZoneScoped;

    auto*          PChar    = static_cast<CCharEntity*>(POwner);
    CBattleEntity* PNearest = nullptr;

    const auto check = [&](const CBattleEntity* PMember)
    {
        // Also drops enemies that are gone
        if (!PMember->PNotorietyContainer->hasEnmity())
        {
            return;
        }

        for (auto* PEnemy : *PMember->PNotorietyContainer)
        {
            const auto enemyDistance = distance(POwner->loc.p, PEnemy->loc.p);
            if (PEnemy == PExcept || PEnemy->isDead() || !PEnemy->PAI->IsEngaged() || PEnemy->loc.zone != POwner->loc.zone || enemyDistance > kWarpRange || !PChar->IsMobOwner(PEnemy))
            {
                continue;
            }

            if (PNearest == nullptr || enemyDistance < distance(POwner->loc.p, PNearest->loc.p))
            {
                PNearest = PEnemy;
            }
        }
    };
    PChar->ForPartyWithTrusts(check);

    return PNearest;
}

// Party members in range who need a raise and aren't getting one yet
auto CCompanionController::findFallen(const float range) const -> std::vector<CBattleEntity*>
{
    TracyZoneScoped;

    std::vector<CBattleEntity*> fallen;
    std::vector<CBattleEntity*> beingRaised;

    const auto check = [&](CBattleEntity* PMember)
    {
        if (PMember->PAI->IsCurrentState<CMagicState>())
        {
            const auto* PState = static_cast<CMagicState*>(PMember->PAI->GetCurrentState());
            if (PState->GetSpell()->getSpellFamily() == xi::SpellFamily::Raise)
            {
                beingRaised.emplace_back(PState->target().resolve<CBattleEntity>());
            }
        }

        if (PMember->isAlive() || PMember->loc.zone != POwner->loc.zone || distance(POwner->loc.p, PMember->loc.p) > range)
        {
            return;
        }

        // The player has a raise or tractor to answer first
        const auto* PChar = static_cast<CCharEntity*>(PMember);
        if (!PChar->m_hasRaise && !PChar->m_hasTractor)
        {
            fallen.emplace_back(PMember);
        }
    };
    POwner->ForParty(check);

    std::erase_if(fallen, [&](CBattleEntity* PMember)
                  {
                      return std::ranges::contains(beingRaised, PMember);
                  });

    return fallen;
}

// The one in front in the party. A companion that is down doesn't lead anyone.
auto CCompanionController::followTarget() const -> CBattleEntity*
{
    const auto companions = companionutils::GetCalled(m_masterId);
    for (auto position = GetPartyPosition(); position > 0; --position)
    {
        if (auto* PChar = companions.at(position - 1); PChar->isAlive() && PChar->loc.zone == POwner->loc.zone)
        {
            return PChar;
        }
    }

    return GetMaster();
}

void CCompanionController::positionForCombat(const CBattleEntity* PTarget, const timer::time_point tick)
{
    auto* PathFind = POwner->PAI->PathFind.get();
    if (!POwner->PAI->CanFollowPath() || POwner->GetSpeed() == 0)
    {
        return;
    }

    if (m_stays)
    {
        PathFind->Clear();
        PathFind->LookAt(PTarget->loc.p);
        return;
    }

    const bool hasPlace = m_combatDistance != kStandStill && takePlace(PTarget, tick);
    if (!hasPlace && m_combatDistance == kMelee)
    {
        const auto gap = [&]
        {
            if (m_place == Place::Nearest)
            {
                return kNearestGap;
            }

            return kMeleeGap;
        }();

        moveInRange(PTarget, POwner->GetMeleeRange(PTarget) - gap, tick);
    }
    else if (m_combatDistance == kStandStill)
    {
        const auto* PMaster  = GetMaster();
        const bool  tooFar   = distance(POwner->loc.p, PTarget->loc.p) > kCastingRange;
        const bool  leftOver = PMaster->isAlive() && distance(POwner->loc.p, PMaster->loc.p) > kCastingRange;
        if (tooFar || leftOver)
        {
            moveInRange(PTarget, kStandStillRange, tick);
        }
    }
    else if (!hasPlace)
    {
        keepRange(PTarget, tick);
    }

    if (PathFind->IsFollowingPath())
    {
        PathFind->FollowPath(tick);
        return;
    }

    PathFind->LookAt(PTarget->loc.p);
    if (!hasPlace && (m_combatDistance <= kMelee || PTarget->GetBattleTarget() != POwner))
    {
        spreadOut(PTarget);
    }
}

// Goes to its place around the enemy. False if it has none, or can't stand there.
auto CCompanionController::takePlace(const CBattleEntity* PTarget, const timer::time_point tick) -> bool
{
    // The enemy turns to whoever it is after, so that one has no place
    if (m_place == Place::Anywhere || m_place == Place::Nearest || PTarget->GetBattleTarget() == POwner)
    {
        return false;
    }

    const bool melee = m_combatDistance == kMelee;
    const auto range = [&]
    {
        if (melee)
        {
            return POwner->GetMeleeRange(PTarget) - kMeleeGap;
        }

        return shootingRange(PTarget);
    }();

    auto  center = PTarget->loc.p;
    float turn   = static_cast<float>(M_PI);
    float radius = kPlaceRadius;
    if (m_place == Place::Side)
    {
        // By turns on the left and right, each pair a little farther back than the one before
        const auto number = GetPartyPosition();
        turn              = static_cast<float>(M_PI) / 2.0f + static_cast<float>(number / 2) * kPlaceSpacing;
        if (number % 2 == 1)
        {
            turn = -turn;
        }
    }
    else if (m_place == Place::BehindMember)
    {
        const auto* PMember = zoneutils::GetChar(m_placeMemberId);
        if (PMember == nullptr || PMember->loc.zone != POwner->loc.zone || PMember->isDead())
        {
            return false;
        }

        center.rotation = worldAngle(PTarget->loc.p, PMember->loc.p);
        turn            = 0.0f;
        radius          = kLineRadius;
        if (!melee)
        {
            radius = range * kShotLineRadius;
        }
    }

    const auto wanted = nearPosition(center, range, turn);
    const auto isAt   = [&](const position_t& spot)
    {
        // Slopes don't count
        auto here = POwner->loc.p;
        here.y    = spot.y;

        return distance(here, spot) <= radius;
    };

    const auto tolerance = [&]
    {
        if (melee)
        {
            return kMeleeGap / 2.0f;
        }

        return kShotGap * 0.75f;
    }();

    // Fighters leave the nearest place to the tank, and don't count as in place out of reach
    const auto apart   = distance(POwner->loc.p, PTarget->loc.p);
    const bool inRange = apart <= range + tolerance;
    const bool tooNear = melee && apart < range - kMeleeGap;
    const bool canSee  = melee || POwner->CanSeeTarget(PTarget->loc.p);
    if (inRange && !tooNear && canSee && isAt(wanted))
    {
        return true;
    }

    // Not at once whenever the enemy turns
    if (inRange && tick - m_lastReposition < kRepositionPeriod)
    {
        return true;
    }

    auto* PathFind   = POwner->PAI->PathFind.get();
    m_lastReposition = tick;
    if (melee)
    {
        return PathFind->ValidPosition(wanted) && POwner->CanSeeTarget(wanted) && (isAt(wanted) || PathFind->PathTo(wanted, PATHFLAG_RUN));
    }

    // With a wall in the way, shooters look a little to the sides, and then come closer
    for (const auto part : kShotParts)
    {
        for (const auto angle : kShotTurns)
        {
            const auto spot = findShootingSpot(nearPosition(center, range * part, angle));
            if (spot && ((canSee && isAt(*spot)) || PathFind->PathTo(*spot, PATHFLAG_RUN)))
            {
                return true;
            }
        }
    }

    return false;
}

// As far as it wants to stand, but always near enough to shoot
auto CCompanionController::shootingRange(const CBattleEntity* PTarget) const -> float
{
    return std::min(m_combatDistance + POwner->modelHitboxSize + PTarget->modelHitboxSize, POwner->GetRangedAttackRange() - kShotGap);
}

// On the ground below or above the spot. Nothing if a shot from there would not reach the enemy.
auto CCompanionController::findShootingSpot(position_t spot) const -> Maybe<position_t>
{
    if (!POwner->PAI->PathFind->ValidPosition(spot))
    {
        return std::nullopt;
    }

    POwner->loc.zone->navMesh()->snapToValidPosition(spot);
    if (!POwner->GetBattleTarget()->CanSeeTarget(spot))
    {
        return std::nullopt;
    }

    return spot;
}

void CCompanionController::keepRange(const CBattleEntity* PTarget, const timer::time_point tick)
{
    const auto wanted = shootingRange(PTarget);
    const auto apart  = distance(POwner->loc.p, PTarget->loc.p);
    if (apart > wanted + m_combatTolerance)
    {
        moveInRange(PTarget, wanted, tick);
        return;
    }

    // It would only follow. Moves away again once the enemy is after someone else.
    if (PTarget->GetBattleTarget() == POwner)
    {
        POwner->PAI->PathFind->Clear();
        return;
    }

    const bool canSee = POwner->CanSeeTarget(PTarget->loc.p);
    if ((canSee && apart >= wanted - m_combatTolerance) || tick - m_lastReposition < kRepositionPeriod)
    {
        return;
    }

    m_lastReposition = tick;

    position_t away = PTarget->loc.p;
    away.rotation   = worldAngle(PTarget->loc.p, POwner->loc.p);

    // A wall or a slope can be in the way, so it also looks to the sides
    auto* PathFind = POwner->PAI->PathFind.get();
    for (const auto turn : kRetreatTurns)
    {
        const auto spot = findShootingSpot(nearPosition(away, wanted, turn));
        if (spot && PathFind->PathTo(*spot, PATHFLAG_RUN))
        {
            return;
        }
    }

    if (!canSee)
    {
        moveInRange(PTarget, apart / 2.0f, tick);
    }
}

// Around the enemy, so that they don't stand inside each other
void CCompanionController::spreadOut(const CBattleEntity* PTarget) const
{
    const auto companions = companionutils::GetCalled(m_masterId);
    const auto position   = GetPartyPosition();
    for (uint8 other = 0; other < position && other < companions.size(); ++other)
    {
        const auto* POther = companions[other];
        if (POther->loc.zone != POwner->loc.zone || distance(POther->loc.p, POwner->loc.p) >= kSpacing)
        {
            continue;
        }

        const auto side = [&]
        {
            if (position % 2 == 0)
            {
                return -kSpacing;
            }

            return kSpacing;
        }();

        const auto spot = sidestepPosition(POwner->loc.p, PTarget->loc.p, side);
        if (POwner->PAI->PathFind->ValidPosition(spot))
        {
            POwner->PAI->PathFind->PathTo(spot, PATHFLAG_RUN);
        }

        return;
    }
}

void CCompanionController::moveInRange(const CBattleEntity* PTarget, const float range, const timer::time_point tick) const
{
    auto*      PathFind = POwner->PAI->PathFind.get();
    const auto apart    = distance(POwner->loc.p, PTarget->loc.p);
    if (apart <= range || !POwner->PAI->CanFollowPath())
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
    else
    {
        PathFind->StepTo(PTarget->loc.p, true);
    }
}

auto CCompanionController::Cast(const EntityId target, const xi::Spell spellid) -> bool
{
    auto*      PSpell     = spell::GetSpell(spellid);
    const auto castTarget = [&]
    {
        if (PSpell->getValidTarget() == xi::TargetType::Self)
        {
            return EntityId(POwner);
        }

        return target;
    }();

    const auto* PTarget = castTarget.resolve<CBattleEntity>();
    if (PTarget == nullptr || gambits::IsSpellCovered(*this, spellid, PTarget))
    {
        return false;
    }

    standUp();
    POwner->PAI->PathFind->Clear();
    POwner->PAI->PathFind->LookAt(PTarget->loc.p);

    return CPlayerController::Cast(castTarget, spellid);
}

auto CCompanionController::Ability(const EntityId target, const uint16 abilityid) -> bool
{
    if (const auto* PTarget = target.resolve<CBattleEntity>())
    {
        POwner->PAI->PathFind->LookAt(PTarget->loc.p);
    }

    return CPlayerController::Ability(target, abilityid);
}

auto CCompanionController::RangedAttack(const EntityId target) -> bool
{
    const auto* PWeapon = dynamic_cast<CItemWeapon*>(POwner->m_Weapons[SLOT_RANGED]);
    const auto* PTarget = target.resolve<CBattleEntity>();
    if (PTarget == nullptr || POwner->PAI->PathFind->IsFollowingPath())
    {
        return false;
    }

    const auto delay = [&]() -> timer::duration
    {
        if (PWeapon != nullptr)
        {
            return std::chrono::milliseconds(PWeapon->getDelay());
        }

        return 10s;
    }();

    if (timer::now() - m_lastRangedAttack <= delay)
    {
        return false;
    }

    POwner->PAI->PathFind->LookAt(PTarget->loc.p);
    if (!CPlayerController::RangedAttack(target))
    {
        return false;
    }

    m_lastRangedAttack = timer::now();
    return true;
}

auto CCompanionController::GetGambits() const -> gambits::CGambitsContainer*
{
    return m_gambits.get();
}

auto CCompanionController::GetMaster() const -> CCharEntity*
{
    return zoneutils::GetChar(m_masterId);
}

auto CCompanionController::GetPartyPosition() const -> uint8
{
    const auto companions = companionutils::GetCalled(m_masterId);
    return static_cast<uint8>(std::ranges::find(companions, POwner) - companions.begin());
}

auto CCompanionController::GetTopEnmity() const -> CBattleEntity*
{
    const auto* PMob = dynamic_cast<CMobEntity*>(POwner->GetBattleTarget());
    if (PMob == nullptr)
    {
        return nullptr;
    }

    return PMob->PEnmityContainer->GetHighestEnmity();
}

auto CCompanionController::GetFallenMembers() const -> std::vector<CBattleEntity*>
{
    // A raise takes too long to cast with an enemy on the caster
    if (GetTopEnmity() == POwner)
    {
        return {};
    }

    return findFallen(kCastingRange);
}

auto CCompanionController::GetSpells() const -> CMobSpellContainer*
{
    return m_spells.get();
}

void CCompanionController::SetCombatDistance(const float combatDistance, const float tolerance)
{
    m_combatDistance  = combatDistance;
    m_combatTolerance = tolerance;
}

void CCompanionController::SetPlace(const Place place, const uint32 memberId)
{
    m_place         = place;
    m_placeMemberId = memberId;
}

void CCompanionController::SetGuards(const bool guards)
{
    m_guards = guards;
}

void CCompanionController::SetStays(const bool stays)
{
    m_stays = stays;
}

void CCompanionController::Replan()
{
    m_build = {};
}
