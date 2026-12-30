--!strict
-- [DEV 3] Hourly live events. The schedule is a pure function of UTC time, so every server in the
-- world starts and ends the same event at the same second without any messaging.

export type GlobalEventDef = {
	Id: string,
	DisplayName: string,
	Icon: string,
	StartMinute: number,
	DurationSeconds: number,
	LuckBonus: number,
	Summary: string,
	AccentColor: Color3,
	SkyTint: Color3,
}

local SECONDS_PER_HOUR = 3600

local METEOR: GlobalEventDef = table.freeze({
	Id = "KapustochkaMeteorShower",
	DisplayName = "METEOR SHOWER",
	Icon = "☄️",
	StartMinute = 0,
	DurationSeconds = 600,
	LuckBonus = 2.0,
	Summary = "+200% Egg Luck · Kapustochka Blessed mutations",
	AccentColor = Color3.fromRGB(92, 240, 120),
	SkyTint = Color3.fromRGB(214, 255, 196),
})

local BRAINROT: GlobalEventDef = table.freeze({
	Id = "BrainrotInvasion",
	DisplayName = "BRAINROT INVASION",
	Icon = "🎵",
	StartMinute = 30,
	DurationSeconds = 600,
	LuckBonus = 1.0,
	Summary = "+100% Egg Luck · Phonk Overcharged mutations",
	AccentColor = Color3.fromRGB(196, 92, 255),
	SkyTint = Color3.fromRGB(232, 200, 255),
})

local LIST: { GlobalEventDef } = table.freeze({ METEOR, BRAINROT })

local GlobalEventConfig = {
	List = LIST,
	MeteorId = METEOR.Id,
	BrainrotId = BRAINROT.Id,
	SponsoredDurationSeconds = 600,
	MegaLuckMultiplier = 2, -- "Mega" admin events double the event's luck bonus
	AdminEventEggRarity = "Festive" :: "Festive",
	-- The experience is owned by a user, not a group, so teammates who should see the event admin
	-- panel in live servers are listed here by UserId. The owner and Studio always have access.
	AdminUserIds = table.freeze({}) :: { number },
}

function GlobalEventConfig.GetById(id: string): GlobalEventDef?
	for _, def in LIST do
		if def.Id == id then
			return def
		end
	end
	return nil
end

-- Returns the scheduled event running at `unixNow`, and the unix time it ends.
function GlobalEventConfig.GetScheduledAt(unixNow: number): (GlobalEventDef?, number)
	local hourStart = unixNow - (unixNow % SECONDS_PER_HOUR)
	for _, def in LIST do
		local startsAt = hourStart + def.StartMinute * 60
		if unixNow >= startsAt and unixNow < startsAt + def.DurationSeconds then
			return def, startsAt + def.DurationSeconds
		end
	end
	return nil, 0
end

-- Returns the next event that has not started yet, and the unix time it starts.
function GlobalEventConfig.GetNextAfter(unixNow: number): (GlobalEventDef, number)
	local hourStart = unixNow - (unixNow % SECONDS_PER_HOUR)
	local bestDef = LIST[1]
	local bestAt = math.huge
	for _, def in LIST do
		local startsAt = hourStart + def.StartMinute * 60
		if startsAt <= unixNow then
			startsAt += SECONDS_PER_HOUR
		end
		if startsAt < bestAt then
			bestDef, bestAt = def, startsAt
		end
	end
	return bestDef, bestAt
end

return table.freeze(GlobalEventConfig)
