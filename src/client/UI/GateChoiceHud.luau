--!strict
-- M20-03: makes a gate a clear choice. Shortly before each gate two cards appear beside the road:
-- what the egg is worth in this gate, and what it would be worth in the next one. The card of this
-- gate is on the side where the gate stands. ExtractionService decides the real reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local HudMode = require(script.Parent:WaitForChild("HudMode") :: ModuleScript)
local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)

type EggRarity = PupupomppuTypes.EggRarity
type Tier = typeof(GameConfig.ExtractionPortalTiers[1])

type Card = {
	Frame: Frame,
	Stroke: UIStroke,
	Title: TextLabel,
	Value: TextLabel,
	Egg: Frame,
	Shown: EggRarity?,
}

-- About five seconds of running
local SHOW_BEFORE = 440
-- The gate stands a little after its distance mark, beside the road
local HIDE_AFTER = 20
local CHECK_SECONDS = 0.1
local WHITE = Color3.new(1, 1, 1)
local CARD_SIZE = Vector2.new(224, 60)
local GAP = 12
-- As wide as the gate bar: the cards go on both sides of it, so the road stays in view
local BAR_WIDTH = 460
local FULL_WIDTH = BAR_WIDTH + 2 * (CARD_SIZE.X + GAP)
-- Right under the gate bar (FlowParkourHudView)
local TOP = 8 + 62 + 8
local MAX_SHARE = 0.86
local SIDE_SHARE = 0.97
local EGG_SIZE = 54

local localPlayer = Players.LocalPlayer
local globalJanitor = Janitor.new()

local slide: HudMode.Slide? = nil
local hereCard: Card? = nil
local nextCard: Card? = nil
local shownKey = ""

