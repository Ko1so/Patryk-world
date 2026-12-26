--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemotesFolder = Shared:WaitForChild("Remotes")
local Registry = require(RemotesFolder:WaitForChild("Registry") :: ModuleScript)

local DailyQuestService = require(script.Parent:WaitForChild("DailyQuestService") :: ModuleScript)
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService") :: ModuleScript)
local PlayerStateManager = require(script.Parent:WaitForChild("PlayerStateManager") :: ModuleScript)
local RateLimitGuard = require(script.Parent:WaitForChild("RateLimitGuard") :: ModuleScript)
local StatService = require(script.Parent:WaitForChild("StatService") :: ModuleScript)

local GRAPPLE_MAX_RANGE = 65
local GRAPPLE_FORWARD_DIST = 45
local GRAPPLE_COOLDOWN_SECONDS = 8.0
local SWAP_MAX_RANGE = 90
local SWAP_COOLDOWN_SECONDS = 12.0
local SWAP_HEIGHT_OFFSET = Vector3.new(0, 2, 0)

local globalConnections: { RBXScriptConnection } = {}
local specialVfxRemote: RemoteEvent? = nil

local function getCharacterRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function findNearestAheadRival(player: Player, maxRange: number): (Player?, BasePart?)
	local myRoot = getCharacterRoot(player)
	if not myRoot then
		return nil, nil
	end

	local myWorld = PlayerStateManager.GetWorldId(player)
	local myForward = myRoot.CFrame.LookVector
	local bestPlayer: Player? = nil
	local bestRoot: BasePart? = nil
	local bestDist = maxRange + 1

	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		if PlayerStateManager.GetState(other) ~= "Parkour" then
			continue
		end
		if PlayerStateManager.GetWorldId(other) ~= myWorld then
			continue
		end

		local otherRoot = getCharacterRoot(other)
		if not otherRoot then
			continue
		end

		local delta = otherRoot.Position - myRoot.Position
		local dist = delta.Magnitude
		if dist > 2 and dist <= maxRange then
			local dot = myForward:Dot(delta.Unit)
			if dot >= 0.25 and dist < bestDist then
				bestDist = dist
				bestPlayer = other
				bestRoot = otherRoot
			end
		end
	end

	return bestPlayer, bestRoot
end

local function handleGrappleHook(player: Player)
	if not RateLimitGuard.Allow(player, "Special_GrappleHook", GRAPPLE_COOLDOWN_SECONDS) then
		return
	end

	local root = getCharacterRoot(player)
	if not root then
		return
	end

	local rival, rivalRoot = findNearestAheadRival(player, GRAPPLE_MAX_RANGE)
	local startPos = root.Position
	local targetPos: Vector3
	local toUserId: number? = nil

	if rival and rivalRoot then
		targetPos = rivalRoot.Position + Vector3.new(0, 3, 0)
		toUserId = rival.UserId
		DailyQuestService.RecordPvpHit(player)
	else
		targetPos = startPos + root.CFrame.LookVector * GRAPPLE_FORWARD_DIST + Vector3.new(0, 6, 0)
	end

	local pullVector = targetPos - startPos
	local pullDir = if pullVector.Magnitude > 0.01 then pullVector.Unit else root.CFrame.LookVector
	local pullDest = startPos
		+ pullDir * math.min(pullVector.Magnitude * 0.65, 36)
		+ Vector3.new(0, 4, 0)

	PlayerStateManager.TeleportToCFrame(player, CFrame.lookAt(pullDest, pullDest + pullDir))
	StatService.ApplyTempBuff(player, "GrappleMomentum", 1.35, 1.1, 1.2)
	PlayerDataService.SendToast(player, "Info", "Koukku laukaistu!")

	if specialVfxRemote then
		specialVfxRemote:FireAllClients({
			Kind = "GrappleHook",
			FromUserId = player.UserId,
			ToUserId = toUserId,
			StartPos = startPos,
			EndPos = targetPos,
		})
	end
end

local function handlePositionSwap(player: Player)
	if not RateLimitGuard.Allow(player, "Special_PositionSwap", SWAP_COOLDOWN_SECONDS) then
		return
	end

	local myRoot = getCharacterRoot(player)
	if not myRoot then
		return
	end

	local rival, rivalRoot = findNearestAheadRival(player, SWAP_MAX_RANGE)
	if not rival or not rivalRoot then
		PlayerDataService.SendToast(player, "Info", "Ei kohdepelaajaa edellä paikanvaihtoon!")
		return
	end

	-- Respect target's active Shield
	if rival:GetAttribute("ShieldActive") == true then
		rival:SetAttribute("ShieldActive", false)
		PlayerDataService.SendToast(rival, "Info", "Suojakilpi esti paikanvaihdon!")
		PlayerDataService.SendToast(player, "Error", "Kohteen suojakilpi torjui paikanvaihdon!")
		return
	end

	local myCF = myRoot.CFrame
	local rivalCF = rivalRoot.CFrame

	PlayerStateManager.TeleportToCFrame(player, rivalCF + SWAP_HEIGHT_OFFSET)
	PlayerStateManager.TeleportToCFrame(rival, myCF + SWAP_HEIGHT_OFFSET)

	DailyQuestService.RecordPvpHit(player)
	PlayerDataService.SendToast(
		player,
		"Reward",
		string.format("Vaihdoit paikkaa pelaajan %s kanssa!", rival.DisplayName)
	)
	PlayerDataService.SendToast(
		rival,
		"Info",
		string.format("%s vaihtoi paikkaa kanssasi!", player.DisplayName)
	)

	if specialVfxRemote then
		specialVfxRemote:FireAllClients({
			Kind = "PositionSwap",
			FromUserId = player.UserId,
			ToUserId = rival.UserId,
			StartPos = myCF.Position,
			EndPos = rivalCF.Position,
		})
	end
end

local function onRequestSpecialGadget(player: Player, payload: unknown)
	if typeof(payload) ~= "table" then
		return
	end

	if PlayerStateManager.GetState(player) ~= "Parkour" then
		return
	end

	local gadgetId = (payload :: { [string]: unknown }).GadgetId
	if not RateLimitGuard.IsValidString(gadgetId, 32) then
		return
	end

	if gadgetId == "GrappleHook" then
		handleGrappleHook(player)
	elseif gadgetId == "PositionSwap" then
		handlePositionSwap(player)
	end
end

local PvpSpecialGadgetsService = {
	Order = 37,
}

function PvpSpecialGadgetsService.Init()
	specialVfxRemote = Registry.GetOrCreateEvent("SpecialGadgetVfx")
	local reqRemote = Registry.GetOrCreateEvent("RequestSpecialGadget")
	table.insert(globalConnections, reqRemote.OnServerEvent:Connect(onRequestSpecialGadget))
end

function PvpSpecialGadgetsService.Start() end

function PvpSpecialGadgetsService.OnPlayerAdded(_player: Player) end

function PvpSpecialGadgetsService.OnPlayerRemoving(_player: Player) end

function PvpSpecialGadgetsService.OnShutdown()
	for _, conn in globalConnections do
		conn:Disconnect()
	end
	table.clear(globalConnections)
end

return table.freeze(PvpSpecialGadgetsService)
