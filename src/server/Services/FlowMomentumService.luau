--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

local TICK_INTERVAL_SECONDS = 0.25
local FAST_MOVE_THRESHOLD = 18.0
local SLOW_MOVE_THRESHOLD = 8.0
local GAIN_PER_TICK = 0.08
local GENTLE_DECAY_PER_TICK = 0.04
local STOP_DECAY_PER_TICK = 0.14
local CHAIN_SURGE_AMOUNT = 0.25
local BUFF_DURATION_SECONDS = 0.85

local flowMomentum: { [Player]: number } = {}
local lastCoins: { [Player]: number } = {}
local lastCheckpoint: { [Player]: number } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local loopThread: thread? = nil
local shuttingDown = false

local function getCharacterRoot(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function applyFlowToPlayer(player: Player, value: number)
	local clamped = math.clamp(value, 0, 1)
	flowMomentum[player] = clamped

	local speedMult = 1 + clamped * (Config.FlowMaxMultiplier - 1)
	local jumpMult = 1 + clamped * (Config.FlowMaxJumpMultiplier - 1)

	player:SetAttribute("FlowMomentum", clamped)
	player:SetAttribute("FlowMultiplier", speedMult)

	if clamped > 0.02 then
		StatService.ApplyTempBuff(
			player,
			"FlowMomentum",
			speedMult,
			jumpMult,
			BUFF_DURATION_SECONDS
		)
	else
		StatService.ClearTempBuff(player, "FlowMomentum")
	end
end

local FlowMomentumService = {
	Order = 32,
}

function FlowMomentumService.AddSurge(player: Player, amount: number?)
	if player.Parent ~= Players then
		return
	end
	local state = PlayerStateManager.GetState(player)
	if state == "Lobby" then
		return
	end
	local current = flowMomentum[player] or 0
	applyFlowToPlayer(player, current + (amount or CHAIN_SURGE_AMOUNT))
end

function FlowMomentumService.GetMomentum(player: Player): number
	return flowMomentum[player] or 0
end

function FlowMomentumService.ResetMomentum(player: Player)
	if player.Parent ~= Players then
		return
	end
	applyFlowToPlayer(player, 0)
end

function FlowMomentumService.Init() end

function FlowMomentumService.Start()
	if loopThread then
		return
	end

	loopThread = task.spawn(function()
		while not shuttingDown do
			task.wait(TICK_INTERVAL_SECONDS)
			if shuttingDown then
				break
			end

			for _, player in Players:GetPlayers() do
				local state = PlayerStateManager.GetState(player)
				if state == "Lobby" then
					if (flowMomentum[player] or 0) > 0 then
						applyFlowToPlayer(player, 0)
					end
					continue
				end

				local root = getCharacterRoot(player)
				if not root then
					continue
				end

				local vel = root.AssemblyLinearVelocity
				local horizSpeed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
				local current = flowMomentum[player] or 0

				local nextVal = current
				if horizSpeed >= FAST_MOVE_THRESHOLD then
					nextVal = math.min(1, current + GAIN_PER_TICK)
				elseif horizSpeed >= SLOW_MOVE_THRESHOLD then
					nextVal = math.max(0, current - GENTLE_DECAY_PER_TICK)
				else
					nextVal = math.max(0, current - STOP_DECAY_PER_TICK)
				end

				if math.abs(nextVal - current) > 0.005 or nextVal > 0.02 then
					applyFlowToPlayer(player, nextVal)
				end
			end
		end
	end)
end

function FlowMomentumService.OnPlayerAdded(player: Player)
	flowMomentum[player] = 0
	player:SetAttribute("FlowMomentum", 0)
	player:SetAttribute("FlowMultiplier", 1)

	local initCoins = player:GetAttribute("Coins")
	lastCoins[player] = if typeof(initCoins) == "number" then initCoins else 0

	local initCp = player:GetAttribute("CheckpointIndex")
	lastCheckpoint[player] = if typeof(initCp) == "number" then initCp else 0

	local conns: { RBXScriptConnection } = {}

	table.insert(
		conns,
		player:GetAttributeChangedSignal("Coins"):Connect(function()
			local cur = player:GetAttribute("Coins")
			if typeof(cur) ~= "number" then
				return
			end
			local prev = lastCoins[player] or cur
			lastCoins[player] = cur
			if cur > prev then
				FlowMomentumService.AddSurge(player, CHAIN_SURGE_AMOUNT)
			end
		end)
	)

	table.insert(
		conns,
		player:GetAttributeChangedSignal("CheckpointIndex"):Connect(function()
			local cur = player:GetAttribute("CheckpointIndex")
			if typeof(cur) ~= "number" then
				return
			end
			local prev = lastCheckpoint[player] or cur
			lastCheckpoint[player] = cur
			if cur > prev then
				FlowMomentumService.AddSurge(player, CHAIN_SURGE_AMOUNT)
			end
		end)
	)

	table.insert(
		conns,
		player:GetAttributeChangedSignal("GameState"):Connect(function()
			if player:GetAttribute("GameState") == "Lobby" then
				applyFlowToPlayer(player, 0)
			end
		end)
	)

	playerConnections[player] = conns
end

function FlowMomentumService.OnPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	flowMomentum[player] = nil
	lastCoins[player] = nil
	lastCheckpoint[player] = nil
end

function FlowMomentumService.OnShutdown()
	shuttingDown = true
	if loopThread then
		task.cancel(loopThread)
		loopThread = nil
	end
	for player, conns in playerConnections do
		for _, conn in conns do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	table.clear(flowMomentum)
end

return table.freeze(FlowMomentumService)
