--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local DataFolder = Shared:WaitForChild("Data")
local PetsData = require(DataFolder:WaitForChild("Pets") :: ModuleScript)
local ShoesData = require(DataFolder:WaitForChild("Shoes") :: ModuleScript)

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)

export type ComputedStats = {
	WalkSpeed: number,
	JumpHeight: number,
	Ability: Types.ShoeAbility,
	CoinMultiplier: number,
	PetBossDps: number,
	PetSpeedBonus: number,
}

export type BonusSnapshot = {
	ExtraWalkSpeed: number,
	RebirthCoinMultiplier: number,
	GetPetTierMultiplier: ((instanceId: string) -> number)?,
}

export type BonusProvider = (player: Player) -> BonusSnapshot?

type ActiveBuff = {
	SpeedMultiplier: number,
	JumpMultiplier: number,
	Generation: number,
}

local MIN_WALK_SPEED = 6
local MAX_WALK_SPEED = 95
local MIN_JUMP_HEIGHT = 2
local MAX_JUMP_HEIGHT = 30

local activeBuffs: { [Player]: { [string]: ActiveBuff } } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
local bonusProviders: { BonusProvider } = {}

local function isFinitePositive(value: number): boolean
	return value == value and math.abs(value) < math.huge and value > 0
end

local function gatherBonuses(player: Player): (number, number, ((instanceId: string) -> number)?)
	local extraWalkSpeed = 0
	local rebirthCoinMult = 1
	local tierMultFn: ((instanceId: string) -> number)? = nil

	for _, provider in bonusProviders do
		local snap = provider(player)
		if snap then
			if snap.ExtraWalkSpeed == snap.ExtraWalkSpeed and snap.ExtraWalkSpeed > 0 then
				extraWalkSpeed += snap.ExtraWalkSpeed
			end
			if isFinitePositive(snap.RebirthCoinMultiplier) then
				rebirthCoinMult *= snap.RebirthCoinMultiplier
			end
			if snap.GetPetTierMultiplier then
				tierMultFn = snap.GetPetTierMultiplier
			end
		end
	end

	return extraWalkSpeed, rebirthCoinMult, tierMultFn
end

local function computePetBonuses(
	profile: Types.PlayerProfile?,
	tierMultFn: ((instanceId: string) -> number)?
): (number, number, number)
	if not profile then
		return 0, 0, 0
	end

	local totalCoinBonus = 0
	local totalBossDps = 0
	local totalSpeed = 0

	for _, petInst in profile.OwnedPets do
		if petInst.Equipped then
			local def = PetsData.GetById(petInst.PetId)
			if def then
				local tierMult = 1
				if tierMultFn then
					local rawMult = tierMultFn(petInst.InstanceId)
					if isFinitePositive(rawMult) then
						tierMult = rawMult
					end
				end
				totalCoinBonus += def.CoinMultiplierBonus * tierMult
				totalBossDps += def.BossDpsBonus * tierMult
				totalSpeed += def.SpeedBonus * tierMult
			end
		end
	end

	return totalCoinBonus, totalBossDps, totalSpeed
end

local function getBuffMultipliers(player: Player): (number, number)
	local buffs = activeBuffs[player]
	if not buffs then
		return 1, 1
	end

	local speedMult = 1
	local jumpMult = 1
	for _, buff in buffs do
		speedMult *= buff.SpeedMultiplier
		jumpMult *= buff.JumpMultiplier
	end

	return speedMult, jumpMult
end

local StatService = {
	Order = 28,
}

function StatService.RegisterBonusProvider(provider: BonusProvider)
	table.insert(bonusProviders, provider)
end

