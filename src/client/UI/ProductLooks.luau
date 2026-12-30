--!strict
-- M17-03: the picture and the one-line promise of every Robux pass and product, shared by the shop
-- and the gift window. Pure data (no Init/Start). Prices and names stay in the shared configs.

export type Look = {
	Icon: string?,
	-- Drawn as a 3D egg where there is room, otherwise as the egg icon
	Egg: string?,
	Detail: string,
}

local LOOKS: { [string]: Look } = {
	VIP = { Icon = "Crown", Detail = "1.5x cash and 1.5x jump power" },
	DoubleCash = { Icon = "Cash", Detail = "All your pets earn double" },
	DoublePower = { Icon = "Rocket", Detail = "Train your jump twice as fast" },
	SuperLucky = { Icon = "Clover", Detail = "+50% egg luck on every jump" },
	ExtraPetSlots = { Icon = "Bunny", Detail = "Equip 4 more pets" },
	InstantHatch = { Icon = "Bolt", Detail = "2x faster eggs and auto collect" },
	StarterPack99 = { Icon = "Gift", Detail = "The one-time starter pack" },
	ServerLuck2x15m = { Icon = "Clover", Detail = "For everyone here, 15 minutes" },
	ServerCash2x15m = { Icon = "Cash", Detail = "For everyone here, 15 minutes" },
	InstantHatchAll = { Icon = "Bolt", Detail = "Finishes all your eggs now" },
	ExtraSpin1 = { Icon = "Wheel", Detail = "One more spin of the wheel" },
	ExtraSpin5 = { Icon = "Wheel", Detail = "Five more spins of the wheel" },
	ExclusiveEggPack = { Egg = "Creator", Detail = "Creator egg, Brainrot egg and $5,000" },
	CashBundleSmall = { Icon = "Cash", Detail = "$25,000 right away" },
	CashBundleMega = { Egg = "Cosmic", Detail = "3 top eggs, $250,000 and server luck" },
}

local ProductLooks = {}

function ProductLooks.Get(id: string): Look?
	return LOOKS[id]
end

return table.freeze(ProductLooks)
