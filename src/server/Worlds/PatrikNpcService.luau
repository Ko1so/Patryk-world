--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local PupuRemotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

local INTERACT_COOLDOWN_SECONDS = 1.5
local WELCOME_COINS = 25
local PUPU_WELCOME_CASH = 50
local PUPU_CASH_PER_LETTUCE = 50
local PUPU_POWER_PER_LETTUCE = 5

local PUPU_PATRIK_LINES: { string } = {
	"*ear twitch* ...Bring lettuce from the run track.",
	"Still standing. Still unbothered.",
	"*slow blink* ...No kapustochka. Run faster.",
	"Jump into space. Bring back crispy lettuce.",
	"The chasers are loud. I am standing here.",
	"Adequate legs. Needs more kapustochka.",
	"*blank stare* ...Go get an egg.",
}

type PatrikSpotConfig = {
	SpotId: string,
	ParentPath: { string },
	Position: Vector3,
	YawDegrees: number,
	AccentColor: Color3,
	Subtitle: string,
	Lines: { string },
	GrantsWelcomeGift: boolean,
}

local PATRIK_SPOTS: { PatrikSpotConfig } = {
	{
		SpotId = "Lobby",
		ParentPath = { "Lobby" },
		Position = Vector3.new(0, 0, 8),
		YawDegrees = 180,
		AccentColor = Color3.fromRGB(95, 255, 130),
		Subtitle = "...bring kapustochka.",
		GrantsWelcomeGift = true,
		Lines = {
			"*ear twitch* ...Acceptable kapustochka.",
			"You look fast. Bring more kapustochka.",
			"*slow blink* Crunchy. Good enough.",
			"The dragon is loud. Go handle it. I'm standing here.",
			"Still standing. Still unbothered.",
			"World 2 has louder bass. Better kapustochka.",
			"Someone dropped a banana. Not my problem.",
			"*blank stare* ...Go win.",
			"Adequate speed. Needs more kapustochka.",
			"The boss fell. I did not move an inch.",
		},
	},
	{
		SpotId = "World1",
		ParentPath = { "Worlds", "World1" },
		Position = Vector3.new(6.5, 63, 707.5),
		YawDegrees = 0,
		AccentColor = Color3.fromRGB(115, 255, 140),
		Subtitle = "Dragon ahead. I'm standing.",
		GrantsWelcomeGift = false,
		Lines = {
			"The dragon is loud. Go deal with it. I'm standing here.",
			"*ear twitch* Five cabbages. Don't drop them.",
			"You climbed Dragon Peak. Adequate.",
			"*slow blink* Golden kapustochka tastes better.",
		},
	},
	{
		SpotId = "World2",
		ParentPath = { "Worlds", "World2" },
		Position = Vector3.new(426.5, 69, 648),
		YawDegrees = 0,
		AccentColor = Color3.fromRGB(0, 235, 255),
		Subtitle = "Louder bass. Better cabbage.",
		GrantsWelcomeGift = false,
		Lines = {
			"*blank stare* World 2. Louder bass. Better kapustochka.",
			"Mecha Overlord is buzzing. Go unplug it.",
			"Nice Air Dash. I still won't move.",
			"*tiny paw twitch* ...Acceptable cyber cabbage.",
		},
	},
	{
		SpotId = "World3",
		ParentPath = { "Worlds", "World3" },
		Position = Vector3.new(6.5, 94, 1934),
		YawDegrees = 0,
		AccentColor = Color3.fromRGB(105, 255, 78),
		Subtitle = "Acid below. Unbothered.",
		GrantsWelcomeGift = false,
		Lines = {
			"Glowing green acid. My feet are fine.",
			"Industrial catwalks ahead. Bring back crunchy kapustochka.",
			"*slow blink* You survived the factory. Good enough.",
			"Clear the stage. Then bring more kapustochka.",
		},
	},
	{
		SpotId = "World4",
		ParentPath = { "Worlds", "World4" },
		Position = Vector3.new(-552, 46, 1564),
		YawDegrees = 0,
		AccentColor = Color3.fromRGB(0, 240, 255),
		Subtitle = "Dark void. Pure bass.",
		GrantsWelcomeGift = false,
		Lines = {
			"*blank stare* Pitch black void. Peak kapustochka.",
			"Run fast. Mirror Patrik is watching.",
			"Zero panic. Maximum bass.",
			"*ear twitch* ...Acceptable speed.",
		},
	},
}

