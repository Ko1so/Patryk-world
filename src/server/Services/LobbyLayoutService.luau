--!strict
-- M19-03: brings a lobby that was saved with an older world builder to LobbyLayoutConfig
-- (Order = 14.1, before LobbyStationsService hangs the event timer under the Mythic timer screen).
-- tools/Builders/LobbyWorldBuilder builds the same result directly, so both kinds of world end up equal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LobbyLayoutConfig = require(ConfigFolder:WaitForChild("LobbyLayoutConfig") :: ModuleScript)

local VERSION_ATTRIBUTE = "LayoutVersion"
local BOOTHS = table.freeze({ "Shop_Legs", "Shop_Gear", "Board_EggIndex" })
local TIMER = "GlobalMythicTimer"
local LAMP_COLOR = Color3.fromRGB(255, 226, 178)
local SIGN_INK = Color3.fromRGB(23, 19, 31)

local LobbyLayoutService = {
	Order = 14.1,
}

-- True only the first time. A model that already carries a version stands in its new place.
local function claim(model: Instance): boolean
	if model:GetAttribute(VERSION_ATTRIBUTE) ~= nil then
		return false
	end
	model:SetAttribute(VERSION_ATTRIBUTE, LobbyLayoutConfig.Version)
	return true
end

local function moveToNewSpot(model: Model)
	local legacy = LobbyLayoutConfig.GetLegacyCFrame(model.Name)
	if legacy then
		local move = LobbyLayoutConfig.GetCFrame(model.Name) * legacy:Inverse()
		model:PivotTo(move * model:GetPivot())
	end
end

local function addStallLamp(booth: Model)
	local counter = booth.PrimaryPart
	if not counter then
		return
	end
	local spec = LobbyLayoutConfig.StallLamp
	local holder = Instance.new("Attachment")
	holder.Name = "StallLamp"
	holder.CFrame = counter.CFrame:ToObjectSpace(
		LobbyLayoutConfig.GetCFrame(booth.Name) * CFrame.new(0, spec.Height, -spec.Forward)
	)
	local light = Instance.new("PointLight")
	light.Range = spec.Range
	light.Brightness = spec.Brightness
	light.Color = LAMP_COLOR
	light.Parent = holder
	holder.Parent = counter
end

local function upgradeBooth(booth: Model)
	if not claim(booth) then
		return
	end
	moveToNewSpot(booth)
	addStallLamp(booth)
	local title = booth:FindFirstChild("FloatingShopTitle", true)
	if title and title:IsA("BillboardGui") then
		title.Enabled = false
	end
end

local function upgradeTimer(board: Model)
	if not claim(board) then
		return
	end
	moveToNewSpot(board)
	-- The board is raised above the stalls, so its pylons grow down to the ground
	local lift = LobbyLayoutConfig.GetCFrame(board.Name).Position.Y
	for _, name in { "LeftPylon", "RightPylon" } do
		local pylon = board:FindFirstChild(name)
		if pylon and pylon:IsA("BasePart") then
			pylon.Size += Vector3.new(0, lift, 0)
			pylon.CFrame *= CFrame.new(0, -lift / 2, 0)
		end
	end
	-- The Mythic ring floats at 1850; older boards say 1650
	for _, item in board:GetDescendants() do
		if item:IsA("TextLabel") then
			item.Text = string.gsub(item.Text, "Y=1650", "Y=1850")
		end
	end
end

-- The name sign goes up out of the first view, so the launch gate shows under it
local function upgradePlot(plot: Instance)
	if not claim(plot) then
		return
	end
	local sign = plot:FindFirstChild("OwnerSign")
	if sign and sign:IsA("BasePart") then
		sign.CFrame += Vector3.new(0, LobbyLayoutConfig.PlotOwnerSignLift, 0)
	end
	for _, name in { "GatePillarL", "GatePillarR" } do
		local pillar = plot:FindFirstChild(name)
		if pillar and pillar:IsA("BasePart") then
			pillar.Size = LobbyLayoutConfig.PlotGatePillarSize
			pillar.CFrame += Vector3.new(0, LobbyLayoutConfig.PlotGatePillarLift, 0)
		end
	end
end

-- Only text saved in the world. The plaza is built by LobbyPlazaUpgradeService and the incubator
-- timers belong to the egg system.
local function restyleSavedText(lobby: Instance)
	for _, section in lobby:GetChildren() do
		if section.Name == "M11_ConversionPlaza" then
			continue
		end
		for _, item in section:GetDescendants() do
			if not item:IsA("TextLabel") or item:FindFirstAncestor("TimerGui") then
				continue
			end
			item.Font = Enum.Font.GothamBlack
			item.TextStrokeTransparency = 1
			if not item:FindFirstChildOfClass("UIStroke") then
				local outline = Instance.new("UIStroke")
				outline.Color = SIGN_INK
				outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
				outline.Thickness = 0.07
				outline.Parent = item
			end
		end
	end
end

local function fixLaunchPadSign(world: Instance)
	local zone = world:FindFirstChild("BorderAndJumpZone")
	local pad = if zone then zone:FindFirstChild("SpaceLaunchPad", true) else nil
	if not pad then
		return
	end
	for _, item in pad:GetDescendants() do
		if item:IsA("TextLabel") and string.find(item.Text, "[SPACE]", 1, true) then
			item.Text = "Step On & Hit the Green Zone to Blast Into Space!"
		end
	end
end

function LobbyLayoutService.Init()
	local world = Workspace:FindFirstChild("World")
	if not world then
		return
	end
	fixLaunchPadSign(world)
	local lobby = world:FindFirstChild("Lobby")
	if not lobby then
		return
	end

	local shops = lobby:FindFirstChild("Shops")
	for _, name in BOOTHS do
		local booth = if shops then shops:FindFirstChild(name) else nil
		if booth and booth:IsA("Model") then
			upgradeBooth(booth)
		end
	end
	local timer = lobby:FindFirstChild(TIMER)
	if timer and timer:IsA("Model") then
		upgradeTimer(timer)
	end
	local plots = lobby:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			upgradePlot(plot)
		end
	end
	restyleSavedText(lobby)
end

return table.freeze(LobbyLayoutService)
