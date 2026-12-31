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

#include "lag_report.h"

#include "common/logging.h"
#include "common/settings.h"

#include "entities/char_entity.h"
#include "map_session.h"

#include <algorithm>

namespace
{

constexpr auto kLongWait = std::chrono::milliseconds(300);
constexpr auto kPeriod   = std::chrono::minutes(1);

struct Worst
{
    timer::duration late{};
    timer::duration zoneTick{};
    std::string     zone;
    timer::duration silence{}; // Between two datagrams of the client
    timer::duration queue{};   // Until the client got everything that waited
    std::size_t     waiting{};
    std::size_t     messages{};
    std::size_t     bytes{};
    std::size_t     datagrams{};
};

Worst             worst;
timer::time_point lastHeartbeat;
timer::time_point reportAt;

auto isOn() -> bool
{
    return settings::get<bool>("logging.LAG_REPORT");
}

auto toMs(const timer::duration duration) -> int64
{
    return std::chrono::duration_cast<std::chrono::milliseconds>(duration).count();
}

} // namespace

namespace lagreport
{

void heartbeat()
{
    const auto now   = timer::now();
    const auto late  = now - lastHeartbeat - kHeartbeat;
    const bool first = lastHeartbeat == timer::time_point{};
    lastHeartbeat    = now;
    if (first || !isOn())
    {
        return;
    }

    worst.late = std::max(worst.late, late);
    if (late > kLongWait)
    {
        ShowWarningFmt("Lag: the server was busy for {} ms", toMs(late));
    }

    if (now < reportAt)
    {
        return;
    }

    reportAt = now + kPeriod;
    if (worst.datagrams > 0)
    {
        ShowInfoFmt("Lag: worst of a minute: busy {} ms, zone {} {} ms, client silent {} ms, queue {} ms with {} messages. Sent {} messages, {} bytes, {} datagrams",
                    toMs(worst.late),
                    worst.zone,
                    toMs(worst.zoneTick),
                    toMs(worst.silence),
                    toMs(worst.queue),
                    worst.waiting,
                    worst.messages,
                    worst.bytes,
                    worst.datagrams);
    }

    worst = {};
}

void zoneTicked(const std::string& zone, const timer::duration took)
{
    if (took > worst.zoneTick)
    {
        worst.zoneTick = took;
        worst.zone     = zone;
    }
}

void received(MapSession& session)
{
    const auto now       = timer::now();
    const auto silence   = now - session.lastReceived;
    const bool first     = session.lastReceived == timer::time_point{};
    session.lastReceived = now;

    // Loading a zone takes long by itself
    if (first || !isOn() || !session.canZoneOut())
    {
        return;
    }

    worst.silence = std::max(worst.silence, silence);
    if (silence > std::chrono::seconds(1))
    {
        ShowWarningFmt("Lag: the client sent nothing for {} ms", toMs(silence));
    }
}

void sent(MapSession& session, const std::size_t messages, const std::size_t bytes, const std::size_t waiting)
{
    if (!isOn() || !session.canZoneOut())
    {
        session.queueSince = {};
        return;
    }

    ++worst.datagrams;
    worst.messages += messages;
    worst.bytes += bytes;
    worst.waiting = std::max(worst.waiting, waiting);

    const auto now = timer::now();
    if (waiting > 0)
    {
        if (session.queueSince == timer::time_point{})
        {
            session.queueSince = now;
            session.queueStart = waiting;
        }

        return;
    }

    if (session.queueSince == timer::time_point{})
    {
        return;
    }

    const auto took    = now - session.queueSince;
    session.queueSince = {};
    worst.queue        = std::max(worst.queue, took);
    if (took > kLongWait)
    {
        ShowWarningFmt("Lag: {} messages did not fit at once, and the last one left {} ms later", session.queueStart, toMs(took));
    }
}

} // namespace lagreport
