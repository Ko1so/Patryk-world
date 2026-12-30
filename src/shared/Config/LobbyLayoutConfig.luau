--!strict
-- M19-01: where everything in the lobby stands. One table for the server, the world builder and the
-- client. The map, the reasons and the measurements are in docs/LOBBY_LAYOUT.md.
--
-- The rule players learn: LEFT you buy, RIGHT you upgrade, STRAIGHT AHEAD you launch.
--
-- Studs in world space, north = -Z. Turn 0 = the front looks due south, where players come from, and
-- a positive turn faces the front towards the west. The front of every model is its local -Z.

export type Spot = {
	X: number,
	Z: number,
	Turn: number?,
	Lift: number?, -- height of the model's floor above the ground
}

-- Where tools/Builders/LobbyWorldBuilder put a model before M19 (Yaw = CFrame.Angles around Y)
export type LegacySpot = {
	X: number,
	Z: number,
	Yaw: number,
}

export type Sign = {
	Text: string,
	Color: Color3,
	-- Plank: wooden board on a stall's roof. Word: floating word above a machine.
	Kind: "Plank" | "Word",
	Height: number, -- middle of the sign above the station's floor
	Forward: number, -- studs from the station's origin towards its front
	Width: number,
	MaxDistance: number?,
}

export type Path = {
	Name: string,
	From: Vector3,
	To: Vector3,
	Width: number,
	Lift: number, -- small height differences keep overlapping paving from flickering
}

export type Pad = {
	Name: string,
	Center: Vector3,
	Radius: number,
	Lift: number,
}

export type Wing = {
	Name: string,
	Center: Vector3,
	Yaw: number,
	Width: number,
	Depth: number,
}

local BOARD_LIFT = 15
local TIMER_LIFT = 12

local LobbyLayoutConfig = {
	-- Models carry this number in the attribute "LayoutVersion" once they stand in the new place
	Version = 6,
	Gate = Vector3.new(0, 0, 5),
	PlazaCenter = Vector3.new(0, 0, 98),
	-- Free meadow for events; nothing permanent goes here
	EventMeadow = Vector3.new(-112, 0, 127),
	StatueScale = 1.8,
	GateSubtitle = "HIGHER GATE = STRONGER PET!",
	PlotOwnerSignLift = 7,
	PlotGatePillarSize = Vector3.new(1.5, 17.2, 1.5),
	PlotGatePillarLift = 3.5,
	StallLamp = table.freeze({ Height = 7.6, Forward = 3.5, Range = 13, Brightness = 0.55 }),
}

local SPOTS: { [string]: Spot } = {
	-- Left wing: shops, with the event timers above them
	Shop_Legs = { X = -38, Z = 9.5 },
	Shop_Gear = { X = -56.5, Z = 14.5 },
	RestockShopStation = { X = -74, Z = 19 },
	Board_EggIndex = { X = -91.5, Z = 24 },
	GlobalMythicTimer = { X = -66.5, Z = 8, Lift = TIMER_LIFT },
	GlobalEventTimer = { X = -66.5, Z = 8, Lift = TIMER_LIFT },
	-- Right wing: pet lab, with the leaderboards above it
	PetFuseMachine = { X = 39, Z = 11 },
	RebirthPedestal = { X = 61, Z = 17 }, -- the Overclock Breeder keeps its old tag
	EnchantMachine = { X = 82, Z = 22.5 },
	Board_TopRichest = { X = 41.5, Z = 1.5, Lift = BOARD_LIFT },
	Board_TopAltitude = { X = 63.5, Z = 7, Lift = BOARD_LIFT },
	Board_TopSupporters = { X = 85.5, Z = 13, Lift = BOARD_LIFT },
	-- The top 3 stand on the launch gate
	ChampionPodium = { X = 0, Z = 5, Lift = 26.7 },
	-- Plaza: free things west, packs east
	DailySpinStand = { X = -44, Z = 70, Turn = 30 },
	FreeRewardsChest = { X = -56, Z = 90, Turn = 30 },
	StarterPackPedestal = { X = 44, Z = 70, Turn = -30 },
	ForeverPackStand = { X = 56, Z = 90, Turn = -30 },
	ServerBoostTotem = { X = 84, Z = 92, Turn = -45 },
	VipGoldenLounge = { X = 112, Z = 127.5, Turn = 126 }, -- parallel to the two paths beside it
}

