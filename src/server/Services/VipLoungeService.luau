--!strict
-- M11-06: Visible 3D VIP Golden Lounge Service (Order = 18).
-- Wires the golden VIP Archway barrier (smooth VIP Gamepass prompt for non-VIPs, free entry for VIPs),
-- the 15-minute VIP Golden Chest (scaled Cash + 5m 2x Heat), and the 3x VIP Golden Dance Pad!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local SkyBiomeConfig = require(ConfigFolder:WaitForChild("SkyBiomeConfig") :: ModuleScript)
local NetFolder = Shared:WaitForChild("Net")
local Remotes = require(NetFolder:WaitForChild("Remotes") :: ModuleScript)
local UtilsFolder = Shared:WaitForChild("Utils")
local Janitor = require(UtilsFolder:WaitForChild("Janitor") :: ModuleScript)

local GamepassService = require(script.Parent:WaitForChild("GamepassService") :: ModuleScript)
local PlotAndEconomyService =
	require(script.Parent:WaitForChild("PlotAndEconomyService") :: ModuleScript)

local VIP_CHEST_COOLDOWN_SECONDS = 15 * 60
local VIP_PROMPT_DEBOUNCE = 4.0
local VIP_PAD_RADIUS = 7.2
local VIP_PAD_TICK_SECONDS = 0.55

local globalJanitor = Janitor.new()
local lastChestClaimAt: { [number]: number } = {}
local lastVipPromptAt: { [Player]: number } = {}
local vipPadParts: { BasePart } = {}

local devNoticeRemote: RemoteEvent? = nil
local powerTrainedRemote: RemoteEvent? = nil
local requestPromptGamepassRemote: RemoteEvent? = nil

local function notify(player: Player, msg: string, color: Color3)
	if devNoticeRemote and player.Parent == Players then
		devNoticeRemote:FireClient(player, {
			Message = msg,
			AccentColor = color,
		})
	end
end

local function promptVipPurchase(player: Player)
	local now = os.clock()
	if (now - (lastVipPromptAt[player] or 0)) < VIP_PROMPT_DEBOUNCE then
		return
	end
	lastVipPromptAt[player] = now
	notify(
		player,
		"VIP GOLDEN LOUNGE: Unlock VIP Crown for 3x VIP Dance Pad, 15m Chest & 1.5x All Stats!",
		Color3.fromRGB(255, 206, 54)
	)
	if requestPromptGamepassRemote then
		-- Client-side LobbyShopAndPlotUI listens to GamepassNotice; server can prompt directly via GamepassService
		local gpDef =
			require(ConfigFolder:WaitForChild("GamepassConfig") :: ModuleScript).GetById("VIP")
		if gpDef and gpDef.GamePassId > 0 then
			pcall(function()
				game:GetService("MarketplaceService")
					:PromptGamePassPurchase(player, gpDef.GamePassId)
			end)
		end
	end
end

local function handleClaimVipChest(player: Player)
	if not GamepassService.OwnsPass(player, "VIP") then
		promptVipPurchase(player)
		return
	end

	local now = os.time()
	local last = lastChestClaimAt[player.UserId] or 0
	local rem = VIP_CHEST_COOLDOWN_SECONDS - (now - last)
	if rem > 0 then
		local mins = math.floor(rem / 60)
		local secs = rem % 60
		notify(
			player,
			string.format("VIP Golden Chest recharging: %02d:%02d remaining!", mins, secs),
			Color3.fromRGB(255, 212, 68)
		)
		return
	end

	lastChestClaimAt[player.UserId] = now
	local profile = PlotAndEconomyService.GetProfile(player)
	local petRate = 0
	if profile then
		for _, pet in profile.Pets do
			petRate += pet.CashPerSec
		end
	end
	local reward = math.max(750, math.floor(750 + petRate * 20))
	PlotAndEconomyService.AddCash(player, reward)
	PlotAndEconomyService.ActivateHeatMultiplier(player, 5 * 60)
	notify(
		player,
		string.format("VIP GOLDEN CHEST CLAIMED! +$%d Cash + 5m 2x Heat!", reward),
		Color3.fromRGB(255, 224, 72)
	)
end

local function bindVipBarrier(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local prompt = inst:FindFirstChild("VipGatePrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		globalJanitor:Add(prompt.Triggered:Connect(function(player: Player)
			if GamepassService.OwnsPass(player, "VIP") then
				notify(
					player,
					"Welcome to the VIP Golden Lounge! Grab your Chest & 3x Dance Pad!",
					Color3.fromRGB(255, 216, 64)
				)
			else
				promptVipPurchase(player)
			end
		end))
	end
