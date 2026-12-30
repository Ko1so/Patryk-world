--!strict
-- M19-04: tells each player on the station signs what waits for them there (Order = 75, after the
-- windows that receive the data). Two halves:
--   Rules: once a second in the lobby, work out one short line per station and put it in StationStatus.
--   Signs: show the line on every "StationSign" part, whenever it streams in.
-- Prices and requirements come from the same configs as the shop windows and the server.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local LegUpgradeConfig = require(ConfigFolder:WaitForChild("LegUpgradeConfig") :: ModuleScript)
local MasteryConfig = require(ConfigFolder:WaitForChild("MasteryConfig") :: ModuleScript)
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local RestockShopConfig = require(ConfigFolder:WaitForChild("RestockShopConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local HubFolder = UIFolder:WaitForChild("Hub")
local HubState = require(HubFolder:WaitForChild("HubState") :: ModuleScript)
local HudMode = require(UIFolder:WaitForChild("HudMode") :: ModuleScript)
local IndexWindow = require(HubFolder:WaitForChild("IndexWindow") :: ModuleScript)
local LivePrice = require(UIFolder:WaitForChild("LivePrice") :: ModuleScript)
local StationStatus = require(UIFolder:WaitForChild("StationStatus") :: ModuleScript)
local Theme = require(UIFolder:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)

type Profile = PupupomppuTypes.PupupomppuProfile
type Pet = PupupomppuTypes.HatchedPetRecord
type Status = StationStatus.Status

-- One pill on one side of a sign
type Pill = {
	Frame: Frame,
	Text: TextLabel,
	Ratio: UIAspectRatioConstraint,
	-- Billboards disappear at the distance the server chose; a ready one is visible from further away
	Billboard: BillboardGui?,
	NormalDistance: number,
	Pulse: Tween?,
}

type Sign = {
	Part: BasePart,
	Station: string,
	Pills: { Pill },
	IsBoard: boolean,
	IsNear: boolean,
	Waiting: RBXScriptConnection?,
}

local SIGN_TAG = "StationSign"
local TICK_SECONDS = 1
local NEW_STOCK_SECONDS = 20
local READY_DISTANCE_SCALE = 1.35
-- Boards are visible from everywhere, but from further than this a price is only noise
local BOARD_INFO_DISTANCE = 125
local PULSE_INFO = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
-- Width of a GothamBlack letter compared to the height of the pill, and the pill's round ends
local PILL_LETTER = 0.62
local PILL_ENDS = 1.15

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local signs: { [Instance]: Sign } = {}

-- What the remotes told, in the server's clock
local giftOpensAt: { number } = {}
local forceProfileRules = true
local vipChestReadyAt: number? = nil

local StationStatusController = {
	Order = 75,
}

local function ready(text: string): Status
	return { Text = text, Kind = "Ready" }
end

local function info(text: string): Status
	return { Text = text, Kind = "Info" }
end

local function countdown(seconds: number): Status
	return { Text = UiKit.FormatTime(seconds), Kind = "Timer" }
end

local function readNumber(source: Instance, attribute: string): number?
	local value = source:GetAttribute(attribute)
	return if typeof(value) == "number" then value else nil
end

---------------------------------------------------------------------------------------------------
-- Rules that only change with the profile
---------------------------------------------------------------------------------------------------
local function getEquippedPets(profile: Profile): { Pet }
	local equipped = HubState.GetEquippedLookup(profile)
	local pets: { Pet } = {}
	for _, pet in profile.Pets do
		if equipped[pet.Uid] then
			table.insert(pets, pet)
		end
	end
	return pets
end

local function getLegsStatus(profile: Profile): Status?
	for _, leg in LegUpgradeConfig.List do
		if profile.OwnedLegs[leg.Id] ~= true then
			return if profile.Cash >= leg.Cost
				then ready("UPGRADE READY!")
				else info("NEXT " .. PetMutationConfig.FormatCash(leg.Cost))
		end
	end
	return nil
end

local function getGearStatus(profile: Profile): Status?
	local cheapest: number? = nil
	for _, tool in ToolConfig.Tools do
		if profile.OwnedTools[tool.Id] ~= true and (not cheapest or tool.Cost < cheapest) then
			cheapest = tool.Cost
		end
	end
	if not cheapest then
		return nil
	end
	return if profile.Cash >= cheapest
		then ready("GEAR READY!")
		else info("NEXT " .. PetMutationConfig.FormatCash(cheapest))
end

local function getIndexStatus(profile: Profile): Status
	if IndexWindow.CountReady() > 0 then
		return ready("CLAIM REWARD!")
	end
	return info(
		string.format("%d / %d", HubState.CountDiscoveredPets(profile), EggConfig.TotalPetCount)
	)
end

-- Fuel that costs no pets
local function getFuel(profile: Profile): number
	return profile.Cash / OverclockConfig.CashPerFuelPoint
		+ (profile.KapustochkaNormal or 0) * OverclockConfig.KapustochkaNormalFuel
		+ (profile.KapustochkaGolden or 0) * OverclockConfig.KapustochkaGoldenFuel
end

local function getFuelDiscount(profile: Profile): number
	local entry = if profile.Masteries then profile.Masteries.MasterBreeder else nil
	return MasteryConfig.GetBreederBonuses(if entry then entry.Level else 1).FuelDiscount
end

-- Any fuel at all buys a try, so "ready" means that a pet in use would evolve for certain
local function getOverclockStatus(profile: Profile, pets: { Pet }): Status?
	local fuel, discount = getFuel(profile), getFuelDiscount(profile)
	for _, pet in pets do
		local nextEvolution = OverclockConfig.GetNextEvolution(
			OverclockConfig.InferEvolutionTier(pet.EvolutionTier, pet.FuseTier, pet.Name)
		)
		if nextEvolution then
			local needed =
				OverclockConfig.GetRequiredBreedFuel(pet.Rarity, nextEvolution.Id, discount)
			local chance = OverclockConfig.ComputeChance(fuel, needed, pet.OverclockPity)
			if chance >= OverclockConfig.MaxChance then
				return ready("EVOLVE READY!")
			end
		end
	end
	return nil
end

-- A pet in use with an empty slot the player can afford to roll, or a trait sure to go up a tier
local function getEnchantStatus(profile: Profile, pets: { Pet }): Status?
	local fuel, discount = getFuel(profile), getFuelDiscount(profile)
	for _, pet in pets do
		if not pet.Trait then
			if profile.Cash >= PetMutationConfig.GetEnchantCost(0, pet.Rarity) then
				return ready("ROLL READY!")
			end
			continue
		end
		local tier = pet.TraitTier or 1
		if tier < OverclockConfig.MaxEnchantTier then
			local needed = OverclockConfig.GetRequiredEnchantFuel(pet.Rarity, tier + 1, discount)
			local chance = OverclockConfig.ComputeChance(fuel, needed, pet.EnchantPity1)
			if chance >= OverclockConfig.MaxChance then
				return ready("UPGRADE READY!")
			end
		end
	end
	return nil
end

local function applyProfileRules(profile: Profile)
	local pets = getEquippedPets(profile)
	StationStatus.Set("Shop_Legs", getLegsStatus(profile))
	StationStatus.Set("Shop_Gear", getGearStatus(profile))
	StationStatus.Set("Board_EggIndex", getIndexStatus(profile))
	StationStatus.Set("RebirthPedestal", getOverclockStatus(profile, pets))
	StationStatus.Set("EnchantMachine", getEnchantStatus(profile, pets))
end

---------------------------------------------------------------------------------------------------
-- Rules that change with time
---------------------------------------------------------------------------------------------------
local function getRestockStatus(now: number): Status
	local left = RestockShopConfig.GetSecondsUntilNextRestock(now)
	if left > RestockShopConfig.CycleSeconds - NEW_STOCK_SECONDS then
		return ready("NEW STOCK!")
	end
	return countdown(left)
end

local function getSpinStatus(now: number): Status?
	local freeAt = readNumber(localPlayer, "NextFreeSpinAt")
	if not freeAt then
		return nil
	end
	if now >= freeAt or (readNumber(localPlayer, "BonusWheelSpins") or 0) > 0 then
		return ready("SPIN NOW!")
	end
	return countdown(freeAt - now)
end

local function getGiftStatus(now: number): Status?
	local waiting = 0
	local nextAt = math.huge
	for _, opensAt in giftOpensAt do
		if opensAt <= now then
			waiting += 1
		else
			nextAt = math.min(nextAt, opensAt)
		end
	end
	if waiting > 0 then
		return ready(string.format("CLAIM %d!", waiting))
	end
	return if nextAt < math.huge then countdown(nextAt - now) else nil
end

local function getStarterPackStatus(): Status?
	if localPlayer:GetAttribute("PurchasesUnavailable") == true then
		return nil
	end
	if localPlayer:GetAttribute("StarterPackOwned") == true then
		return info("YOURS!")
	end
	if
		localPlayer:GetAttribute("PaidRandomItemsChecked") == true
		and localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	then
		return info("SEE EXCLUSIVE PETS")
	end
	if not LivePrice.IsAvailable("StarterPack99") then
		return info("COMING SOON")
	end
	local robux = LivePrice.GetRobux("StarterPack99")
	if robux then
		return info("ONE TIME · " .. UiKit.Robux(robux))
	end
	return info("ONE TIME ONLY")
end

local function getBoostStatus(now: number): Status?
	local luckLeft = (readNumber(Workspace, "ServerLuckBoostUntil") or 0) - now
	local cashLeft = (readNumber(Workspace, "ServerCashBoostUntil") or 0) - now
	if luckLeft <= 0 and cashLeft <= 0 then
		return info("FOR EVERYONE")
	end
	if luckLeft > 0 and cashLeft > 0 then
		return {
			Text = "2x LUCK & CASH " .. UiKit.FormatTime(math.min(luckLeft, cashLeft)),
			Kind = "Timer",
		}
	end
	return {
		Text = if luckLeft > 0
			then "2x LUCK " .. UiKit.FormatTime(luckLeft)
			else "2x CASH " .. UiKit.FormatTime(cashLeft),
		Kind = "Timer",
	}
end

local function getVipStatus(now: number): Status?
	local readyAt = vipChestReadyAt
	if not readyAt or not HubState.OwnsPass("VIP") then
		return nil
	end
	return if now >= readyAt then ready("CHEST READY!") else countdown(readyAt - now)
end

local function applyTimeRules()
	local now = HubState.GetServerTime()
	StationStatus.Set("RestockShopStation", getRestockStatus(now))
	StationStatus.Set("DailySpinStand", getSpinStatus(now))
	StationStatus.Set("FreeRewardsChest", getGiftStatus(now))
	StationStatus.Set(
		"ForeverPackStand",
		if localPlayer:GetAttribute("ForeverPackFreeReady") == true
			then ready("FREE STEP!")
			else nil
	)
	StationStatus.Set("StarterPackPedestal", getStarterPackStatus())
	StationStatus.Set("ServerBoostTotem", getBoostStatus(now))
	StationStatus.Set("VipGoldenLounge", getVipStatus(now))
end

---------------------------------------------------------------------------------------------------
-- Signs
---------------------------------------------------------------------------------------------------
local function stopPulse(pill: Pill)
	if pill.Pulse then
		pill.Pulse:Cancel()
		pill.Pulse = nil
	end
end

local function showPill(pill: Pill, status: Status?)
	pill.Frame.Visible = status ~= nil
	local isReady = status ~= nil and status.Kind == "Ready"
	if pill.Billboard then
		pill.Billboard.MaxDistance = pill.NormalDistance
			* (if isReady then READY_DISTANCE_SCALE else 1)
	end
	if not status then
		stopPulse(pill)
		return
	end
	if pill.Text.Text ~= status.Text then
		pill.Text.Text = status.Text
		pill.Ratio.AspectRatio = utf8.len(status.Text) :: number * PILL_LETTER + PILL_ENDS
	end
	pill.Text.TextColor3 = if status.Kind == "Info"
		then Theme.Palette.TextGold
		else Color3.new(1, 1, 1)
	if not isReady then
		stopPulse(pill)
		pill.Frame.BackgroundColor3 = Theme.Tones.Navy.Lip
	elseif GuiService.ReducedMotionEnabled then
		stopPulse(pill)
		pill.Frame.BackgroundColor3 = Theme.Tones.Lime.Bottom
	elseif not pill.Pulse then
		-- Only the colour moves: a changing size would draw new letters every frame
		pill.Frame.BackgroundColor3 = Theme.Tones.Lime.Lip
		local pulse = TweenService:Create(
			pill.Frame,
			PULSE_INFO,
			{ BackgroundColor3 = Theme.Tones.Lime.Bottom }
		)
		pill.Pulse = pulse
		pulse:Play()
	end
end

local function refreshSign(sign: Sign)
	local status = StationStatus.Get(sign.Station)
	if HudMode.IsInTutorial() or status and status.Kind ~= "Ready" and not sign.IsNear then
		status = nil
	end
	for _, pill in sign.Pills do
		showPill(pill, status)
	end
end

local function refreshAllSigns()
	for _, sign in signs do
		refreshSign(sign)
	end
end

local function addPill(sign: Sign, item: Instance)
	if item.Name ~= "Status" or not item:IsA("Frame") then
		return
	end
	local text = item:FindFirstChild("Text")
	local ratio = item:FindFirstChildOfClass("UIAspectRatioConstraint")
	if not text or not text:IsA("TextLabel") or not ratio then
		return
	end
	for _, pill in sign.Pills do
		if pill.Frame == item then
			return
		end
	end
	local billboard = item:FindFirstAncestorOfClass("BillboardGui")
	sign.IsBoard = billboard == nil
	table.insert(sign.Pills, {
		Frame = item,
		Text = text,
		Ratio = ratio,
		Billboard = billboard,
		NormalDistance = if billboard then billboard.MaxDistance else 0,
	})
end

local function removeSign(part: Instance)
	local sign = signs[part]
	if not sign then
		return
	end
	signs[part] = nil
	if sign.Waiting then
		sign.Waiting:Disconnect()
	end
	-- The same instance can stream back in, so it goes away in the state the server built
	for _, pill in sign.Pills do
		showPill(pill, nil)
	end
end

local function addSign(part: Instance)
	local station = part:GetAttribute("Station")
	if signs[part] or not part:IsA("BasePart") or typeof(station) ~= "string" then
		return
	end
	local sign: Sign = {
		Part = part,
		Station = station,
		Pills = {},
		IsBoard = false,
		IsNear = true,
	}
	signs[part] = sign
	local function collect()
		for _, item in part:GetDescendants() do
			addPill(sign, item)
		end
		refreshSign(sign)
	end
	-- The guis can reach the client after the part
	sign.Waiting = part.DescendantAdded:Connect(function()
		task.defer(function()
			if signs[part] == sign then
				collect()
			end
		end)
	end)
	collect()
end

local function updateBoardDistances()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local position = camera.CFrame.Position
	for _, sign in signs do
		if sign.IsBoard then
			local isNear = (sign.Part.Position - position).Magnitude <= BOARD_INFO_DISTANCE
			if isNear ~= sign.IsNear then
				sign.IsNear = isNear
				refreshSign(sign)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
local function update()
	if HudMode.Get() ~= "Lobby" or HudMode.IsInTutorial() then
		return
	end
	local profile = HubState.Profile
	if profile and forceProfileRules then
		forceProfileRules = false
		applyProfileRules(profile)
	end
	applyTimeRules()
	updateBoardDistances()
end

local function listen(eventName: string, callback: (data: { [string]: any }) -> ())
	janitor:Add(task.spawn(function()
		local remote = Remotes.WaitForEvent(eventName, 10)
		if remote then
			janitor:Add(remote.OnClientEvent:Connect(function(payload: unknown)
				if typeof(payload) == "table" then
					callback(payload :: { [string]: any })
				end
			end))
		end
	end))
end

function StationStatusController.Start()
	HubState.Observe(function()
		forceProfileRules = true
	end)
	janitor:Add(localPlayer:GetAttributeChangedSignal("IndexDiscoveredCount"):Connect(function()
		forceProfileRules = true
	end))
	listen(Remotes.EventNames.PlaytimeGiftsSync, function(data)
		if typeof(data.Items) ~= "table" then
			return
		end
		local now = HubState.GetServerTime()
		table.clear(giftOpensAt)
		for _, gift in data.Items do
			if gift.Claimed ~= true and typeof(gift.RemainingSec) == "number" then
				table.insert(giftOpensAt, now + gift.RemainingSec)
			end
		end
	end)
	listen(Remotes.EventNames.VipChestSync, function(data)
		if typeof(data.ReadyAt) == "number" then
			vipChestReadyAt = data.ReadyAt
		end
	end)

	for _, part in CollectionService:GetTagged(SIGN_TAG) do
		addSign(part)
	end
	janitor:Add(CollectionService:GetInstanceAddedSignal(SIGN_TAG):Connect(addSign))
	janitor:Add(CollectionService:GetInstanceRemovedSignal(SIGN_TAG):Connect(removeSign))
	janitor:Add(StationStatus.Observe(function(station)
		for _, sign in signs do
			if sign.Station == station then
				refreshSign(sign)
			end
		end
	end))
	janitor:Add(HudMode.Observe(function()
		refreshAllSigns()
		update()
	end))
	janitor:Add(
		GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(refreshAllSigns)
	)
	janitor:Add(task.spawn(function()
		while true do
			update()
			task.wait(TICK_SECONDS)
		end
	end))
end

function StationStatusController.Cleanup()
	janitor:Cleanup()
	for part in signs do
		removeSign(part)
	end
end

return table.freeze(StationStatusController)