local LEGACY_SPOTS: { [string]: LegacySpot } = {
	Shop_Legs = { X = -84, Z = 56, Yaw = 24 },
	Shop_Gear = { X = 84, Z = 56, Yaw = -24 },
	Board_EggIndex = { X = -86, Z = 134, Yaw = 58 },
	GlobalMythicTimer = { X = -78, Z = 18, Yaw = math.deg(math.atan2(-78, -80)) },
}

-- One word per station (three where two are needed to be understood)
LobbyLayoutConfig.Signs = table.freeze({
	Shop_Legs = {
		Text = "LEGS",
		Color = Color3.fromRGB(46, 190, 150),
		Kind = "Plank",
		Height = 13.9,
		Forward = 2.2,
		Width = 12.5,
	},
	Shop_Gear = {
		Text = "GEAR",
		Color = Color3.fromRGB(236, 170, 30),
		Kind = "Plank",
		Height = 13.9,
		Forward = 2.2,
		Width = 12.5,
	},
	RestockShopStation = {
		Text = "RESTOCK",
		Color = Color3.fromRGB(56, 140, 235),
		Kind = "Plank",
		Height = 14.6,
		Forward = 2.2,
		Width = 12.5,
	},
	Board_EggIndex = {
		Text = "INDEX",
		Color = Color3.fromRGB(150, 90, 225),
		Kind = "Plank",
		Height = 13.9,
		Forward = 2.2,
		Width = 12.5,
	},
	PetFuseMachine = {
		Text = "FUSE",
		Color = Color3.fromRGB(255, 120, 235),
		Kind = "Word",
		Height = 12.4,
		Forward = 7.5,
		Width = 8,
		MaxDistance = 80,
	},
	RebirthPedestal = {
		Text = "OVERCLOCK",
		Color = Color3.fromRGB(255, 214, 70),
		Kind = "Word",
		Height = 16.2,
		Forward = 0,
		Width = 13,
		MaxDistance = 80,
	},
	EnchantMachine = {
		Text = "ENCHANT",
		Color = Color3.fromRGB(110, 235, 255),
		Kind = "Word",
		Height = 13.6,
		Forward = 0,
		Width = 11,
		MaxDistance = 80,
	},
	DailySpinStand = {
		Text = "FREE SPIN",
		Color = Color3.fromRGB(255, 226, 80),
		Kind = "Word",
		Height = 15.4,
		Forward = 0,
		Width = 11,
		MaxDistance = 90,
	},
	FreeRewardsChest = {
		Text = "FREE GIFTS",
		Color = Color3.fromRGB(110, 255, 140),
		Kind = "Word",
		Height = 10.4,
		Forward = 0,
		Width = 12,
		MaxDistance = 90,
	},
	StarterPackPedestal = {
		Text = "STARTER PACK",
		Color = Color3.fromRGB(90, 240, 255),
		Kind = "Word",
		Height = 11.6,
		Forward = 0,
		Width = 14,
		MaxDistance = 90,
	},
	ForeverPackStand = {
		Text = "FOREVER PACK",
		Color = Color3.fromRGB(255, 140, 210),
		Kind = "Word",
		Height = 13.6,
		Forward = 0,
		Width = 14,
		MaxDistance = 90,
	},
	ServerBoostTotem = {
		Text = "BOOST",
		Color = Color3.fromRGB(120, 255, 230),
		Kind = "Word",
		Height = 25.4,
		Forward = 0,
		Width = 9,
		MaxDistance = 90,
	},
	VipGoldenLounge = {
		Text = "VIP",
		Color = Color3.fromRGB(255, 214, 70),
		Kind = "Word",
		Height = 25.6,
		Forward = 0,
		Width = 8,
		MaxDistance = 110,
	},
} :: { [string]: Sign })

