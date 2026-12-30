--!strict
-- M11-04 & M11-05 Client Controller: LobbyConversionController (Order = 63).
--   1. Floats & rotates a live 3D Egg Showcase (Brainrot / Creator / Cosmic / Festive) atop the
--      StarterPackPedestal right beside Spawn!
--   2. Wires StarterPackPedestal & DailySpinStand ProximityPrompts cleanly.
--   3. Shows a slim notice whenever 2x Server Luck or 2x Server Cash is active, crediting the player
--      who gifted it to the server.
-- The starter pack offer itself is in the OFFERS panel (MonetizationDockController).

local CollectionService = game:GetService("CollectionService")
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
local UIFolder = ClientRoot:WaitForChild("UI")
local LobbyDock = require(UIFolder:WaitForChild("LobbyDock") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

local SHOWCASE_CYCLE: { EggRarity } = { "Brainrot", "Creator", "Festive", "Cosmic" }
local CYCLE_SECONDS = 4.5

local globalJanitor = Janitor.new()

local showcaseAnchor: BasePart? = nil
local showcaseModel: Model? = nil
local showcaseSubParts: { EggModelFactory.EggSubPartOffset } = {}
local showcaseIdx = 1
local lastCycleAt = 0

local boostBanner: Frame? = nil
local boostLabel: TextLabel? = nil

local serverLuckEndsAt = 0
local serverCashEndsAt = 0
local serverSponsor = ""
local initialized = false

local function rebuildShowcaseEgg(rarity: EggRarity)
	if showcaseModel then
		showcaseModel:Destroy()
		showcaseModel = nil
	end
	table.clear(showcaseSubParts)

	local anchor = showcaseAnchor
	if not anchor or not anchor.Parent then
		return
	end

	local built = EggModelFactory.BuildEggModel(rarity, {
		Name = "StarterPedestalDisplayEgg",
		Scale = 1.55,
		CFrame = anchor.CFrame + Vector3.new(0, 4.0, 0),
		Anchored = true,
		AllowTouch = false,
		IsCarried = false,
		IncludeGlow = true,
	})
	built.Model.Parent = anchor.Parent
	showcaseModel = built.Model
	showcaseSubParts = built.SubParts
end

local function bindStarterPedestal(pedestal: Instance)
	local anchor = pedestal:FindFirstChild("ShowcaseAnchor")
	if anchor and anchor:IsA("BasePart") then
		showcaseAnchor = anchor
		lastCycleAt = os.clock()
		rebuildShowcaseEgg(SHOWCASE_CYCLE[1])

		local prompt = anchor:FindFirstChild("StarterPackPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			globalJanitor:Add(prompt.Triggered:Connect(function()
				Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct)
					:FireServer("StarterPack99")
			end))
		end
	end
end

local function bindDailySpinStand(stand: Instance)
	local wheel = stand:FindFirstChild("WheelDisc")
	local prompt = if wheel then wheel:FindFirstChild("DailySpinPrompt") else nil
	if prompt and prompt:IsA("ProximityPrompt") then
		globalJanitor:Add(prompt.Triggered:Connect(function()
			DailyHubController.OpenWheel()
		end))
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

	for _, stand in CollectionService:GetTagged("DailySpinStand") do
		bindDailySpinStand(stand)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("DailySpinStand"):Connect(bindDailySpinStand)
	)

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

		-- 1. Rotate & float live 3D Showcase Egg on StarterPackPedestal!
		local anchor = showcaseAnchor
		if anchor and anchor.Parent then
			if (nowClock - lastCycleAt) >= CYCLE_SECONDS then
				lastCycleAt = nowClock
				showcaseIdx = (showcaseIdx % #SHOWCASE_CYCLE) + 1
				rebuildShowcaseEgg(SHOWCASE_CYCLE[showcaseIdx])
			end
			local bobY = math.sin(nowClock * 2.4) * 0.45
			local rootCf = CFrame.new(anchor.Position + Vector3.new(0, 3.8 + bobY, 0))
				* CFrame.Angles(0, nowClock * 1.1, 0)
			for _, sub in showcaseSubParts do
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
	if showcaseModel then
		showcaseModel:Destroy()
		showcaseModel = nil
	end
end

return table.freeze(LobbyConversionController)
