--!strict

local Players = game:GetService("Players")

local DEFAULT_MAX_STRING_LEN = 64

local playerBuckets: { [Player]: { [string]: number } } = {}

local RateLimitGuard = {
	Order = 15,
}

function RateLimitGuard.IsFiniteNumber(value: unknown): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

function RateLimitGuard.IsFiniteInt(value: unknown): boolean
	return RateLimitGuard.IsFiniteNumber(value) and math.floor(value :: number) == value
end

function RateLimitGuard.IsFiniteVector3(value: unknown): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	return RateLimitGuard.IsFiniteNumber(v.X)
		and RateLimitGuard.IsFiniteNumber(v.Y)
		and RateLimitGuard.IsFiniteNumber(v.Z)
end

function RateLimitGuard.IsValidString(value: unknown, maxLen: number?): boolean
	if typeof(value) ~= "string" then
		return false
	end
	local str = value :: string
	local limit = maxLen or DEFAULT_MAX_STRING_LEN
	return #str > 0 and #str <= limit
end

function RateLimitGuard.Allow(player: Player, bucket: string, minIntervalSeconds: number): boolean
	if player.Parent ~= Players then
		return false
	end
	if not RateLimitGuard.IsValidString(bucket, 64) then
		return false
	end
	if not RateLimitGuard.IsFiniteNumber(minIntervalSeconds) or minIntervalSeconds < 0 then
		return false
	end

	local buckets = playerBuckets[player]
	if not buckets then
		buckets = {}
		playerBuckets[player] = buckets
	end

	local now = os.clock()
	local lastAt = buckets[bucket] or 0
	if now - lastAt < minIntervalSeconds then
		return false
	end

	buckets[bucket] = now
	return true
end

function RateLimitGuard.Init() end

function RateLimitGuard.Start() end

function RateLimitGuard.OnPlayerAdded(_player: Player) end

function RateLimitGuard.OnPlayerRemoving(player: Player)
	playerBuckets[player] = nil
end

function RateLimitGuard.OnShutdown()
	table.clear(playerBuckets)
end

return table.freeze(RateLimitGuard)