-- The same rule as ExtractionService.upgradeEggRarity
local function upgrade(rarity: EggRarity, steps: number): EggRarity
	local order = EggConfig.Order
	local index = table.find(order, rarity) or 1
	return order[math.min(#order, index + steps)]
end

-- The end gate pays its own multiplier only on a busy public server (FriendBoostService)
local function getMultiplier(tier: Tier): number
	local tiers = GameConfig.ExtractionPortalTiers
	if tier.Tier == #tiers and Workspace:GetAttribute("PublicServerBonusesUnlocked") == false then
		return tiers[#tiers - 1].QualityMultiplier
	end
	return tier.QualityMultiplier
end

local function makeCard(parent: Instance): Card
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	frame.BackgroundColor3 = Theme.Palette.Well
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Theme.AddCorner(frame, 16)
	local stroke = Theme.AddBorderStroke(frame, nil, 3.4)

	local egg = Instance.new("Frame")
	egg.Name = "Egg"
	egg.AnchorPoint = Vector2.new(0, 0.5)
	egg.Position = UDim2.new(0, 6, 0.5, 0)
	egg.Size = UDim2.fromOffset(EGG_SIZE, EGG_SIZE)
	egg.BackgroundTransparency = 1
	egg.Parent = frame

	local title = UiKit.Text(frame, {
		Name = "Title",
		Text = "",
		Size = UDim2.new(1, -EGG_SIZE - 18, 0, 22),
		Position = UDim2.fromOffset(EGG_SIZE + 10, 6),
		AlignX = Enum.TextXAlignment.Left,
		Max = 17,
		Outline = 2.6,
		Wrap = false,
	})
	local value = UiKit.Text(frame, {
		Name = "Value",
		Text = "",
		Size = UDim2.new(1, -EGG_SIZE - 18, 0, 28),
		Position = UDim2.fromOffset(EGG_SIZE + 10, 27),
		AlignX = Enum.TextXAlignment.Left,
		Max = 24,
		Outline = 3.2,
		Wrap = false,
	})
	return { Frame = frame, Stroke = stroke, Title = title, Value = value, Egg = egg }
end

local function fillCard(card: Card, title: string, tier: Tier, carried: EggRarity)
	local rarity = upgrade(carried, tier.RarityBoost)
	local def = EggConfig.GetByRarity(rarity)
	local income = if def then def.BaseCashPerSec * getMultiplier(tier) else 0
	card.Title.Text = title
	card.Title.TextColor3 = tier.Color:Lerp(WHITE, 0.25)
	-- A typical pet of this egg: the pet that hatches decides the exact number
	card.Value.Text = string.format("~%s/s", PetMutationConfig.FormatCash(math.floor(income + 0.5)))
	card.Stroke.Color = tier.Color:Lerp(Theme.Palette.Ink, 0.15)
	if card.Shown ~= rarity then
		card.Shown = rarity
		UiKit.Clear(card.Egg)
		Portraits.Egg(card.Egg, rarity)
	end
end

local function getShortName(tier: Tier): string
	return (string.gsub(tier.Label, " GATE$", ""))
end

local function showChoice(index: number, carried: EggRarity)
	local here, there = hereCard, nextCard
	if not here or not there then
		return
	end
	local key = string.format("%d %s", index, carried)
	if key == shownKey then
		return
	end
	shownKey = key
	local tiers = GameConfig.ExtractionPortalTiers
	local tier = tiers[index]
	local isLeft = tier.Side == "West"
	fillCard(
		here,
		string.format(if isLeft then "< TAKE %s" else "TAKE %s >", getShortName(tier)),
		tier,
		carried
	)
	here.Frame.AnchorPoint = Vector2.new(if isLeft then 0 else 1, 0)
	here.Frame.Position = UDim2.fromScale(if isLeft then 0 else 1, 0)
	there.Frame.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0)
	there.Frame.Position = UDim2.fromScale(if isLeft then 1 else 0, 0)
	fillCard(there, "RUN TO " .. getShortName(tiers[index + 1]), tiers[index + 1], carried)
end

local function findGate(ran: number): number?
	local tiers = GameConfig.ExtractionPortalTiers
	-- The end gate is not a choice
	for index = 1, #tiers - 1 do
		local left = tiers[index].DistanceStuds - ran
		if left < SHOW_BEFORE and left > -HIDE_AFTER then
			return index
		end
	end
	return nil
end

local function step()
	local view = slide
	if not view then
		return
	end
	local rarity = localPlayer:GetAttribute("CarriedEggRarity")
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	-- The tutorial has one goal, the first gate, so it gets no choice
	if
		HudMode.Get() ~= "Run"
		or HudMode.IsInTutorial()
		or not EggConfig.IsValidRarity(rarity)
		or not root
		or not root:IsA("BasePart")
	then
		view.SetWanted(false)
		return
	end
	local index = findGate(GameConfig.WorldCoordinates.DropInStart.Z - root.Position.Z)
	if index then
		showChoice(index, rarity :: EggRarity)
	end
	view.SetWanted(index ~= nil)
end

local GateChoiceHud = {
	Order = 59,
}

function GateChoiceHud.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PupuGateChoice"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 13
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	globalJanitor:Add(gui)

	local holder = Instance.new("Frame")
	holder.Name = "Choice"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, TOP)
	holder.Size = UDim2.fromOffset(FULL_WIDTH, CARD_SIZE.Y)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = holder
	hereCard = makeCard(holder)
	nextCard = makeCard(holder)
	local view = HudMode.CreateSlide(holder, UDim2.fromOffset(0, -220), function(mode)
		return mode == "Run"
	end, false)
	slide = view
	globalJanitor:Add(view.Destroy)

	HudMode.ObserveScale(gui, function(scale, screen)
		local fitted = math.min(scale, screen.X * MAX_SHARE / BAR_WIDTH)
		fitScale.Scale = fitted
		-- A narrow screen pulls the cards in under the bar
		local width = math.clamp(screen.X * SIDE_SHARE / fitted, BAR_WIDTH, FULL_WIDTH)
		holder.Size = UDim2.fromOffset(width, CARD_SIZE.Y)
		view.SetHome(UDim2.new(0.5, 0, 0, 8 + (TOP - 8) * fitted))
	end)

	local waited = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= CHECK_SECONDS then
			waited = 0
			step()
		end
	end))
end

function GateChoiceHud.Cleanup()
	globalJanitor:Cleanup()
end

return table.freeze(GateChoiceHud)
