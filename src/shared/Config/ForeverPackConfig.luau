--!strict
-- [DEV 3] Forever Pack: an 8-step track that repeats with bigger rewards and resets daily (UTC).
-- A paid sequence that leads to a random item counts as a paid random item as a whole, so players
-- with ArePaidRandomItemsRestricted get a fully fixed track (Restricted) at the same prices.

local RewardConfig = require(script.Parent:WaitForChild("RewardConfig") :: ModuleScript)

type RewardDef = RewardConfig.RewardDef

export type ForeverStepDef = {
	Step: number,
	ProductKey: string?, -- nil = FREE step
	RobuxPrice: number,
	Rewards: { RewardDef },
	Restricted: { RewardDef },
}

local function r(def: RewardDef): RewardDef
	return table.freeze(def)
end

local function step(
	index: number,
	productKey: string?,
	price: number,
	rewards: { RewardDef },
	restricted: { RewardDef }?
): ForeverStepDef
	return table.freeze({
		Step = index,
		ProductKey = productKey,
		RobuxPrice = price,
		Rewards = table.freeze(rewards),
		Restricted = table.freeze(restricted or rewards),
	})
end

local STEPS: { ForeverStepDef } = table.freeze({
	step(1, nil, 0, {
		r({ Kind = "Cash", Label = "$500 Cash", Amount = 500 }),
	}, {
		r({ Kind = "JumpPower", Label = "+50 Jump Power", Amount = 50 }),
	}),
	step(2, "ForeverStep49", 49, {
		r({ Kind = "Egg", Label = "Festive Egg", Amount = 1, EggRarity = "Festive" }),
		r({ Kind = "Luck", Label = "10m 2x Luck", Amount = 600 }),
	}, {
		r({ Kind = "Pet", Label = "Heist Courier Hare", Amount = 1, ItemId = "CourierHare" }),
		r({ Kind = "Heat", Label = "10m 2x Heat", Amount = 600 }),
	}),
	step(3, nil, 0, {
		r({ Kind = "JumpPower", Label = "+150 Jump Power", Amount = 150 }),
	}),
	step(4, "ForeverStep99", 99, {
		r({ Kind = "Egg", Label = "Brainrot Egg", Amount = 1, EggRarity = "Brainrot" }),
		r({ Kind = "Heat", Label = "15m 2x Heat", Amount = 900 }),
	}, {
		r({ Kind = "Pet", Label = "Lockpick Bunny", Amount = 1, ItemId = "LockpickBunny" }),
		r({ Kind = "Heat", Label = "15m 2x Heat", Amount = 900 }),
	}),
	step(5, nil, 0, {
		r({ Kind = "Spin", Label = "2x Wheel Spin", Amount = 2 }),
	}, {
		r({ Kind = "JumpPower", Label = "+200 Jump Power", Amount = 200 }),
	}),
	step(6, "ForeverStep199", 199, {
		r({
			Kind = "InstantHatch",
			Label = "Mutated Creator Pet",
			Amount = 1,
			EggRarity = "Creator",
			GuaranteedMutation = true,
		}),
	}, {
		r({ Kind = "Pet", Label = "Getaway Patrik", Amount = 1, ItemId = "GetawayPatrik" }),
	}),
	step(7, nil, 0, {
		r({ Kind = "Cash", Label = "$5,000 Cash", Amount = 5000 }),
	}, {
		r({ Kind = "JumpPower", Label = "+400 Jump Power", Amount = 400 }),
	}),
	step(8, "ForeverStep399", 399, {
		r({
			Kind = "InstantHatch",
			Label = "Mythic Pet (3% HUGE)",
			Amount = 1,
			EggRarity = "Mythic",
			HugeChancePercent = 3,
		}),
	}, {
		r({ Kind = "Pet", Label = "Deadpan Patrik", Amount = 1, ItemId = "DeadpanPatrik" }),
	}),
})

local CYCLE_BONUS = 0.5
local MAX_CYCLE_SCALE = 10

local ForeverPackConfig = {
	Steps = STEPS,
	StepCount = #STEPS,
	VisibleCards = 5,
}

function ForeverPackConfig.GetDayKey(unixNow: number): string
	return os.date("!%Y-%m-%d", unixNow) :: string
end

-- Absolute step 1..infinity -> step definition and 1-based cycle number.
function ForeverPackConfig.Resolve(absoluteStep: number): (ForeverStepDef, number)
	local zeroBased = math.max(1, math.floor(absoluteStep)) - 1
	return STEPS[zeroBased % #STEPS + 1], zeroBased // #STEPS + 1
end

function ForeverPackConfig.GetByProductKey(productKey: string): ForeverStepDef?
	for _, def in STEPS do
		if def.ProductKey == productKey then
			return def
		end
	end
	return nil
end

-- Cash, Jump Power, Heat and Luck grow by 50% per completed cycle (capped at 10x).
function ForeverPackConfig.GetRewards(
	def: ForeverStepDef,
	cycle: number,
	isRestricted: boolean
): { RewardDef }
	local source = if isRestricted then def.Restricted else def.Rewards
	local scale = math.min(MAX_CYCLE_SCALE, 1 + CYCLE_BONUS * (math.max(1, cycle) - 1))
	if scale == 1 then
		return source
	end
	local scaled: { RewardDef } = {}
	for i, reward in source do
		local copy = table.clone(reward)
		if reward.Kind == "Cash" then
			copy.Amount = math.floor(reward.Amount * scale)
			copy.Label = string.format("$%d Cash", copy.Amount)
		elseif reward.Kind == "JumpPower" then
			copy.Amount = math.floor(reward.Amount * scale)
			copy.Label = string.format("+%d Jump Power", copy.Amount)
		elseif reward.Kind == "Heat" then
			copy.Amount = math.floor(reward.Amount * scale)
			copy.Label = string.format("%dm 2x Heat", copy.Amount // 60)
		elseif reward.Kind == "Luck" then
			copy.Amount = math.floor(reward.Amount * scale)
			copy.Label = string.format("%dm 2x Luck", copy.Amount // 60)
		end
		scaled[i] = copy
	end
	return scaled
end

return table.freeze(ForeverPackConfig)
