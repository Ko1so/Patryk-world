--!strict
-- M17-03: the lobby's menu (Order = 54): dock tiles, money counters and the windows behind them.
-- This module only listens to the server and feeds HubState. The windows live in UI/Hub and draw
-- themselves from it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Registry = require(Shared:WaitForChild("Remotes"):WaitForChild("Registry") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local ControllersFolder = script.Parent.Parent:WaitForChild("Controllers")
local DailyHubController =
	require(ControllersFolder:WaitForChild("DailyHubController") :: ModuleScript)
local HubFolder = script.Parent:WaitForChild("Hub")
local HomeWindow = require(HubFolder:WaitForChild("HomeWindow") :: ModuleScript)
local HubState = require(HubFolder:WaitForChild("HubState") :: ModuleScript)
local IndexWindow = require(HubFolder:WaitForChild("IndexWindow") :: ModuleScript)
local PetsWindow = require(HubFolder:WaitForChild("PetsWindow") :: ModuleScript)
local QuestsWindow = require(HubFolder:WaitForChild("QuestsWindow") :: ModuleScript)
local SettingsWindow = require(HubFolder:WaitForChild("SettingsWindow") :: ModuleScript)
local ShopWindow = require(HubFolder:WaitForChild("ShopWindow") :: ModuleScript)
local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local LobbyDock = require(script.Parent:WaitForChild("LobbyDock") :: ModuleScript)
local LobbyStats = require(script.Parent:WaitForChild("LobbyStats") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local Toasts = require(script.Parent:WaitForChild("Toasts") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(script.Parent:WaitForChild("WindowKit") :: ModuleScript)

type PupupomppuProfile = PupupomppuTypes.PupupomppuProfile
type WindowId = "Shop" | "Pets" | "Index" | "Home" | "Quests" | "Settings"

export type TabId =
	"Legs"
	| "Restock"
	| "Gear"
	| "Trails"
	| "Dances"
	| "Robux"
	| "Pets"
	| "Eggs"
	| "Index"
	| "Rewards"
	| "Home"
	| "Level"
	| "Quests"
	| "Titles"
	| "Codes"
	| "Settings"

type AnyWindow = { Window: WindowKit.Window, Open: (tab: string?) -> (), Toggle: () -> () }

local CREATE: { [WindowId]: () -> AnyWindow } = {
	Shop = ShopWindow.Create,
	Pets = PetsWindow.Create :: any,
	Index = IndexWindow.Create,
	Home = HomeWindow.Create,
	Quests = QuestsWindow.Create,
	Settings = SettingsWindow.Create,
}

-- Every public tab name -> its window and the page inside it
local TABS: { [TabId]: { Window: WindowId, Page: string? } } = {
	Legs = { Window = "Shop", Page = "Legs" },
	Restock = { Window = "Shop", Page = "Restock" },
	Gear = { Window = "Shop", Page = "Gear" },
	Trails = { Window = "Shop", Page = "Trails" },
	Dances = { Window = "Shop", Page = "Dances" },
	Robux = { Window = "Shop", Page = "Robux" },
	Pets = { Window = "Pets" },
	Eggs = { Window = "Index", Page = "Eggs" },
	Index = { Window = "Index", Page = "Pets" },
	Rewards = { Window = "Index", Page = "Rewards" },
	Home = { Window = "Home", Page = "Home" },
	Level = { Window = "Home", Page = "Level" },
	Quests = { Window = "Quests", Page = "Daily" },
	Titles = { Window = "Quests", Page = "Titles" },
	Codes = { Window = "Quests", Page = "Codes" },
	Settings = { Window = "Settings" },
}

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local kioskConnections: { [Instance]: RBXScriptConnection } = {}

-- Built on first use: most sessions never open most of them
local windows: { [WindowId]: AnyWindow } = {}
local tiles: { [string]: LobbyDock.Tile } = {}
local stats: LobbyStats.Stats? = nil

local function getWindow(id: WindowId): AnyWindow
	local window = windows[id]
	if not window then
		window = CREATE[id]()
		windows[id] = window
		janitor:Add(window.Window.Gui)
	end
	return window
end

local function openTab(tab: TabId)
	local target = TABS[tab]
	DailyHubController.CloseWheel()
	getWindow(target.Window).Open(target.Page)
end

local function toggleWindow(id: WindowId): () -> ()
	return function()
		DailyHubController.CloseWheel()
		getWindow(id).Toggle()
	end
end

local function buildDockTiles()
	tiles.Shop = LobbyDock.AddTile({
		Side = "Left",
		Name = "ShopBtn",
		Label = "Shop",
		Icon = "Cart",
		Tone = "Lime",
		Order = 1,
		Wide = true,
		OnActivated = toggleWindow("Shop"),
	})
	tiles.Pets = LobbyDock.AddTile({
		Side = "Left",
		Name = "PetsBtn",
		Label = "Pets",
		Icon = "Bunny",
		Tone = "Purple",
		Order = 2,
		OnActivated = toggleWindow("Pets"),
	})
	tiles.Index = LobbyDock.AddTile({
		Side = "Left",
		Name = "IndexBtn",
		Label = "Index",
		Icon = "Book",
		Tone = "Cyan",
		Order = 3,
		OnActivated = toggleWindow("Index"),
	})
	tiles.Home = LobbyDock.AddTile({
		Side = "Left",
		Name = "HomeBtn",
		Label = "Home",
		Icon = "House",
		Tone = "Orange",
		Order = 4,
		OnActivated = toggleWindow("Home"),
	})
	tiles.Quests = LobbyDock.AddTile({
		Side = "Left",
		Name = "QuestsBtn",
		Label = "Quests",
		Icon = "Quest",
		Tone = "Gold",
		Order = 5,
		HideInTutorial = true,
		OnActivated = toggleWindow("Quests"),
	})
	tiles.Wheel = LobbyDock.AddTile({
		Side = "Right",
		Name = "WheelBtn",
		Label = "Wheel",
		Icon = "Wheel",
		Tone = "Red",
		Order = 2,
		HideInTutorial = true,
		OnActivated = function()
			WindowKit.CloseAll()
			DailyHubController.ToggleWheel()
		end,
	})
	tiles.Settings = LobbyDock.AddTile({
		Side = "Right",
		Name = "SettingsBtn",
		Label = "Settings",
		Icon = "Gear",
		Tone = "Grey",
		Order = 4,
		OnActivated = toggleWindow("Settings"),
	})
end

local function countBadge(tile: LobbyDock.Tile, count: number)
	tile.SetBadge(if count > 0 then tostring(count) else nil)
end

local function refreshHud()
	tiles.Wheel.SetBadge(if DailyHubController.IsFreeSpinReady() then "FREE" else nil, "Lime")
	local profile = HubState.Profile
	local corner = stats
	if not profile or not corner then
		return
	end

	local cashText = PetMutationConfig.FormatCash(profile.Cash)
	WindowKit.SetCash(cashText)
	corner.SetCash(profile.Cash, cashText)
	local income, equippedCount = HubState.GetIncome()
	corner.SetIncome(
		if income > 0 then string.format("+%s/s", PetMutationConfig.FormatCash(income)) else ""
	)
	local power = profile.JumpPower or 10
	corner.SetPower(power, PetMutationConfig.FormatNumber(power))

	local multiplier = HubState.GetCashMultiplier()
	corner.SetSticker(
		"Cash",
		if multiplier > 1.01 then string.format("CASH %.1fx", multiplier) else nil,
		"Gold"
	)
	local heatLeft = profile.HeatExpiresAt - os.time()
	local isAlwaysHot = localPlayer:GetAttribute("HasGoldenCrown") == true
	corner.SetSticker(
		"Heat",
		if isAlwaysHot
			then "HEAT 2x"
			elseif heatLeft > 0 then "HEAT 2x  " .. UiKit.FormatTime(heatLeft)
			else nil,
		"Orange"
	)

	-- Only when there is something to do: an empty slot and a pet that could fill it
	local canEquip = equippedCount < HubState.GetMaxPetSlots(profile)
		and #profile.Pets > equippedCount
	tiles.Pets.SetBadge(if canEquip then "!" else nil)
	countBadge(tiles.Index, IndexWindow.CountReady())
	countBadge(tiles.Home, HomeWindow.CountReady())
	countBadge(tiles.Quests, QuestsWindow.CountReady())
end

local function bindKioskTag(tagName: string, tab: TabId)
	local function attach(inst: Instance)
		local prompt = inst:FindFirstChildOfClass("ProximityPrompt")
		if prompt and not kioskConnections[inst] then
			kioskConnections[inst] = prompt.Triggered:Connect(function()
				openTab(tab)
			end)
		end
	end
	for _, inst in CollectionService:GetTagged(tagName) do
		attach(inst)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal(tagName):Connect(attach))
	janitor:Add(CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst: Instance)
		local connection = kioskConnections[inst]
		if connection then
			connection:Disconnect()
			kioskConnections[inst] = nil
		end
	end))