local paths: { Path } = {
	{
		Name = "Path_Gate",
		From = Vector3.new(0, 0, 48),
		To = Vector3.new(0, 0, 4),
		Width = 20,
		Lift = 0.04,
	},
}
local pads: { Pad } = {
	{ Name = "Pad_Forecourt", Center = Vector3.new(0, 0, 28), Radius = 22, Lift = 0.05 },
	{ Name = "Pad_BoostTotem", Center = Vector3.new(84, 0, 92), Radius = 12, Lift = 0.012 },
	{ Name = "Pad_VipLounge", Center = Vector3.new(112, 0, 127.5), Radius = 24, Lift = 0.012 },
}
-- The same on both sides: a path from every plot to the gate and a pad under each plaza station
for _, side in { { S = -1, Name = "West" }, { S = 1, Name = "East" } } do
	local s = side.S
	table.insert(paths, {
		Name = "Path_NorthPlot" .. side.Name, -- plots 1 and 8
		From = Vector3.new(s * 164, 0, 58),
		To = Vector3.new(s * 12, 0, 17),
		Width = 12,
		Lift = 0,
	})
	table.insert(paths, {
		Name = "Path_MiddlePlot" .. side.Name, -- plots 2 and 7
		From = Vector3.new(s * 164, 0, 130),
		To = Vector3.new(s * 14, 0, 23),
		Width = 12,
		Lift = 0.01,
	})
	table.insert(paths, {
		Name = "Path_SouthPlot" .. side.Name, -- plots 3 and 6
		From = Vector3.new(s * 164, 0, 200),
		To = Vector3.new(s * 46, 0, 112),
		Width = 10,
		Lift = 0.02,
	})
	table.insert(paths, {
		Name = "Path_BackPlot" .. side.Name, -- plots 4 and 5
		From = Vector3.new(s * 52, 0, 166),
		To = Vector3.new(s * 34, 0, 138),
		Width = 10,
		Lift = 0.03,
	})
	table.insert(pads, {
		Name = "Pad_PlazaNorth" .. side.Name,
		Center = Vector3.new(s * 44, 0, 70),
		Radius = 10,
		Lift = 0.012,
	})
	table.insert(pads, {
		Name = "Pad_PlazaMiddle" .. side.Name,
		Center = Vector3.new(s * 56, 0, 90),
		Radius = 10,
		Lift = 0.014,
	})
end

LobbyLayoutConfig.Paths = table.freeze(paths)
LobbyLayoutConfig.Pads = table.freeze(pads)
LobbyLayoutConfig.Wings = table.freeze({
	{ Name = "Wing_Shops", Center = Vector3.new(-65, 0, 17), Yaw = 15.2, Width = 80, Depth = 18 },
	{
		Name = "Wing_PetLab",
		Center = Vector3.new(60.5, 0, 16),
		Yaw = -15.2,
		Width = 72,
		Depth = 18,
	},
} :: { Wing })

-- Clear of every path, pad and station
LobbyLayoutConfig.Lanterns = table.freeze({
	Vector3.new(-106, 0, 53),
	Vector3.new(106, 0, 53),
	Vector3.new(-68, 0, 73),
	Vector3.new(68, 0, 73),
	Vector3.new(-62, 0, 140),
	Vector3.new(62, 0, 140),
})
LobbyLayoutConfig.Planters = table.freeze({
	Vector3.new(-57, 0, 41),
	Vector3.new(57, 0, 41),
	Vector3.new(-112, 0, 66),
	Vector3.new(112, 0, 66),
	Vector3.new(-70, 0, 110),
	Vector3.new(70, 0, 110),
	Vector3.new(-18, 0, 151),
	Vector3.new(18, 0, 151),
})

-- Floor of the model, looking out of its front
function LobbyLayoutConfig.GetCFrame(name: string): CFrame
	local spot = SPOTS[name]
	if not spot then
		error("[LobbyLayoutConfig] Unknown lobby spot: " .. name)
	end
	local turn = math.rad(spot.Turn or 0)
	local floor = Vector3.new(spot.X, spot.Lift or 0, spot.Z)
	return CFrame.lookAt(floor, floor + Vector3.new(-math.sin(turn), 0, math.cos(turn)))
end

-- Where a model from an older world file stands; nil when it was never built by the world builder
function LobbyLayoutConfig.GetLegacyCFrame(name: string): CFrame?
	local spot = LEGACY_SPOTS[name]
	if not spot then
		return nil
	end
	return CFrame.new(spot.X, 0, spot.Z) * CFrame.Angles(0, math.rad(spot.Yaw), 0)
end

return table.freeze(LobbyLayoutConfig)