local MEME_POPUPS: { string } = {
	"PA-PA-PA-PATRIK!",
	"KAPUSTOCHKA +1",
	"*EAR TWITCH*",
	"ACCEPTABLE.",
	"100% UNBOTHERED",
	"CRUNCHY!",
	"PATRIK APPROVES (...)",
}

local initialized = false
local popupIndex = 0
local lastInteractAt: { [Player]: number } = {}
local claimedWelcomeGift: { [Player]: boolean } = {}
local connections: { RBXScriptConnection } = {}

local function createPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function resolveParent(path: { string }): Instance?
	local current: Instance = Workspace
	for _, seg in path do
		local nextInst = current:FindFirstChild(seg)
		if not nextInst then
			return nil
		end
		current = nextInst
	end
	return current
end

local function spawnFloatingPopup(originPos: Vector3, text: string, color: Color3)
	local anchor = createPart({
		Name = "PatrikMemePopup",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = CFrame.new(originPos),
		Color = color,
		Transparency = 1,
		CanCollide = false,
		Parent = Workspace,
	})
	anchor.CastShadow = false

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(9.5, 2.5)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 110
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(16, 18, 28)
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Parent = gui

	local riseTween = TweenService:Create(
		anchor,
		TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(originPos + Vector3.new(0, 6.5, 0)) }
	)
	local fadeTween = TweenService:Create(
		label,
		TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	riseTween:Play()
	fadeTween:Play()

	task.delay(1.3, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnShockwaveRing(centerPos: Vector3, accentColor: Color3)
	local ring = createPart({
		Name = "PatrikShockwaveRing",
		Size = Vector3.new(0.4, 4, 4),
		CFrame = CFrame.new(centerPos + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = Workspace,
	})
	ring.CastShadow = false

	local expand = TweenService:Create(
		ring,
		TweenInfo.new(0.65, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.2, 34, 34),
			Transparency = 1,
		}
	)
	expand:Play()

	task.delay(0.7, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function tryGrantWelcomeCoins(player: Player): boolean
	local serverFolder = ServerScriptService:FindFirstChild("Server")
	local servicesFolder = if serverFolder then serverFolder:FindFirstChild("Services") else nil
	local dataMod = if servicesFolder
		then servicesFolder:FindFirstChild("PlayerDataService")
		else nil
	if not dataMod or not dataMod:IsA("ModuleScript") then
		return false
	end

	local ok, dataService = pcall(require, dataMod)
	if ok and typeof(dataService) == "table" and typeof(dataService.AddCoins) == "function" then
		pcall(dataService.AddCoins, player, WELCOME_COINS)
		return true
	end
	return false
end

local function spawnStandingPatrik(spot: PatrikSpotConfig)
	local parentInst = resolveParent(spot.ParentPath)
	if not parentInst then
		return
	end

	local modelName = if spot.SpotId == "Lobby" then "PatrikNpc" else "PatrikNpc_" .. spot.SpotId
	if parentInst:FindFirstChild(modelName) then
		return
	end

	-- Snap automatically to SpeedRunMapBuilder's Start Zone PatrikAnchor when present!
	local spawnPos = spot.Position
	local baseCf = CFrame.new(spawnPos) * CFrame.Angles(0, math.rad(spot.YawDegrees), 0)
	local anchor = parentInst:FindFirstChild("PatrikAnchor")
	if anchor and anchor:IsA("BasePart") then
		spawnPos = anchor.Position
		baseCf = anchor.CFrame
	end

	local patrikModel = Instance.new("Model")
	patrikModel.Name = modelName
	patrikModel:SetAttribute("WorldId", spot.SpotId)
	patrikModel.Parent = parentInst

	-- Glowing VIP spotlight pedestal so standing Patrik stands out immediately
	local pedestal = createPart({
		Name = "PatrikPedestal",
		Size = Vector3.new(1.1, 8.5, 8.5),
		CFrame = baseCf * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(46, 54, 74),
		Shape = Enum.PartType.Cylinder,
		Parent = patrikModel,
	})

	local neonRim = createPart({
		Name = "PatrikAuraRim",
		Size = Vector3.new(0.35, 9.2, 9.2),
		CFrame = baseCf * CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = spot.AccentColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = patrikModel,
	})
	neonRim.CastShadow = false

	-- Subtle vertical beacon glow column behind Patrik
	local beaconBeam = createPart({
		Name = "PatrikSpotlightBeam",
		Size = Vector3.new(16, 4.2, 4.2),
		CFrame = baseCf * CFrame.new(0, 9.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 230, 105),
		Material = Enum.Material.Neon,
		Transparency = 0.88,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = patrikModel,
	})
	beaconBeam.CastShadow = false

	local y0 = 1.1
	local furBrown = Color3.fromRGB(145, 114, 88)
	local furCream = Color3.fromRGB(232, 220, 198)
	local darkInk = Color3.fromRGB(22, 22, 28)

	-- Rigid upright-standing wild hare (NO sofa — tall, unmistakable silhouette!)
	createPart({
		Name = "FootL",
		Size = Vector3.new(0.85, 0.45, 1.65),
		CFrame = baseCf * CFrame.new(-0.7, y0 + 0.22, -0.25),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "FootR",
		Size = Vector3.new(0.85, 0.45, 1.65),
		CFrame = baseCf * CFrame.new(0.7, y0 + 0.22, -0.25),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "LegL",
		Size = Vector3.new(0.72, 1.45, 0.82),
		CFrame = baseCf * CFrame.new(-0.7, y0 + 1.15, 0),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "LegR",
		Size = Vector3.new(0.72, 1.45, 0.82),
		CFrame = baseCf * CFrame.new(0.7, y0 + 1.15, 0),
		Color = furBrown,
		Parent = patrikModel,
	})

	local torso = createPart({
		Name = "Torso",
		Size = Vector3.new(2.2, 2.75, 1.75),
		CFrame = baseCf * CFrame.new(0, y0 + 3.05, 0),
		Color = furBrown,
		Parent = patrikModel,
	})
	patrikModel.PrimaryPart = torso

	createPart({
		Name = "Belly",
		Size = Vector3.new(1.5, 2.1, 0.3),
		CFrame = baseCf * CFrame.new(0, y0 + 2.95, -0.82),
		Color = furCream,
		Parent = patrikModel,
	})
	createPart({
		Name = "ArmL",
		Size = Vector3.new(0.48, 1.75, 0.56),
		CFrame = baseCf * CFrame.new(-1.3, y0 + 2.95, -0.06),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "ArmR",
		Size = Vector3.new(0.48, 1.75, 0.56),
		CFrame = baseCf * CFrame.new(1.3, y0 + 2.95, -0.06),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "Tail",
		Size = Vector3.new(0.8, 0.8, 0.8),
		CFrame = baseCf * CFrame.new(0, y0 + 2.0, 1.05),
		Color = furCream,
		Shape = Enum.PartType.Ball,
		Parent = patrikModel,
	})

	-- Angular wild-hare head + blank thousand-yard stare eyes + snout
	local head = createPart({
		Name = "Head",
		Size = Vector3.new(1.75, 1.55, 1.9),
		CFrame = baseCf * CFrame.new(0, y0 + 5.05, -0.1),
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "Snout",
		Size = Vector3.new(0.95, 0.72, 0.72),
		CFrame = baseCf * CFrame.new(0, y0 + 4.82, -1.15),
		Color = furCream,
		Parent = patrikModel,
	})
	createPart({
		Name = "Nose",
		Size = Vector3.new(0.32, 0.22, 0.22),
		CFrame = baseCf * CFrame.new(0, y0 + 4.96, -1.52),
		Color = darkInk,
		Parent = patrikModel,
	})
	createPart({
		Name = "EyeL",
		Size = Vector3.new(0.38, 0.38, 0.38),
		CFrame = baseCf * CFrame.new(-0.68, y0 + 5.26, -0.98),
		Color = darkInk,
		Shape = Enum.PartType.Ball,
		Parent = patrikModel,
	})
	createPart({
		Name = "EyeR",
		Size = Vector3.new(0.38, 0.38, 0.38),
		CFrame = baseCf * CFrame.new(0.68, y0 + 5.26, -0.98),
		Color = darkInk,
		Shape = Enum.PartType.Ball,
		Parent = patrikModel,
	})

	-- Tall signature black-tipped wild-hare upright ears (right ear twitches on interaction!)
	local earLBaseCf = baseCf * CFrame.new(-0.56, y0 + 6.9, 0.05) * CFrame.Angles(0, 0, math.rad(5))
	createPart({
		Name = "EarL",
		Size = Vector3.new(0.42, 2.35, 0.30),
		CFrame = earLBaseCf,
		Color = furBrown,
		Parent = patrikModel,
	})
	createPart({
		Name = "EarTipL",
		Size = Vector3.new(0.45, 0.52, 0.33),
		CFrame = earLBaseCf * CFrame.new(0, 1.1, 0),
		Color = darkInk,
		Parent = patrikModel,
	})

	local earRBaseCf = baseCf * CFrame.new(0.56, y0 + 6.9, 0.05) * CFrame.Angles(0, 0, math.rad(-5))
	local earR = createPart({
		Name = "EarR",
		Size = Vector3.new(0.42, 2.35, 0.30),
		CFrame = earRBaseCf,
		Color = furBrown,
		Parent = patrikModel,
	})
	local earTipR = createPart({
		Name = "EarTipR",
		Size = Vector3.new(0.45, 0.52, 0.33),
		CFrame = earRBaseCf * CFrame.new(0, 1.1, 0),
		Color = darkInk,
		Parent = patrikModel,
	})

	-- Glowing golden meme halo ring behind his ears
	createPart({
		Name = "PatrikHalo",
		Size = Vector3.new(0.24, 2.5, 2.5),
		CFrame = baseCf * CFrame.new(0, y0 + 6.8, 0.45) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(255, 215, 55),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Shape = Enum.PartType.Cylinder,
		Parent = patrikModel,
	})

	-- Crisp glowing Kapustochka hovering right beside Patrik
	local kapustochka = createPart({
		Name = "PatrikKapustochka",
		Size = Vector3.new(1.5, 1.4, 1.5),
		CFrame = baseCf * CFrame.new(-2.4, y0 + 1.4, -0.6),
		Color = Color3.fromRGB(80, 225, 85),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = patrikModel,
	})

	local spotlight = Instance.new("PointLight")
	spotlight.Name = "PatrikLight"
	spotlight.Color = spot.AccentColor
	spotlight.Brightness = 2.0
	spotlight.Range = 22
	spotlight.Parent = head

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "KapustochkaBurst"
	sparkles.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 255, 120)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 225, 70)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 235, 255)),
	})
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Lifetime = NumberRange.new(0.7, 1.3)
	sparkles.Speed = NumberRange.new(14, 26)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rate = 4
	sparkles.LightEmission = 0.85
	sparkles.Parent = torso

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PatrikSign"
	billboard.Size = UDim2.fromScale(11.5, 3.3)
	billboard.StudsOffset = Vector3.new(0, 4.4, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 110
	billboard.Parent = head

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	card.BackgroundTransparency = 0.1
	card.BorderSizePixel = 0
	card.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 215, 65)
	stroke.Thickness = 2.5
	stroke.Parent = card

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -12, 0.52, 0)
	nameLabel.Position = UDim2.fromOffset(6, 3)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.Text = "PATRIK"
	nameLabel.TextColor3 = Color3.fromRGB(255, 215, 65)
	nameLabel.TextScaled = true
	nameLabel.Parent = card

	local quoteLabel = Instance.new("TextLabel")
	quoteLabel.Name = "Quote"
	quoteLabel.Size = UDim2.new(1, -12, 0.40, 0)
	quoteLabel.Position = UDim2.new(0, 6, 0.55, 0)
	quoteLabel.BackgroundTransparency = 1
	quoteLabel.Font = Enum.Font.GothamBold
	quoteLabel.Text = spot.Subtitle
	quoteLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
	quoteLabel.TextScaled = true
	quoteLabel.Parent = card

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkToPatrikPrompt"
	prompt.ActionText = "Offer Kapustochka"
	prompt.ObjectText = "Patrik"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	CollectionService:AddTag(patrikModel, "PatrikNpc")
	CollectionService:AddTag(pedestal, "PatrikPedestal")

	local toastRemote = Registry.GetOrCreateEvent(Registry.RemoteNames.ToastNotification)
	local memeEvent = Registry.GetOrCreateEvent("PatrikMemeEvent")
	local spotLineIndex = 0

	local promptConn = prompt.Triggered:Connect(function(player: Player)
		local now = os.clock()
		local prev = lastInteractAt[player]
		if prev and (now - prev) < INTERACT_COOLDOWN_SECONDS then
			return
		end
		lastInteractAt[player] = now

		spotLineIndex = (spotLineIndex % #spot.Lines) + 1
		popupIndex = (popupIndex % #MEME_POPUPS) + 1
		local chosenLine = spot.Lines[spotLineIndex]
		local chosenPopup = MEME_POPUPS[popupIndex]

		quoteLabel.Text = chosenLine

		-- 1) Tiny deadpan ear twitch (the ONLY movement Patrik makes!)
		local twitchCf = earRBaseCf * CFrame.Angles(0, 0, math.rad(-14))
		earR.CFrame = twitchCf
		earTipR.CFrame = twitchCf * CFrame.new(0, 1.1, 0)
		task.delay(0.18, function()
			if earR.Parent then
				earR.CFrame = earRBaseCf
			end
			if earTipR.Parent then
				earTipR.CFrame = earRBaseCf * CFrame.new(0, 1.1, 0)
			end
		end)

		-- 2) Expanding neon shockwave ring from beneath Patrik's pedestal
		spawnShockwaveRing(spawnPos, spot.AccentColor)

		-- 3) Kapustochka particle fountain burst + light flash + bouncy cabbage pop
		sparkles:Emit(36)
		spotlight.Brightness = 9.0
		TweenService:Create(
			spotlight,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Brightness = 2.0 }
		):Play()

		local cabOrigin = kapustochka.CFrame
		TweenService:Create(
			kapustochka,
			TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true),
			{ CFrame = cabOrigin + Vector3.new(0, 1.8, 0) }
		):Play()

		-- 4) Floating meme popup text above Patrik
		spawnFloatingPopup(spawnPos + Vector3.new(0, 9.2, 0), chosenPopup, spot.AccentColor)

		-- 5) Notify client audio/meme banner listeners (S5-03 / S5-06)
		memeEvent:FireClient(player, {
			Kind = "PatrikInteract",
			WorldId = spot.SpotId,
			BannerText = chosenPopup,
			Quote = chosenLine,
		})

		-- 6) One-time welcome Kapustochka coin reward (Lobby) + deadpan ToastNotification
		if spot.GrantsWelcomeGift and not claimedWelcomeGift[player] then
			claimedWelcomeGift[player] = true
			local granted = tryGrantWelcomeCoins(player)
			local welcomeText = if granted
				then string.format(
					'Patrik: "*slow blink* ...Acceptable kapustochka." (+%d Coins)',
					WELCOME_COINS
				)
				else 'Patrik: "*slow blink* ...Acceptable kapustochka."'
			toastRemote:FireClient(player, {
				Kind = "Reward",
				Text = welcomeText,
			})
		else
			toastRemote:FireClient(player, {
				Kind = "Info",
				Text = string.format('Patrik: "%s"', chosenLine),
			})
		end
	end)

	table.insert(connections, promptConn)