end

local function listen(remote: RemoteEvent?, handler: (data: { [string]: any }) -> ())
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(function(raw: unknown)
			if typeof(raw) == "table" then
				handler(raw :: { [string]: any })
			end
		end))
	end
end

local function listenTo(eventName: string, handler: (data: { [string]: any }) -> ())
	listen(Remotes.WaitForEvent(eventName, 10), handler)
end

local function toast(data: { [string]: any }, key: string, colorKey: string, fallback: Color3)
	local message = data[key]
	if typeof(message) == "string" and message ~= "" then
		local color = data[colorKey]
		Toasts.Show(message, if typeof(color) == "Color3" then color else fallback)
	end
end

local function showResult(data: { [string]: any })
	if data.Success == false then
		if typeof(data.Message) == "string" then
			Toasts.Error(data.Message)
		end
	else
		local colorKey = if typeof(data.AccentColor) == "Color3"
			then "AccentColor"
			else "TraitColor"
		toast(data, "Message", colorKey, Theme.Tones.Gold.Top)
	end
	HubState.Notify()
end

local function showExtraction(data: { [string]: any })
	if not data.Success or typeof(data.Rarity) ~= "string" then
		return
	end
	local def = EggConfig.GetByRarity(data.Rarity)
	local eggName = if def then def.DisplayName else data.Rarity
	local portal = if typeof(data.PortalLabel) == "string" then data.PortalLabel else "EXTRACTION"
	local quality = if typeof(data.QualityMultiplier) == "number" then data.QualityMultiplier else 1
	local color = if typeof(data.AccentColor) == "Color3"
		then data.AccentColor
		elseif def then def.BeaconColor
		else Theme.Tones.Gold.Top
	Toasts.Show(string.format("%s! %s (%.2fx PET BONUS!)", portal, eggName, quality), color)
