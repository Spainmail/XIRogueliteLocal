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

#include "ai/helpers/gambits_host.h"
#include "data/enums/job.h"
#include "player_controller.h"

#include <memory>
#include <vector>

class CItemEquipment;

// Plays a character that no game client controls. It follows, fights with gambits, rests and raises.
// The approach comes from the squad characters of XI: Forever Offline (GPL v3).
class CCompanionController final : public CPlayerController, public gambits::IGambitsHost
{
public:
    CCompanionController(CCharEntity* PChar, uint32 masterId);
    ~CCompanionController() override;

    auto Tick(timer::time_point tick) -> Task<void> override;
    auto Cast(EntityId target, xi::Spell spellid) -> bool override;
    auto Ability(EntityId target, uint16 abilityid) -> bool override;
    auto RangedAttack(EntityId target) -> bool override;

    auto GetGambits() const -> gambits::CGambitsContainer* override;
    auto GetMaster() const -> CCharEntity* override;
    auto GetPartyPosition() const -> uint8 override;
    auto GetTopEnmity() const -> CBattleEntity* override;
    auto GetFallenMembers() const -> std::vector<CBattleEntity*> override;
    auto GetSpells() const -> CMobSpellContainer* override;

    // In a fight. Takes the values of xi.trust.movementType, or a distance between the edges of both,
    // and how much nearer or farther is as good.
    void SetCombatDistance(float combatDistance, float tolerance);

    // Where it stands in a fight. Mirrors xi.companion.place.
    enum class Place : uint8
    {
        Anywhere     = 0,
        Nearest      = 1, // Nearer than all others, as Decoy Shot wants it
        Behind       = 2,
        Side         = 3,
        BehindMember = 4, // With the member between itself and the enemy, for Trick Attack and Decoy Shot
    };

    void SetPlace(Place place, uint32 memberId);
    void SetGuards(bool guards); // Takes on other enemies that attack the party
    void SetStays(bool stays);   // Does not move
    void Replan();               // Chooses skills, spells and tactics again

private:
    // What decides its skills, spells and tactics
    struct Build
    {
        xi::Job               mainJob{ xi::Job::NONE };
        xi::Job               subJob{ xi::Job::NONE };
        uint8                 mainLevel{};
        uint8                 subLevel{};
        const CItemEquipment* PMain{};
        const CItemEquipment* PSub{};
        const CItemEquipment* PRanged{};
        const CItemEquipment* PAmmo{};

        auto operator==(const Build& other) const -> bool = default;
    };

    void updateBuild();
    void syncBattlefield() const;
    void followToZone() const;
    void answerRaise() const;

    auto combatTick(timer::time_point tick) -> Task<void>;
    auto idleTick(timer::time_point tick) -> Task<void>;
    auto raiseTick(timer::time_point tick) -> Task<bool>;
    auto recoverTick(timer::time_point tick) -> Task<bool>;
    auto jobTick(timer::time_point tick) -> bool;
    void restTick(timer::time_point tick);
    void matchSpeed(float apart) const;
    void standUp() const;

    auto wantsToEngage() const -> bool;
    void updateFightsAlone();
    auto findAttacker(const CBattleEntity* PExcept = nullptr) const -> CBattleEntity*;
    auto findFallen(float range) const -> std::vector<CBattleEntity*>;
    auto followTarget() const -> CBattleEntity*;

    void positionForCombat(const CBattleEntity* PTarget, timer::time_point tick);
    auto takePlace(const CBattleEntity* PTarget, timer::time_point tick) -> bool;
    auto shootingRange(const CBattleEntity* PTarget) const -> float;
    auto findShootingSpot(position_t spot) const -> Maybe<position_t>;
    void keepRange(const CBattleEntity* PTarget, timer::time_point tick);
    void spreadOut(const CBattleEntity* PTarget) const;
    void moveInRange(const CBattleEntity* PTarget, float range, timer::time_point tick) const;

    uint32 m_masterId;
    Build  m_build{};

    std::unique_ptr<gambits::CGambitsContainer> m_gambits;
    std::unique_ptr<CMobSpellContainer>         m_spells;

    float  m_combatDistance{};
    float  m_combatTolerance{};
    Place  m_place{ Place::Anywhere };
    uint32 m_placeMemberId{};
    bool   m_guards{ false };
    bool   m_stays{ false };
    bool   m_fightsAlone{ false }; // From the player's defeat until the player fights again or nothing attacks the party

    timer::time_point m_nextJobAction{};
    timer::time_point m_nextAggroCheck{};
    timer::time_point m_lastRangedAttack{};
    timer::time_point m_lastReposition{};
    timer::time_point m_lastRecovery{};

    position_t        m_masterPosition{};
    timer::time_point m_masterMoved{};
};
