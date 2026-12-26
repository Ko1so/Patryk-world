--!strict
-- Client Controller: CosmeticTrailController (Order = 58, M10-26)
-- Renders EVERY player's equipped cosmetic trail (18 multi-gradient trails from ToolConfig.Trails)
-- live on their character with rich 2-3 stop ColorSequences + themed sparkle ParticleEmitters!
-- Zero leaks on respawn or player leaving (managed cleanly via Janitor).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ToolConfig = require(ConfigFolder:WaitForChild("ToolConfig") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local globalJanitor = Janitor.new()
local playerJanitors: { [Player]: Janitor.Janitor } = {}
local charTrailJanitors: { [Player]: Janitor.Janitor } = {}
local initialized = false

local function buildColorSequence(trailId: string): ColorSequence?
	local def = ToolConfig.GetTrail(trailId)
	if not def or def.Id == "None" then
		return nil
	end
	if def.SecondaryColor and def.TertiaryColor then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, def.Color),
			ColorSequenceKeypoint.new(0.5, def.SecondaryColor),
			ColorSequenceKeypoint.new(1, def.TertiaryColor),
		})
	elseif def.SecondaryColor then
		return ColorSequence.new(def.Color, def.SecondaryColor)
	end
	return ColorSequence.new(def.Color)
end

local function refreshPlayerTrail(player: Player)
	local oldCharJan = charTrailJanitors[player]
	if oldCharJan then
		oldCharJan:Cleanup()
	end

	local rawTrail = player:GetAttribute("EquippedTrail")
	local trailId = if typeof(rawTrail) == "string" then rawTrail else "None"
	local def = ToolConfig.GetTrail(trailId)
	if not def or def.Id == "None" then
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local colorSeq = buildColorSequence(trailId)
	if not colorSeq then
		return
	end

	local cJan = charTrailJanitors[player]
	if not cJan then
		cJan = Janitor.new()
		charTrailJanitors[player] = cJan
	end

	local topAtt = Instance.new("Attachment")
	topAtt.Name = "PupuCosmeticTrailTop"
	topAtt.Position = Vector3.new(0, 1.35, 0.35)
	topAtt.Parent = root
	cJan:Add(topAtt)

	local botAtt = Instance.new("Attachment")
	botAtt.Name = "PupuCosmeticTrailBot"
	botAtt.Position = Vector3.new(0, -1.35, 0.35)
	botAtt.Parent = root
	cJan:Add(botAtt)

	local trail = Instance.new("Trail")
	trail.Name = "PupuCosmeticTrail_" .. def.Id
	trail.Attachment0 = topAtt
	trail.Attachment1 = botAtt
	trail.Color = colorSeq
	trail.Lifetime = 0.52
	trail.MinLength = 0.12
	trail.FaceCamera = false
	trail.LightEmission = 0.85
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.75, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	trail.Parent = root
	cJan:Add(trail)

	local sparkleRate = def.SparkleRate or 0
	if sparkleRate > 0 then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "PupuCosmeticTrailSparkles"
		pe.Color = colorSeq
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Lifetime = NumberRange.new(0.28, 0.55)
		pe.Rate = sparkleRate
		pe.Speed = NumberRange.new(2, 6)
		pe.SpreadAngle = Vector2.new(140, 140)
		pe.LightEmission = 1
		pe.Parent = botAtt
		cJan:Add(pe)
	end
end

local function watchPlayer(player: Player)
	local pJan = Janitor.new()
	playerJanitors[player] = pJan

	pJan:Add(player:GetAttributeChangedSignal("EquippedTrail"):Connect(function()
		refreshPlayerTrail(player)
	end))
	pJan:Add(player.CharacterAdded:Connect(function(char: Model)
		task.spawn(function()
			char:WaitForChild("HumanoidRootPart", 5)
			if player.Parent == Players and player.Character == char then
				refreshPlayerTrail(player)
			end
		end)
	end))
	pJan:Add(player.CharacterRemoving:Connect(function()
		local cJan = charTrailJanitors[player]
		if cJan then
			cJan:Cleanup()
		end
	end))

	if player.Character then
		refreshPlayerTrail(player)
	end
end

local function unwatchPlayer(player: Player)
	local pJan = playerJanitors[player]
	if pJan then
		pJan:Destroy()
		playerJanitors[player] = nil
	end
	local cJan = charTrailJanitors[player]
	if cJan then
		cJan:Destroy()
		charTrailJanitors[player] = nil
	end
end

local CosmeticTrailController = {
	Order = 58,
}

function CosmeticTrailController.Init()
	if initialized then
		return
	end
	initialized = true
end

function CosmeticTrailController.Start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	globalJanitor:Add(Players.PlayerAdded:Connect(watchPlayer))
	globalJanitor:Add(Players.PlayerRemoving:Connect(unwatchPlayer))
end

function CosmeticTrailController.Cleanup()
	globalJanitor:Cleanup()
	for player in playerJanitors do
		unwatchPlayer(player)
	end
end

return table.freeze(CosmeticTrailController)