end

local LobbyShopAndPlotUI = {
	Order = 54,
}

function LobbyShopAndPlotUI.OpenTab(tab: TabId)
	openTab(tab)
end

function LobbyShopAndPlotUI.Init()
	buildDockTiles()
	stats = LobbyStats.new()
	HudMode.KeepGuiInLobby("PupuPlayerLevelHudGui")
	HubState.Observe(refreshHud)
end

function LobbyShopAndPlotUI.Start()
	bindKioskTag(Remotes.Tags.ShopLegs, "Legs")
	bindKioskTag(Remotes.Tags.ShopGear, "Gear")
	bindKioskTag(Remotes.Tags.BoardEggIndex, "Index")

	local events = Remotes.EventNames
	listenTo(events.ProfileSync, function(data)
		HubState.Profile = data :: any
		HubState.Notify()
	end)
	listenTo(events.GamepassSync, function(data)
		HubState.Passes = data :: any
		HubState.Notify()
	end)
	listenTo(events.RestockShopSync, function(data)
		HubState.Restock = data
		toast(data, "ToastMessage", "ToastColor", Theme.Tones.Lime.Top)
		HubState.Notify()
	end)
	listen(Registry.WaitForEvent("DailyStateSync", 10), function(data)
		HubState.Daily = data
		toast(data, "ToastMessage", "ToastColor", Theme.Tones.Gold.Top)
		HubState.Notify()
	end)
	listen(Registry.WaitForEvent("TitlesSync", 10), function(data)
		HubState.Titles = data
		HubState.Notify()
	end)

	for _, eventName in
		{
			events.GamepassNotice,
			events.DevProductNotice,
			events.PetFuseResult,
			events.RebirthResult,
			events.ProgressionNotice,
			events.EnchantPetResult,
			events.IndexMilestoneResult,
		}
	do
		listenTo(eventName, showResult)
	end
	listen(Registry.WaitForEvent("PromoCodeResult", 10), function(data)
		if data.Success ~= true and typeof(data.Message) == "string" then
			Toasts.Error(data.Message)
		else
			toast(data, "Message", "AccentColor", Theme.Tones.Lime.Top)
		end
	end)
	listenTo(events.ExtractionCelebration, showExtraction)
	-- The hatching gets the whole screen
	listenTo(events.EggHatched, function()
		DailyHubController.CloseWheel()
		WindowKit.CloseAll()
	end)
	listenTo(events.NoCampRelocate, function(data)
		local reason = if typeof(data.Reason) == "string"
			then data.Reason
			else "No portal camping! You were moved."
		Toasts.Show(reason, Theme.Tones.Orange.Top)
	end)

	task.spawn(function()
		local requestState = Remotes.GetFunction(Remotes.FunctionNames.RequestInitialState)
		local ok, result = pcall(function()
			return requestState:InvokeServer()
		end)
		if ok and typeof(result) == "table" then
			local data = result :: { [string]: any }
			if typeof(data.Profile) == "table" and not HubState.Profile then
				HubState.Profile = data.Profile :: PupupomppuProfile
			end
			if typeof(data.OwnedGamepasses) == "table" then
				HubState.Passes = data.OwnedGamepasses
			end
			HubState.Notify()
		end
	end)
	-- The quest badge needs the daily state before the window is opened for the first time
	Registry.GetOrCreateEvent("RequestDailyState"):FireServer()

	janitor:Add(Workspace:GetAttributeChangedSignal("ServerCashBoostUntil"):Connect(refreshHud))
	janitor:Add(task.spawn(function()
		while true do
			task.wait(1)
			refreshHud()
		end
	end))
end

function LobbyShopAndPlotUI.Cleanup()
	janitor:Cleanup()
	for inst, connection in kioskConnections do
		connection:Disconnect()
		kioskConnections[inst] = nil
	end
	table.clear(windows)
	if stats then
		stats.Destroy()
		stats = nil
	end
end

return table.freeze(LobbyShopAndPlotUI)
