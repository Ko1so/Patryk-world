--!strict
-- M11-05: Social Server Boost Totem Service (Order = 17).
-- Manages server-wide stacking 15-minute 2x Server Luck & 2x Server Cash events,
-- wires the Lobby ServerBoostTotem ProximityPrompts to DevProductService, fires golden
-- server-wide shoutouts + fireworks bursts, and exposes live multipliers to economy & sky rolls!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local DevProductService = require(script.Parent:WaitForChild("DevProductService") :: ModuleScript)
local RewardGrantService = require(script.Parent:WaitForChild("RewardGrantService") :: ModuleScript)

local BOOST_SECONDS = 15 * 60

local globalJanitor = Janitor.new()
local serverLuckUntil = 0
local serverCashUntil = 0
local lastSponsorName = ""

local boostSyncRemote: RemoteEvent? = nil
local heistAlertRemote: RemoteEvent? = nil

local function buildPayload(): { [string]: any }
	local now = os.time()
	return {
		LuckRemaining = math.max(0, serverLuckUntil - now),
		CashRemaining = math.max(0, serverCashUntil - now),
		Sponsor = lastSponsorName,
	}
end

local function syncAll(targetPlayer: Player?)
	Workspace:SetAttribute("ServerLuckBoostUntil", serverLuckUntil)
	-- LiveEventService's 2x Phonk Fever extends the same attribute, so never shorten it here
	local cashUntil = Workspace:GetAttribute("ServerCashBoostUntil")
	Workspace:SetAttribute(
		"ServerCashBoostUntil",
		math.max(serverCashUntil, if typeof(cashUntil) == "number" then cashUntil else 0)
	)
	Workspace:SetAttribute("ServerBoostSponsor", lastSponsorName)

	if boostSyncRemote then
		local payload = buildPayload()
		if targetPlayer then
			boostSyncRemote:FireClient(targetPlayer, payload)
		else
			boostSyncRemote:FireAllClients(payload)
		end
	end
end

local function burstTotemFireworks(accent: Color3)
	for _, totem in CollectionService:GetTagged("ServerBoostTotem") do
		local crystal = totem:FindFirstChild("ApexCrystal")
		if crystal and crystal:IsA("BasePart") then
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(accent, Color3.fromRGB(255, 255, 255))
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.2),
				NumberSequenceKeypoint.new(1, 0),
			})
			pe.Lifetime = NumberRange.new(0.8, 1.6)
			pe.Speed = NumberRange.new(22, 46)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.LightEmission = 1
			pe.Rate = 0
			pe.Parent = crystal
			pe:Emit(55)
			task.delay(2.2, function()
				if pe.Parent then
					pe:Destroy()
				end
			end)
		end
	end
end

local function bindTotemPrompts(totem: Instance)
	local base = totem:FindFirstChild("TotemBase")
	local core = totem:FindFirstChild("TotemCore")
	local luckPrompt = if base then base:FindFirstChild("BoostLuckPrompt") else nil
	local cashPrompt = if core then core:FindFirstChild("BoostCashPrompt") else nil

	if luckPrompt and luckPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(luckPrompt.Triggered:Connect(function(player: Player)
			DevProductService.PromptProduct(player, "ServerLuck2x15m")
		end))
	end
	if cashPrompt and cashPrompt:IsA("ProximityPrompt") then
		globalJanitor:Add(cashPrompt.Triggered:Connect(function(player: Player)
			DevProductService.PromptProduct(player, "ServerCash2x15m")
		end))
	end
end

local ServerBoostService = {
	Order = 17,
}

function ServerBoostService.GetLuckMultiplier(): number
	return if os.time() < serverLuckUntil then 2.0 else 1.0
end

function ServerBoostService.GetCashMultiplier(): number
	return if os.time() < serverCashUntil then 2.0 else 1.0
end

function ServerBoostService.ActivateBoost(
	sponsor: Player,
	kind: "Luck" | "Cash",
	durationSeconds: number
)
	local now = os.time()
	local dur = math.max(60, math.floor(durationSeconds))
	lastSponsorName = sponsor.DisplayName

	local accent: Color3
	local label: string
	if kind == "Luck" then
		serverLuckUntil = math.max(serverLuckUntil, now) + dur
		accent = Color3.fromRGB(82, 248, 128)
		label = "2x SERVER LUCK"
	else
		serverCashUntil = math.max(serverCashUntil, now) + dur
		accent = Color3.fromRGB(255, 212, 54)
		label = "2x SERVER CASH"
	end

	syncAll(nil)
	burstTotemFireworks(accent)

	if heistAlertRemote then
		heistAlertRemote:FireAllClients({
			Kind = "MythicSpawned",
			PlayerName = sponsor.DisplayName,
			Rarity = "Mythic",
			Message = string.format(
				"SERVER HERO! %s GIFTED %s TO EVERYONE (%d min)!",
				sponsor.DisplayName,
				label,
				math.floor(dur / 60)
			),
			AccentColor = accent,
		})
	end
end

function ServerBoostService.Init()
	boostSyncRemote = Remotes.GetEvent(Remotes.EventNames.ServerBoostSync)
	heistAlertRemote = Remotes.GetEvent(Remotes.EventNames.HeistAlert)

	-- [DEV 3] The boost is server state, so it starts once the receipt is safely stored
	local function registerBoost(id: "ServerLuck2x15m" | "ServerCash2x15m", kind: "Luck" | "Cash")
		DevProductService.Register(id, {
			Grant = function(): boolean
				return true
			end,
			AfterSave = function(player: Player)
				ServerBoostService.ActivateBoost(player, kind, BOOST_SECONDS)
			end,
		})
	end
	registerBoost("ServerLuck2x15m", "Luck")
	registerBoost("ServerCash2x15m", "Cash")
	RewardGrantService.OnServerLuckReward(function(player: Player, seconds: number)
		ServerBoostService.ActivateBoost(player, "Luck", seconds)
	end)
end

function ServerBoostService.Start()
	for _, totem in CollectionService:GetTagged("ServerBoostTotem") do
		bindTotemPrompts(totem)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("ServerBoostTotem"):Connect(bindTotemPrompts)
	)

	-- Periodic 5s sync while a boost is active so all timers stay crisp
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < 5.0 then
			return
		end
		accum = 0
		local now = os.time()
		if serverLuckUntil > now or serverCashUntil > now then
			syncAll(nil)
		end
	end))
end

function ServerBoostService.OnPlayerAdded(player: Player)
	syncAll(player)
end

function ServerBoostService.OnShutdown()
	globalJanitor:Cleanup()
end

return table.freeze(ServerBoostService)
