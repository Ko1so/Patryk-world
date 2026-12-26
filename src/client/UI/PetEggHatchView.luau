--!strict

-- Celebratory mobile-safe Pet Egg Hatch popup (egg shake -> pop reveal + deadpan Patrik quote)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UIConfig = require(ConfigFolder:WaitForChild("UIConfig") :: ModuleScript)

export type PetEggHatchPayload = {
	EggId: string,
	EggName: string,
	EggColor: Color3?,
	AccentColor: Color3?,
	PetId: string,
	PetName: string,
	Rarity: string,
	PatrikQuote: string?,
}

export type PetEggHatchViewInstance = {
	ShowHatch: (self: PetEggHatchViewInstance, payload: PetEggHatchPayload) -> (),
	Destroy: (self: PetEggHatchViewInstance) -> (),
}

type HatchInternal = PetEggHatchViewInstance & {
	_card: Frame,
	_stroke: UIStroke,
	_scale: UIScale,
	_eggOrb: Frame,
	_eggOrbStroke: UIStroke,
	_headerLabel: TextLabel,
	_petNameLabel: TextLabel,
	_rarityLabel: TextLabel,
	_quoteLabel: TextLabel,
	_generation: number,
	_destroyed: boolean,
}

local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(165, 235, 175),
	Rare = Color3.fromRGB(72, 222, 255),
	Epic = Color3.fromRGB(206, 102, 255),
	Legendary = Color3.fromRGB(255, 212, 62),
}

local PetEggHatchView = {}
PetEggHatchView.__index = PetEggHatchView

local function addCorner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function PetEggHatchView.new(parent: Instance): PetEggHatchViewInstance
	local card = Instance.new("Frame")
	card.Name = "PetEggHatchCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.28)
	card.Size = UDim2.fromOffset(360, 118)
	card.BackgroundColor3 = UIConfig.Colors.PanelBg
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 36
	card.Parent = parent
	addCorner(card, UIConfig.CornerRadius.Large)
	local stroke = addStroke(card, Color3.fromRGB(255, 215, 65), 2.5)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = card

	local eggOrb = Instance.new("Frame")
	eggOrb.Name = "EggEmblem"
	eggOrb.AnchorPoint = Vector2.new(0, 0.5)
	eggOrb.Position = UDim2.new(0, 16, 0.5, 0)
	eggOrb.Size = UDim2.fromOffset(58, 74)
	eggOrb.BackgroundColor3 = Color3.fromRGB(130, 235, 140)
	eggOrb.BorderSizePixel = 0
	eggOrb.ZIndex = 37
	eggOrb.Parent = card
	addCorner(eggOrb, UDim.new(0.5, 0))
	local eggOrbStroke = addStroke(eggOrb, Color3.fromRGB(255, 255, 255), 2.2)

	local crackLine = Instance.new("Frame")
	crackLine.Name = "CrackGlow"
	crackLine.AnchorPoint = Vector2.new(0.5, 0.5)
	crackLine.Position = UDim2.fromScale(0.5, 0.52)
	crackLine.Size = UDim2.fromOffset(42, 5)
	crackLine.Rotation = -12
	crackLine.BackgroundColor3 = Color3.fromRGB(255, 255, 235)
	crackLine.BorderSizePixel = 0
	crackLine.ZIndex = 38
	crackLine.Parent = eggOrb
	addCorner(crackLine, UDim.new(0, 2))

	local headerLabel = Instance.new("TextLabel")
	headerLabel.Name = "Header"
	headerLabel.Position = UDim2.fromOffset(88, 12)
	headerLabel.Size = UDim2.new(1, -100, 0, 18)
	headerLabel.BackgroundTransparency = 1
	headerLabel.Font = UIConfig.Fonts.Heading
	headerLabel.Text = "MYSTERY PET EGG HATCHED!"
	headerLabel.TextColor3 = UIConfig.Colors.AccentGold
	headerLabel.TextSize = 12
	headerLabel.TextXAlignment = Enum.TextXAlignment.Left
	headerLabel.ZIndex = 37
	headerLabel.Parent = card

	local petNameLabel = Instance.new("TextLabel")
	petNameLabel.Name = "PetName"
	petNameLabel.Position = UDim2.fromOffset(88, 32)
	petNameLabel.Size = UDim2.new(1, -100, 0, 28)
	petNameLabel.BackgroundTransparency = 1
	petNameLabel.Font = UIConfig.Fonts.Title
	petNameLabel.Text = "TURBO CORGI"
	petNameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	petNameLabel.TextSize = 22
	petNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	petNameLabel.ZIndex = 37
	petNameLabel.Parent = card

	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.Name = "RarityTag"
	rarityLabel.Position = UDim2.fromOffset(88, 62)
	rarityLabel.Size = UDim2.new(1, -100, 0, 18)
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Font = UIConfig.Fonts.Mono
	rarityLabel.Text = "RARE PET · AUTO-EQUIPPED IF SLOT FREE"
	rarityLabel.TextColor3 = RARITY_COLORS.Rare
	rarityLabel.TextSize = 11
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Left
	rarityLabel.ZIndex = 37
	rarityLabel.Parent = card

	local quoteLabel = Instance.new("TextLabel")
	quoteLabel.Name = "PatrikQuote"
	quoteLabel.Position = UDim2.fromOffset(88, 84)
	quoteLabel.Size = UDim2.new(1, -100, 0, 24)
	quoteLabel.BackgroundTransparency = 1
	quoteLabel.Font = UIConfig.Fonts.Body
	quoteLabel.Text = 'Patrik: "*ear twitch* Egg hatched."'
	quoteLabel.TextColor3 = UIConfig.Colors.TextSecondary
	quoteLabel.TextSize = 12
	quoteLabel.TextWrapped = true
	quoteLabel.TextXAlignment = Enum.TextXAlignment.Left
	quoteLabel.ZIndex = 37
	quoteLabel.Parent = card

	local self: HatchInternal = setmetatable({
		_card = card,
		_stroke = stroke,
		_scale = scale,
		_eggOrb = eggOrb,
		_eggOrbStroke = eggOrbStroke,
		_headerLabel = headerLabel,
		_petNameLabel = petNameLabel,
		_rarityLabel = rarityLabel,
		_quoteLabel = quoteLabel,
		_generation = 0,
		_destroyed = false,
	}, PetEggHatchView) :: any

	return self
