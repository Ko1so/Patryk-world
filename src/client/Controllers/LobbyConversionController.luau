--!strict
-- M11-04 & M11-05 Client Controller: LobbyConversionController (Order = 63).
--   1. Floats & rotates a live 3D Egg Showcase (Brainrot / Creator / Cosmic / Festive) atop the
--      StarterPackPedestal right beside Spawn!
--   2. Wires StarterPackPedestal & DailySpinStand ProximityPrompts cleanly.
--   3. Shows a slim notice whenever 2x Server Luck or 2x Server Cash is active, crediting the player
--      who gifted it to the server.
-- The starter pack offer itself is in the OFFERS panel (MonetizationDockController).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local EggModelFactory = require(UtilsFolder:WaitForChild("EggModelFactory") :: ModuleScript)
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local ClientRoot = script.Parent.Parent
local ControllersFolder = ClientRoot:WaitForChild("Controllers")
local DailyHubController =
	require(ControllersFolder:WaitForChild("DailyHubController") :: ModuleScript)
local MonetizationDockController =
	require(ControllersFolder:WaitForChild("MonetizationDockController") :: ModuleScript)
local StationPromptController =
	require(ControllersFolder:WaitForChild("StationPromptController") :: ModuleScript)
local UIFolder = ClientRoot:WaitForChild("UI")
local ExclusiveShopView = require(UIFolder:WaitForChild("ExclusiveShopView") :: ModuleScript)
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local StarterPackView = require(UIFolder:WaitForChild("StarterPackView") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type ShowcaseEgg = {
	Model: Model,
	SubParts: { EggModelFactory.EggSubPartOffset },
}

-- Only the eggs that are actually inside StarterPack99
local SHOWCASE_CYCLE: { EggRarity } = { "Brainrot", "Festive" }
local CYCLE_SECONDS = 4.5

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local showcaseAnchor: BasePart? = nil
local showcasePrompt: ProximityPrompt? = nil
local showcaseEggs: { ShowcaseEgg } = {}
local showcaseIdx = 1

local boostBanner: Frame? = nil
local boostLabel: TextLabel? = nil

local serverLuckEndsAt = 0
local serverCashEndsAt = 0
local serverSponsor = ""
local initialized = false

local function clearShowcaseEggs()
	for _, entry in showcaseEggs do
		entry.Model:Destroy()
	end
	table.clear(showcaseEggs)
end

local function showShowcaseIndex(index: number)
	local anchor = showcaseAnchor
	local targetParent = if anchor then anchor.Parent else nil
	for i, entry in showcaseEggs do
		entry.Model.Parent = if i == index then targetParent else nil
	end
end

local function buildShowcaseEggs()
	clearShowcaseEggs()
	local anchor = showcaseAnchor
	if not anchor or not anchor.Parent then
		return
	end
	for _, rarity in SHOWCASE_CYCLE do
		local built = EggModelFactory.BuildEggModel(rarity, {
			Name = "StarterPedestalDisplayEgg_" .. rarity,
			Scale = 1.55,
			CFrame = anchor.CFrame + Vector3.new(0, 4.0, 0),
			Anchored = true,
			AllowTouch = false,
			IsCarried = false,
			IncludeGlow = false, -- its light would tint the whole plaza
		})
		table.insert(showcaseEggs, {
			Model = built.Model,
			SubParts = built.SubParts,
		})
	end
	showcaseIdx = 1
	showShowcaseIndex(showcaseIdx)
end

local function refreshPedestalPrompt()
	local prompt = showcasePrompt
	if not prompt or not prompt.Parent then
		return
	end
	local inTutorial = localPlayer:GetAttribute("IsInFTUE") == true
	prompt.Enabled = not inTutorial
	if localPlayer:GetAttribute("StarterPackOwned") == true then
		prompt.ActionText = "Open Offers"
		prompt.ObjectText = "Starter Pack Owned"
	elseif
		localPlayer:GetAttribute("PaidRandomItemsChecked") == true
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	then
		prompt.ActionText = "View Exclusive Pets"
		prompt.ObjectText = "Starter Pack"
	else
		prompt.ActionText = "View Starter Pack"
		prompt.ObjectText = "Starter Pack"
	end
end

-- The pedestal's parts stream in after the pedestal itself, and can stream out and back in later
local function bindStarterPedestal(pedestal: Instance)
	local function useAnchor(child: Instance)
		if child.Name == "ShowcaseAnchor" and child:IsA("BasePart") then
			showcaseAnchor = child
			buildShowcaseEggs()
			local prompt = child:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				showcasePrompt = prompt
				refreshPedestalPrompt()
			end
			globalJanitor:Add(child.ChildAdded:Connect(function(nested: Instance)
				if nested:IsA("ProximityPrompt") then
					showcasePrompt = nested
					refreshPedestalPrompt()
				end
			end))
		end
	end
	globalJanitor:Add(pedestal.ChildAdded:Connect(useAnchor))
	for _, child in pedestal:GetChildren() do
		useAnchor(child)
	end
end

local function buildBoostPill()
	local pill, label = LobbyDock.AddPill("ServerBoostPill", 1, Theme.Palette.GoldTop)
	boostBanner = pill
	boostLabel = label
end

local function formatTimer(sec: number): string
	local s = math.max(0, math.ceil(sec))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function syncFromWorkspace()
	local lUntil = Workspace:GetAttribute("ServerLuckBoostUntil")
	local cUntil = Workspace:GetAttribute("ServerCashBoostUntil")
	local sponsor = Workspace:GetAttribute("ServerBoostSponsor")
	if typeof(lUntil) == "number" then
		serverLuckEndsAt = lUntil
	end
	if typeof(cUntil) == "number" then
		serverCashEndsAt = cUntil
	end
	if typeof(sponsor) == "string" then
		serverSponsor = sponsor
	end
end

local LobbyConversionController = {
	Order = 63,
}

function LobbyConversionController.Init()
	if initialized then
		return
	end
	initialized = true
	buildBoostPill()
end

function LobbyConversionController.Start()
	syncFromWorkspace()

	for _, ped in CollectionService:GetTagged("StarterPackPedestal") do
		bindStarterPedestal(ped)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("StarterPackPedestal"):Connect(bindStarterPedestal)
	)

	StationPromptController.Bind("DailySpinStand", DailyHubController.OpenWheel)
	StationPromptController.Bind("StarterPackPedestal", function()
		if localPlayer:GetAttribute("IsInFTUE") == true then
			return
		end
		if localPlayer:GetAttribute("StarterPackOwned") == true then
			MonetizationDockController.OpenOffers()
		elseif
			localPlayer:GetAttribute("PaidRandomItemsChecked") == true
			and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
		then
			ExclusiveShopView.Open()
		else
			StarterPackView.Open()
		end
	end)

	for _, attr in
		{ "IsInFTUE", "StarterPackOwned", "PaidRandomItemsRestricted", "PaidRandomItemsChecked" }
	do
		globalJanitor:Add(
			localPlayer:GetAttributeChangedSignal(attr):Connect(refreshPedestalPrompt)
		)
	end

	-- Cycle the two prebuilt showcase eggs outside RenderStepped (zero frame-loop allocations)
	globalJanitor:Add(task.spawn(function()
		while true do
			task.wait(CYCLE_SECONDS)
			if #showcaseEggs > 1 and showcaseAnchor and showcaseAnchor.Parent then
				showcaseIdx = (showcaseIdx % #showcaseEggs) + 1
				showShowcaseIndex(showcaseIdx)
			end
		end
	end))

	local boostRemote = Remotes.WaitForEvent(Remotes.EventNames.ServerBoostSync, 10)
	if boostRemote then
		globalJanitor:Add(boostRemote.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) ~= "table" then
				return
			end
			local d = payload :: { [string]: any }
			local now = os.time()
			if typeof(d.LuckRemaining) == "number" then
				serverLuckEndsAt = now + d.LuckRemaining
			end
			if typeof(d.CashRemaining) == "number" then
				serverCashEndsAt = now + d.CashRemaining
			end
			if typeof(d.Sponsor) == "string" then
				serverSponsor = d.Sponsor
			end
		end))
	end

	globalJanitor:Add(RunService.RenderStepped:Connect(function()
		local nowClock = os.clock()
		local nowUnix = os.time()

		-- 1. Rotate & float active prebuilt 3D Showcase Egg on StarterPackPedestal!
		local anchor = showcaseAnchor
		local activeEgg = showcaseEggs[showcaseIdx]
		if anchor and anchor.Parent and activeEgg then
			local bobY = math.sin(nowClock * 2.4) * 0.45
			local rootCf = CFrame.new(anchor.Position + Vector3.new(0, 3.8 + bobY, 0))
				* CFrame.Angles(0, nowClock * 1.1, 0)
			for _, sub in activeEgg.SubParts do
				if sub.Part.Parent then
					sub.Part.CFrame = rootCf * sub.Offset
				end
			end
		end

		-- 2. Live server boost notice
		if boostBanner and boostLabel then
			local luckRem = math.max(0, serverLuckEndsAt - nowUnix)
			local cashRem = math.max(0, serverCashEndsAt - nowUnix)
			if luckRem > 0 or cashRem > 0 then
				boostBanner.Visible = true
				local parts = {}
				if luckRem > 0 then
					table.insert(parts, "2x SERVER LUCK " .. formatTimer(luckRem))
				end
				if cashRem > 0 then
					table.insert(parts, "2x SERVER CASH " .. formatTimer(cashRem))
				end
				local byStr = if #serverSponsor > 0 then " · by " .. serverSponsor else ""
				boostLabel.Text = table.concat(parts, "  |  ") .. byStr
			else
				boostBanner.Visible = false
			end
		end
	end))
end

function LobbyConversionController.Cleanup()
	globalJanitor:Cleanup()
	clearShowcaseEggs()
	showcasePrompt = nil
end

return table.freeze(LobbyConversionController)
