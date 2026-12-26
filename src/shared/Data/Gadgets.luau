--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local gadgetList: { Types.GadgetDef } = {
	table.freeze({
		Id = "TurboBoost",
		DisplayName = "Turbo Boost",
		Description = "+40% speed boost for 3.5 seconds",
		Duration = 3.5,
		Power = 1.4,
		Phase = 1,
	}),
	table.freeze({
		Id = "BananaPeel",
		DisplayName = "Banana Peel",
		Description = "Drops a slippery trap behind you",
		Duration = 1.5,
		Power = 35,
		Phase = 1,
	}),
	table.freeze({
		Id = "Shockwave",
		DisplayName = "Shockwave",
		Description = "Blasts nearby runners sideways",
		Duration = 0.8,
		Power = 55,
		Phase = 2,
	}),
	table.freeze({
		Id = "Shield",
		DisplayName = "Energy Shield",
		Description = "Blocks the next PvP hit or banana slip for 6s",
		Duration = 6.0,
		Power = 1,
		Phase = 2,
	}),
	table.freeze({
		Id = "CoinMagnet",
		DisplayName = "Coin Magnet",
		Description = "Pulls nearby coins toward you for 8s",
		Duration = 8.0,
		Power = 32,
		Phase = 2,
	}),
	table.freeze({
		Id = "SmokeBomb",
		DisplayName = "Smoke Bomb",
		Description = "Drops a blinding smoke cloud behind you for 4s",
		Duration = 4.0,
		Power = 20,
		Phase = 2,
	}),
}

local byId: { [string]: Types.GadgetDef } = {}
local sprint1Pool: { Types.GadgetId } = {}
local allPool: { Types.GadgetId } = {}

for _, def in gadgetList do
	byId[def.Id] = def
	table.insert(allPool, def.Id)
	if def.Phase == 1 then
		table.insert(sprint1Pool, def.Id)
	end
end

local Gadgets = {
	List = table.freeze(gadgetList),
	ById = table.freeze(byId),
	Sprint1Pool = table.freeze(sprint1Pool),
	AllPool = table.freeze(allPool),
}

function Gadgets.GetById(gadgetId: string): Types.GadgetDef?
	return byId[gadgetId]
end

return table.freeze(Gadgets)
