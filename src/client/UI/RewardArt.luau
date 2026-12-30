--!strict
-- M17-04: one picture for any reward: eggs and pets in 3D, trails as running stripes, the rest as
-- icons. Pure helper (no Init/Start). Everything is sized as a share of the parent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EggConfig = require(ConfigFolder:WaitForChild("EggConfig") :: ModuleScript)
local RewardConfig = require(ConfigFolder:WaitForChild("RewardConfig") :: ModuleScript)
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local PupupomppuTypes = require(Shared:WaitForChild("PupupomppuTypes") :: ModuleScript)

local Portraits = require(script.Parent:WaitForChild("Portraits") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type RewardDef = RewardConfig.RewardDef

local CENTER = Vector2.new(0.5, 0.5)
local STRIPE_HEIGHT = 0.145

local LOOKS: { [string]: { Icon: string, Accent: Color3 } } = {
	Cash = { Icon = "Cash", Accent = Theme.Tones.Lime.Bottom },
	JumpPower = { Icon = "Sneaker", Accent = Theme.Tones.Cyan.Bottom },
	Heat = { Icon = "Flame", Accent = Theme.Tones.Orange.Bottom },
	Luck = { Icon = "Clover", Accent = Theme.Tones.Lime.Bottom },
	ServerLuck = { Icon = "Clover", Accent = Theme.Tones.Lime.Bottom },
	Spin = { Icon = "Wheel", Accent = Theme.Tones.Pink.Bottom },
	Dance = { Icon = "Music", Accent = Theme.Tones.Pink.Bottom },
}

local RewardArt = {}

local function drawIcon(parent: Instance, icon: string, size: number, position: UDim2)
	local image = Theme.CreateIcon(parent, icon, UDim2.fromScale(size, size), position, CENTER, 6)
	image.SizeConstraint = Enum.SizeConstraint.RelativeYY
end

-- A row of running stripes in the trail's own colours, with the runner's shoe in front
function RewardArt.Trail(parent: Instance, trail: PupupomppuTypes.TrailDef)
	if trail.Id == "None" then
		drawIcon(parent, "Sneaker", 0.74, UDim2.fromScale(0.5, 0.5))
		return
	end
	local colors: { Color3 } = {
		trail.Color,
		trail.SecondaryColor or trail.Color,
		trail.TertiaryColor or trail.Color,
	}
	for index, color in colors do
		local stripe = Instance.new("Frame")
		stripe.Name = "Stripe"
		stripe.AnchorPoint = CENTER
		stripe.Position = UDim2.fromScale(0.42, 0.58 + (index - 2) * STRIPE_HEIGHT * 0.95)
		stripe.Size = UDim2.fromScale(0.95, STRIPE_HEIGHT)
		stripe.Rotation = -10
		stripe.BackgroundColor3 = color
		stripe.BorderSizePixel = 0
		stripe.ZIndex = 5
		Theme.AddCorner(stripe, 7)
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		fade.Parent = stripe
		stripe.Parent = parent
	end
	drawIcon(parent, "Sneaker", 0.62, UDim2.fromScale(0.74, 0.44))
end

function RewardArt.ExclusivePet(parent: Instance, pet: RewardConfig.ExclusivePetDef)
	Portraits.Pet(parent, { Name = pet.Name, Rarity = pet.Rarity })
end

function RewardArt.Draw(parent: Instance, reward: RewardDef)
	if reward.Kind == "Pet" then
		local pet = RewardConfig.GetExclusivePet(reward.ItemId or "")
		if pet then
			RewardArt.ExclusivePet(parent, pet)
			return
		end
	elseif reward.Kind == "Trail" then
		local trail = ToolConfig.GetTrail(reward.ItemId or "")
		if trail then
			RewardArt.Trail(parent, trail)
			return
		end
	elseif reward.EggRarity then
		Portraits.Egg(parent, reward.EggRarity)
		return
	end
	local look = LOOKS[reward.Kind]
	drawIcon(parent, if look then look.Icon else "Gift", 0.92, UDim2.fromScale(0.5, 0.5))
end

-- The colour that a card with this reward should have
function RewardArt.GetAccent(reward: RewardDef): Color3
	local rarity: string? = reward.EggRarity
	if reward.Kind == "Pet" then
		local pet = RewardConfig.GetExclusivePet(reward.ItemId or "")
		rarity = if pet then pet.Rarity else nil
	elseif reward.Kind == "Trail" then
		local trail = ToolConfig.GetTrail(reward.ItemId or "")
		if trail then
			return trail.Color
		end
	end
	local egg = if rarity then EggConfig.GetByRarity(rarity) else nil
	if egg then
		return egg.BeaconColor
	end
	local look = LOOKS[reward.Kind]
	return if look then look.Accent else Theme.Tones.Purple.Bottom
end

return table.freeze(RewardArt)
