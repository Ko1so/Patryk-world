--!strict
-- M11-04 & M11-05 Client Controller: LobbyConversionController (Order = 63).
--   1. Floats & rotates a live 3D Egg Showcase (Brainrot / Creator / Cosmic / Festive) atop the
--      StarterPackPedestal right beside Spawn!
--   2. Wires StarterPackPedestal & DailySpinStand ProximityPrompts cleanly.
--   3. Shows a non-intrusive pulsing "STARTER PACK 75% OFF!" offer pill ONLY after 60s of play
--      (never spams a full-screen popup at second 0!).
--   4. Renders a crisp top-center Live Server Boost Banner whenever 2x Server Luck or 2x Server Cash
--      is active, crediting the player who gifted it to the server!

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
local UIFolder = ClientRoot:WaitForChild("UI")
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity

local SHOWCASE_CYCLE: { EggRarity } = { "Brainrot", "Creator", "Festive", "Cosmic" }
local CYCLE_SECONDS = 4.5
local STARTER_OFFER_DELAY_SECONDS = 60

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local showcaseAnchor: BasePart? = nil
local showcaseModel: Model? = nil
local showcaseSubParts: { EggModelFactory.EggSubPartOffset } = {}
local showcaseIdx = 1
local lastCycleAt = 0

local boostBanner: Frame? = nil
local boostLabel: TextLabel? = nil
local starterBtn: TextButton? = nil
local starterScale: UIScale? = nil
local starterUnlockedAt = 0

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

local function buildConversionHud()
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuConversionHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 14
	gui.Parent = pg
	globalJanitor:Add(gui)

	-- 1. Live Server Boost Banner (Top-Center, only visible when a Server Boost is active!)
	local banner = Instance.new("Frame")
	banner.Name = "ServerBoostBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Size = UDim2.fromOffset(420, 38)
	banner.Position = UDim2.new(0.5, 0, 0, 62)
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = gui
	Theme.AddCorner(banner, 12)
	Theme.AddGradient(banner, Color3.fromRGB(255, 196, 36), Color3.fromRGB(232, 118, 18), 90)
	Theme.AddBorderStroke(banner, Theme.Palette.OutlineBlack, 3.0, 0)
	boostBanner = banner

	local bLbl = Instance.new("TextLabel")
	bLbl.Size = UDim2.new(1, -16, 1, -4)
	bLbl.Position = UDim2.fromOffset(8, 2)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.Text = ""
	bLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	bLbl.TextScaled = true
	bLbl.Parent = banner
	Theme.AddTextOutline(bLbl, 2.4, Theme.Palette.OutlineBlack)
	boostLabel = bLbl

	-- 2. Non-Intrusive 60s Delayed Starter Pack Offer Button (Left-rail below FREE GIFTS button, never overlaps HUD!)
	local sBtn = Instance.new("TextButton")
	sBtn.Name = "StarterPackOfferBtn"
	sBtn.AnchorPoint = Vector2.new(0, 0)
	sBtn.Size = UDim2.fromOffset(176, 38)
	sBtn.Position = UDim2.new(0, 14, 0.41, 206)
	sBtn.Text = ""
	sBtn.Visible = false
	sBtn.ZIndex = 6
	sBtn.Parent = gui
	Theme.StyleStudButton(
		sBtn,
		Theme.Palette.GoldTop,
		Theme.Palette.GoldBottom,
		Theme.Palette.OutlineGold,
		10,
		0.42
	)
	starterBtn = sBtn

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = sBtn
	starterScale = sc

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.new(1, -12, 1, -6)
	sLbl.Position = UDim2.fromOffset(6, 3)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = "STARTER PACK 75% OFF!"
	sLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	sLbl.TextScaled = true
	sLbl.ZIndex = 7
	sLbl.Parent = sBtn
	Theme.AddTextOutline(sLbl, 2.6, Theme.Palette.OutlineBlack)

	globalJanitor:Add(sBtn.Activated:Connect(function()
		Remotes.GetEvent(Remotes.EventNames.RequestPromptDevProduct):FireServer("StarterPack99")
	end))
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
	starterUnlockedAt = os.clock() + STARTER_OFFER_DELAY_SECONDS
	buildConversionHud()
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

		-- 2. Non-intrusive 60s delayed Starter Pack offer pill (hides in run or once owned!)
		if starterBtn then
			local owned = localPlayer:GetAttribute("StarterPackOwned") == true
			local inRun = localPlayer:GetAttribute("InRunZone") == true
			-- [DEV 3] The offer clock starts after the guided tutorial, never during it
			if localPlayer:GetAttribute("IsInFTUE") == true then
				starterUnlockedAt = nowClock + STARTER_OFFER_DELAY_SECONDS
			end
			local show = (not owned) and not inRun and (nowClock >= starterUnlockedAt)
			starterBtn.Visible = show
			if show and starterScale then
				starterScale.Scale = 1 + math.sin(nowClock * 4.5) * 0.035
			end
		end

		-- 3. Live Server Boost Banner readout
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