function StatService.GetComputedStats(player: Player): ComputedStats
	local profile = PlayerDataService.GetProfile(player)
	local shoeId = if profile then profile.EquippedShoe else ShoesData.DefaultId
	local shoeDef = ShoesData.GetById(shoeId) or ShoesData.GetById(ShoesData.DefaultId)

	local shoeSpeed = if shoeDef then shoeDef.WalkSpeedBonus else 0
	local shoeJump = if shoeDef then shoeDef.JumpHeightBonus else 0
	local ability: Types.ShoeAbility = if shoeDef then shoeDef.Ability else "None"

	local extraWalkSpeed, rebirthCoinMult, tierMultFn = gatherBonuses(player)
	local petCoinBonus, petBossDps, petSpeed = computePetBonuses(profile, tierMultFn)
	local speedMult, jumpMult = getBuffMultipliers(player)

	local walkSpeed = math.clamp(
		(Config.BaseWalkSpeed + shoeSpeed + petSpeed + extraWalkSpeed) * speedMult,
		MIN_WALK_SPEED,
		MAX_WALK_SPEED
	)
	local jumpHeight =
		math.clamp((Config.BaseJumpHeight + shoeJump) * jumpMult, MIN_JUMP_HEIGHT, MAX_JUMP_HEIGHT)
	local coinMultiplier = (1 + petCoinBonus) * rebirthCoinMult

	return {
		WalkSpeed = walkSpeed,
		JumpHeight = jumpHeight,
		Ability = ability,
		CoinMultiplier = coinMultiplier,
		PetBossDps = petBossDps,
		PetSpeedBonus = petSpeed,
	}
end

local function syncDerivedAttributes(player: Player, stats: ComputedStats)
	player:SetAttribute("WalkSpeed", stats.WalkSpeed)
	player:SetAttribute("JumpHeight", stats.JumpHeight)
	player:SetAttribute("ShoeAbility", stats.Ability)
	player:SetAttribute("CoinMultiplier", stats.CoinMultiplier)
	player:SetAttribute("PetBossDps", stats.PetBossDps)
	player:SetAttribute("PetSpeedBonus", stats.PetSpeedBonus)
end

local function applyStatsToCharacter(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", 5)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	local stats = StatService.GetComputedStats(player)
	humanoid.UseJumpPower = Config.UseJumpPower
	humanoid.WalkSpeed = stats.WalkSpeed
	humanoid.JumpHeight = stats.JumpHeight
	syncDerivedAttributes(player, stats)
end

function StatService.ApplyPlayerStats(player: Player)
	if player.Parent ~= Players then
		return
	end

	local character = player.Character
	if character then
		applyStatsToCharacter(player, character)
	else
		local stats = StatService.GetComputedStats(player)
		syncDerivedAttributes(player, stats)
	end
end

function StatService.ApplyTempBuff(
	player: Player,
	buffKey: string,
	speedMultiplier: number,
	jumpMultiplier: number,
	durationSeconds: number
)
	if player.Parent ~= Players or buffKey == "" then
		return
	end
	if
		not isFinitePositive(speedMultiplier)
		or not isFinitePositive(jumpMultiplier)
		or not isFinitePositive(durationSeconds)
	then
		return
	end

	local buffs = activeBuffs[player]
	if not buffs then
		buffs = {}
		activeBuffs[player] = buffs
	end

	local existing = buffs[buffKey]
	local nextGeneration = if existing then existing.Generation + 1 else 1
	buffs[buffKey] = {
		SpeedMultiplier = speedMultiplier,
		JumpMultiplier = jumpMultiplier,
		Generation = nextGeneration,
	}

	StatService.ApplyPlayerStats(player)

	task.delay(durationSeconds, function()
		local currentBuffs = activeBuffs[player]
		if not currentBuffs then
			return
		end
		local current = currentBuffs[buffKey]
		if current and current.Generation == nextGeneration then
			currentBuffs[buffKey] = nil
			StatService.ApplyPlayerStats(player)
		end
	end)
end

function StatService.ClearTempBuff(player: Player, buffKey: string)
	local buffs = activeBuffs[player]
	if not buffs or not buffs[buffKey] then
		return
	end
	buffs[buffKey] = nil
	StatService.ApplyPlayerStats(player)
end

function StatService.Init() end

function StatService.Start() end

function StatService.OnPlayerAdded(player: Player)
	local existingConn = characterConnections[player]
	if existingConn then
		existingConn:Disconnect()
	end

	characterConnections[player] = player.CharacterAdded:Connect(function(character: Model)
		applyStatsToCharacter(player, character)
	end)

	StatService.ApplyPlayerStats(player)
end

function StatService.OnPlayerRemoving(player: Player)
	local conn = characterConnections[player]
	if conn then
		conn:Disconnect()
		characterConnections[player] = nil
	end
	activeBuffs[player] = nil
end

return table.freeze(StatService)