end

local function getOptionalService(name: string): { [string]: any }?
	local serverFolder = ServerScriptService:FindFirstChild("Server")
	local servicesFolder = if serverFolder then serverFolder:FindFirstChild("Services") else nil
	local mod = if servicesFolder then servicesFolder:FindFirstChild(name) else nil
	if mod and mod:IsA("ModuleScript") then
		local ok, svc = pcall(require, mod)
		if ok and typeof(svc) == "table" then
			return svc :: { [string]: any }
		end
	end
	return nil
end

local function bindPupupomppuCenterPatrik()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	if not lobby then
		return
	end

	local mon = lobby:FindFirstChild("HeroBunnyMonument")
	if not mon or not mon:IsA("Model") then
		return
	end

	local torso = mon:FindFirstChild("Torso")
	local head = mon:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") then
		-- Fallback if running against an older place before Studio rebuild
		local fallback = mon.PrimaryPart or mon:FindFirstChildWhichIsA("BasePart")
		if not fallback then
			return
		end
		torso = fallback
	end

	local anchorPart = torso :: BasePart
	local earR = mon:FindFirstChild("EarR")
	local earTipR = mon:FindFirstChild("EarTipR")
	local earRBaseCf = if earR and earR:IsA("BasePart") then earR.CFrame else nil
	local earTipRBaseCf = if earTipR and earTipR:IsA("BasePart") then earTipR.CFrame else nil
	local kapustochka = mon:FindFirstChild("PatrikKapustochka")
	local sparkles = anchorPart:FindFirstChild("KapustochkaBurst")
	local spotlight = if head then head:FindFirstChild("PatrikLight") else nil

	local existingPrompt = anchorPart:FindFirstChild("TalkToPatrikPrompt")
	if existingPrompt then
		existingPrompt:Destroy()
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkToPatrikPrompt"
	prompt.ActionText = "Offer Lettuce (Kapustochka)"
	prompt.ObjectText = "Patrik"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchorPart

	CollectionService:AddTag(mon, "PatrikNpc")

	local noticeRemote = PupuRemotes.GetEvent(PupuRemotes.EventNames.GamepassNotice)
	local memeEvent = Registry.GetOrCreateEvent("PatrikMemeEvent")
	local accentColor = Color3.fromRGB(95, 255, 130)
	local lineIndex = 0
	local spawnPos = anchorPart.Position - Vector3.new(0, 4.5, 0)

	local promptConn = prompt.Triggered:Connect(function(player: Player)
		local now = os.clock()
		local prev = lastInteractAt[player]
		if prev and (now - prev) < INTERACT_COOLDOWN_SECONDS then
			return
		end
		lastInteractAt[player] = now

		-- 1) Deadpan ear twitch
		if earR and earR:IsA("BasePart") and earRBaseCf then
			earR.CFrame = earRBaseCf * CFrame.Angles(0, 0, math.rad(-14))
			if earTipR and earTipR:IsA("BasePart") and earTipRBaseCf then
				earTipR.CFrame = earTipRBaseCf * CFrame.Angles(0, 0, math.rad(-14))
			end
			task.delay(0.18, function()
				if earR.Parent then
					earR.CFrame = earRBaseCf
				end
				if earTipR and earTipR:IsA("BasePart") and earTipRBaseCf and earTipR.Parent then
					earTipR.CFrame = earTipRBaseCf
				end
			end)
		end

		-- 2) Expanding neon shockwave ring & sparkle fountain
		spawnShockwaveRing(spawnPos, accentColor)
		if sparkles and sparkles:IsA("ParticleEmitter") then
			sparkles:Emit(40)
		end
		if spotlight and spotlight:IsA("PointLight") then
			spotlight.Brightness = 9.0
			TweenService:Create(
				spotlight,
				TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Brightness = 2.0 }
			):Play()
		end
		if kapustochka and kapustochka:IsA("BasePart") then
			local cabOrigin = kapustochka.CFrame
			TweenService:Create(
				kapustochka,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true),
				{ CFrame = cabOrigin + Vector3.new(0, 2.0, 0) }
			):Play()
		end

		-- 3) Turn in any held Lettuces (Kapustochka) for Pupupomppu Cash + Jump Power!
		local kapSvc = getOptionalService("KapustochkaService")
		local plotSvc = getOptionalService("PlotAndEconomyService")
		local turnedIn = 0
		if kapSvc and typeof(kapSvc.ConsumeHeldForPupupomppu) == "function" then
			local ok, count = pcall(kapSvc.ConsumeHeldForPupupomppu, player)
			if ok and typeof(count) == "number" then
				turnedIn = math.max(0, math.floor(count))
			end
		end

		popupIndex = (popupIndex % #MEME_POPUPS) + 1
		local chosenPopup = MEME_POPUPS[popupIndex]
		local bannerText: string

		if turnedIn > 0 then
			local cashReward = turnedIn * PUPU_CASH_PER_LETTUCE
			local powerReward = turnedIn * PUPU_POWER_PER_LETTUCE
			if plotSvc then
				if typeof(plotSvc.AddCash) == "function" then
					pcall(plotSvc.AddCash, player, cashReward)
				end
				if typeof(plotSvc.AddJumpPower) == "function" then
					pcall(plotSvc.AddJumpPower, player, powerReward)
				end
			end
			chosenPopup = string.format("ACCEPTABLE! (+%d LETTUCE)", turnedIn)
			bannerText = string.format(
				'Patrik: "*slow blink* ...Acceptable kapustochka." (+$%d Cash, +%d Jump Power!)',
				cashReward,
				powerReward
			)
		elseif not claimedWelcomeGift[player] then
			claimedWelcomeGift[player] = true
			if plotSvc and typeof(plotSvc.AddCash) == "function" then
				pcall(plotSvc.AddCash, player, PUPU_WELCOME_CASH)
			end
			bannerText = string.format(
				'Patrik: "*ear twitch* ...Bring lettuce from the run track." (+$%d Cash)',
				PUPU_WELCOME_CASH
			)
		else
			lineIndex = (lineIndex % #PUPU_PATRIK_LINES) + 1
			bannerText = string.format('Patrik: "%s"', PUPU_PATRIK_LINES[lineIndex])
		end

		spawnFloatingPopup(anchorPart.Position + Vector3.new(0, 10.5, 0), chosenPopup, accentColor)
		noticeRemote:FireClient(player, {
			Message = bannerText,
			AccentColor = accentColor,
		})
		memeEvent:FireClient(player, {
			Kind = "PatrikInteract",
			WorldId = "PupupomppuValley",
			BannerText = chosenPopup,
			Quote = bannerText,
		})
	end)

	table.insert(connections, promptConn)
end

local PatrikNpcService: Types.ModuleLifecycle = {
	Order = 26,
}

function PatrikNpcService.Init()
	if initialized then
		return
	end
	initialized = true
	if Workspace:FindFirstChild("World") then
		bindPupupomppuCenterPatrik()
		return
	end
	for _, spot in PATRIK_SPOTS do
		spawnStandingPatrik(spot)
	end
end

function PatrikNpcService.OnPlayerRemoving(player: Player)
	lastInteractAt[player] = nil
	claimedWelcomeGift[player] = nil
end

function PatrikNpcService.OnShutdown()
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
end

return table.freeze(PatrikNpcService)