end

function PetEggHatchView.ShowHatch(self: PetEggHatchViewInstance, payload: PetEggHatchPayload)
	local internal = self :: HatchInternal
	if internal._destroyed then
		return
	end

	internal._generation += 1
	local gen = internal._generation

	local rarity = payload.Rarity or "Common"
	local rarityColor = RARITY_COLORS[rarity] or RARITY_COLORS.Common
	local eggColor = payload.EggColor or rarityColor

	internal._stroke.Color = rarityColor
	internal._eggOrb.BackgroundColor3 = eggColor
	internal._eggOrbStroke.Color = payload.AccentColor or Color3.fromRGB(255, 255, 255)
	internal._headerLabel.Text = string.upper(payload.EggName or "MYSTERY PET EGG") .. " HATCHED!"
	internal._petNameLabel.Text = string.upper(payload.PetName or payload.PetId or "NEW PET")
	internal._petNameLabel.TextColor3 = rarityColor
	internal._rarityLabel.Text = string.upper(rarity) .. " PET"
	internal._rarityLabel.TextColor3 = rarityColor
	internal._quoteLabel.Text =
		string.format('Patrik: "%s"', payload.PatrikQuote or "*ear twitch* New creature.")

	internal._card.Visible = true
	internal._scale.Scale = 0.62
	internal._eggOrb.Rotation = -14

	-- Pop-in + egg wobble animation
	TweenService:Create(
		internal._scale,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	):Play()

	task.spawn(function()
		local angles = { 16, -14, 10, -6, 0 }
		for _, angle in angles do
			if internal._destroyed or internal._generation ~= gen then
				return
			end
			local tw = TweenService:Create(
				internal._eggOrb,
				TweenInfo.new(0.08, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ Rotation = angle }
			)
			tw:Play()
			task.wait(0.09)
		end
	end)

	task.delay(3.4, function()
		if internal._destroyed or internal._generation ~= gen then
			return
		end
		local hideTw = TweenService:Create(
			internal._scale,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Scale = 0.72 }
		)
		hideTw.Completed:Once(function()
			if not internal._destroyed and internal._generation == gen then
				internal._card.Visible = false
			end
		end)
		hideTw:Play()
	end)
end

function PetEggHatchView.Destroy(self: PetEggHatchViewInstance)
	local internal = self :: HatchInternal
	if internal._destroyed then
		return
	end
	internal._destroyed = true
	if internal._card.Parent then
		internal._card:Destroy()
	end
end

return table.freeze(PetEggHatchView)
