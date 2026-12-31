--!strict
-- M18: easing curves by name. Input and output 0..1; Back, Elastic and Spring go past 1 on the way.

export type Curve = (a: number) -> number

local function bounceOut(a: number): number
	if a < 1 / 2.75 then
		return 7.5625 * a * a
	elseif a < 2 / 2.75 then
		a -= 1.5 / 2.75
		return 7.5625 * a * a + 0.75
	elseif a < 2.5 / 2.75 then
		a -= 2.25 / 2.75
		return 7.5625 * a * a + 0.9375
	end
	a -= 2.625 / 2.75
	return 7.5625 * a * a + 0.984375
end

local HatchEase: { [string]: Curve } = {
	Linear = function(a)
		return a
	end,
	InSine = function(a)
		return 1 - math.cos(a * math.pi / 2)
	end,
	OutSine = function(a)
		return math.sin(a * math.pi / 2)
	end,
	InOutSine = function(a)
		return 0.5 - 0.5 * math.cos(a * math.pi)
	end,
	InQuad = function(a)
		return a * a
	end,
	OutQuad = function(a)
		return 1 - (1 - a) * (1 - a)
	end,
	InOutQuad = function(a)
		return if a < 0.5 then 2 * a * a else 1 - (2 - 2 * a) ^ 2 / 2
	end,
	InCubic = function(a)
		return a ^ 3
	end,
	OutCubic = function(a)
		return 1 - (1 - a) ^ 3
	end,
	InOutCubic = function(a)
		return if a < 0.5 then 4 * a ^ 3 else 1 - (2 - 2 * a) ^ 3 / 2
	end,
	InQuint = function(a)
		return a ^ 5
	end,
	OutQuint = function(a)
		return 1 - (1 - a) ^ 5
	end,
	InExpo = function(a)
		return if a <= 0 then 0 else 2 ^ (10 * a - 10)
	end,
	OutExpo = function(a)
		return if a >= 1 then 1 else 1 - 2 ^ (-10 * a)
	end,
	InBack = function(a)
		return 2.70158 * a ^ 3 - 1.70158 * a * a
	end,
	OutBack = function(a)
		return 1 + 2.70158 * (a - 1) ^ 3 + 1.70158 * (a - 1) ^ 2
	end,
	OutElastic = function(a)
		if a <= 0 or a >= 1 then
			return math.clamp(a, 0, 1)
		end
		return 2 ^ (-10 * a) * math.sin((a * 10 - 0.75) * (2 * math.pi) / 3) + 1
	end,
	OutBounce = bounceOut,
	-- One soft overshoot, no ringing: good for landings
	Spring = function(a)
		return 1 - math.exp(-6 * a) * math.cos(9 * a) * (1 - a)
	end,
	-- 0 -> 1 -> 0
	Pulse = function(a)
		return math.sin(a * math.pi)
	end,
	-- Fast up, slow down: 0 -> 1 -> 0
	Hit = function(a)
		return if a < 0.15 then a / 0.15 else (1 - (a - 0.15) / 0.85) ^ 2
	end,
}

return table.freeze(HatchEase)