end

local function bindVipChest(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local prompt = inst:FindFirstChild("VipChestPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		globalJanitor:Add(prompt.Triggered:Connect(handleClaimVipChest))
	end
end

local function registerVipPad(inst: Instance)
	if inst:IsA("BasePart") and not table.find(vipPadParts, inst) then
		table.insert(vipPadParts, inst)
	end
end

local VipLoungeService = {
	Order = 18,
}

function VipLoungeService.Init()
	devNoticeRemote = Remotes.GetEvent(Remotes.EventNames.DevProductNotice)
	powerTrainedRemote = Remotes.GetEvent(Remotes.EventNames.PowerTrained)
	requestPromptGamepassRemote = Remotes.GetEvent(Remotes.EventNames.RequestPromptGamepass)
end

function VipLoungeService.Start()
	for _, b in CollectionService:GetTagged("VipGateBarrier") do
		bindVipBarrier(b)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("VipGateBarrier"):Connect(bindVipBarrier)
	)

	for _, c in CollectionService:GetTagged("VipDailyChest") do
		bindVipChest(c)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("VipDailyChest"):Connect(bindVipChest)
	)

	for _, p in CollectionService:GetTagged("VipDancePad") do
		registerVipPad(p)
	end
	globalJanitor:Add(
		CollectionService:GetInstanceAddedSignal("VipDancePad"):Connect(registerVipPad)
	)

	-- Gentle server check for players standing on the 3x VIP Golden Dance Pad!
	local accum = 0
	globalJanitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < VIP_PAD_TICK_SECONDS then
			return
		end
		accum = 0

		for _, player in Players:GetPlayers() do
			local onAnyVipPad = false
			if player:GetAttribute("InRunZone") ~= true then
				local char = player.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if root and root:IsA("BasePart") then
					for _, pad in vipPadParts do
						if not pad.Parent then
							continue
						end
						local flatDist = Vector2.new(
							root.Position.X - pad.Position.X,
							root.Position.Z - pad.Position.Z
						).Magnitude
						if flatDist <= VIP_PAD_RADIUS then
							if not GamepassService.OwnsPass(player, "VIP") then
								-- Gently push non-VIP back out past the archway & show VIP offer!
								root.CFrame = CFrame.new(
									pad.Position.X - 28,
									pad.Position.Y + 4,
									pad.Position.Z
								)
								promptVipPurchase(player)
							else
								onAnyVipPad = true
								local profile = PlotAndEconomyService.GetProfile(player)
								if profile then
									local baseGain = SkyBiomeConfig.GetGainPerRep(
										profile.EquippedLegs,
										#profile.EquippedPetUids,
										true,
										profile.DancePadLevel
									)
									local odUntil = player:GetAttribute("DanceOverdriveUntil")
									local isOverdrive = typeof(odUntil) == "number"
										and odUntil > workspace:GetServerTimeNow()
									local odMult = if isOverdrive then 2.0 else 1.0
									-- 3x VIP Pad bonus stacked with Gamepass & 2x Super Saiyan Overdrive!
									local vipGain = math.max(
										3,
										math.floor(
											baseGain
													* 3.0
													* GamepassService.GetPowerMultiplier(player)
													* odMult
												+ 0.5
										)
									)
									local newPower =
										PlotAndEconomyService.AddJumpPower(player, vipGain)
									if powerTrainedRemote then
										powerTrainedRemote:FireClient(player, {
											JumpPower = newPower,
											Gain = vipGain,
											OnGymPad = true,
											Overdrive = isOverdrive,
											Combo = if isOverdrive
												then (player:GetAttribute("DanceOverdriveCombo") or 1)
												else 0,
										})
									end
								end
							end
							break
						end
					end
				end
			end
			if player:GetAttribute("OnVipDancePad") ~= onAnyVipPad then
				player:SetAttribute("OnVipDancePad", onAnyVipPad)
			end
		end
	end))
end

function VipLoungeService.OnPlayerRemoving(player: Player)
	lastVipPromptAt[player] = nil
end

function VipLoungeService.OnShutdown()
	globalJanitor:Cleanup()
	table.clear(lastVipPromptAt)
	table.clear(vipPadParts)
end

return table.freeze(VipLoungeService)
