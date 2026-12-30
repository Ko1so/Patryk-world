--!strict
-- M11-07c / M19-05: the three lobby leaderboards and the statues of the three richest (Order = 21).
-- Each board mixes the stored top list with the live values of the players on this server, so the
-- boards are fresh every RENDER_SECONDS while the data stores are only used every SYNC_SECONDS.
-- The board parts and the podium come from LobbyPlazaUpgradeService; this service fills the rows and
-- reads nothing but the podium steps, wherever they stand.
--
-- Requests per minute, 8 players: 2 sorted reads (limit 5 + 2 * 8 = 21, LeaderboardService uses 3)
-- and at most 16 writes (limit 30 + 5 * 8 = 70). Alone: 2 of 7 and 2 of 35.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local LobbyLayoutConfig = require(ConfigFolder:WaitForChild("LobbyLayoutConfig") :: ModuleScript)
local PetMutationConfig = require(ConfigFolder:WaitForChild("PetMutationConfig") :: ModuleScript)

local AvatarStatue = require(script.Parent:WaitForChild("AvatarStatue") :: ModuleScript)
local MonetizationProfileService =
	require(script.Parent:WaitForChild("MonetizationProfileService") :: ModuleScript)

type LeaderEntry = {
	UserId: number,
	Name: string,
	Value: number,
}

type Departed = { Value: number, Until: number }

type Board = {
	PartName: string,
	StoreName: string,
	Read: (player: Player) -> number?,
	Format: (value: number) -> string,
	Store: OrderedDataStore?,
	-- userId -> value: the stored top list, this server's last writes, and players who just left
	Stored: { [number]: number },
	Written: { [number]: number },
	Departed: { [number]: Departed },
}

type Statue = {
	Rank: number,
	Model: Model?,
	Top: CFrame?,
	Loading: boolean,
	RetryAt: number,
}

type RowStyle = { Text: Color3, Back: Color3 }

local FIRST_RENDER_SECONDS = 2.5
local RENDER_SECONDS = 15
local SYNC_SECONDS = 90
local ROW_COUNT = 8
-- More than the rows need, so a player on this server can drop out and the next one is known
local STORED_ENTRIES = 16
local NAME_LIFETIME_SECONDS = 3600
local DEPARTED_SECONDS = 2 * SYNC_SECONDS
local STATUE_RETRY_SECONDS = 60
local SHUTDOWN_WAIT_SECONDS = 4
-- Ordered data stores hold 64-bit integers (up to 9.22e18)
local MAX_STORED_VALUE = 9e18

local FONT = Enum.Font.GothamBlack
local INK = Color3.fromRGB(12, 14, 26)
local WHITE = Color3.fromRGB(240, 245, 255)
local DIM = Color3.fromRGB(112, 124, 150)
local LIVE_GREEN = Color3.fromRGB(100, 255, 82)
local RANK_STYLES: { RowStyle } = {
	{ Text = Color3.fromRGB(255, 214, 70), Back = Color3.fromRGB(92, 70, 14) },
	{ Text = Color3.fromRGB(214, 228, 246), Back = Color3.fromRGB(62, 72, 90) },
	{ Text = Color3.fromRGB(255, 166, 96), Back = Color3.fromRGB(84, 48, 24) },
}
local PLAIN_STYLE: RowStyle = { Text = WHITE, Back = Color3.fromRGB(28, 34, 48) }

-- Studs. The plate of #1 hangs above the statue, the plates of #2 and #3 reach outwards beside it.
local PLATE_HEIGHT = 5.4
local PLATE_THICKNESS = 0.5
local PLATE_BEHIND = 2.2
local CENTER_PLATE = table.freeze({ Width = 14.4, Lift = 10.8 })
local SIDE_PLATE = table.freeze({ Width = 13, Lift = 9.6, InnerEdge = 7.6, PoleX = 2.4 })

local nameCache: { [number]: { Name: string, ExpiresAt: number } } = {}
local statues: { [number]: Statue } = {}
local plates: { [number]: Model } = {}
local running = false
local storesBlocked = false
local pendingWrites = 0
local renderRequested = false

local function formatAltitude(value: number): string
	if value >= 1e7 then
		return PetMutationConfig.FormatNumber(value / 1000) .. " Km"
	elseif value >= 1e4 then
		return string.format("%.1f Km", value / 1000)
	end
	return string.format("%d m", value)
end

local function readProfile(
	field: "Cash" | "BestAltitude" | "LifetimeRobuxSpent"
): (Player) -> number?
	return function(player: Player): number?
		-- Nil while loading and after a failed load, so a default profile never overwrites a score
		local profile = MonetizationProfileService.Get(player)
		if not profile then
			return nil
		end
		local value = if field == "Cash"
			then profile.Cash
			elseif field == "BestAltitude" then profile.BestAltitude
			else profile.LifetimeRobuxSpent or 0
		if value ~= value then
			return nil
		end
		return math.clamp(math.floor(math.min(value, MAX_STORED_VALUE)), 0, MAX_STORED_VALUE)
	end
end

local function newBoard(
	partName: string,
	storeName: string,
	read: (Player) -> number?,
	format: (number) -> string
): Board
	return {
		PartName = partName,
		StoreName = storeName,
		Read = read,
		Format = format,
		Store = nil,
		Stored = {},
		Written = {},
		Departed = {},
	}
end

local RICHEST = newBoard(
	"Board_TopRichest",
	"Pupu_LB_Richest_v1",
	readProfile("Cash"),
	PetMutationConfig.FormatCash
)
local BOARDS: { Board } = {
	RICHEST,
	newBoard(
		"Board_TopAltitude",
		"Pupu_LB_Altitude_v1",
		readProfile("BestAltitude"),
		formatAltitude
	),
	newBoard(
		"Board_TopSupporters",
		"Pupu_LB_Supporters_v1",
		readProfile("LifetimeRobuxSpent"),
		function(value: number): string
			return "R$ " .. PetMutationConfig.FormatNumber(value)
		end
	),
}

local LobbyLeaderboardService = {
	Order = 21,
}

---------------------------------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------------------------------
local function noteStoreError(board: Board, action: string, err: unknown)
	local message = tostring(err)
	local lower = string.lower(message)
	if
		RunService:IsStudio()
		or string.find(lower, "studio access", 1, true)
		or string.find(lower, "studioaccesstoapisnotallowed", 1, true)
	then
		storesBlocked = true
		return
	end
	warn(string.format("[LobbyLeaderboardService] %s %s: %s", board.PartName, action, message))
end

-- Yields. Skips values the store already has.
local function write(board: Board, userId: number, value: number)
	local store = board.Store
	local known = board.Written[userId] or board.Stored[userId]
	if not store or storesBlocked or value == (known or 0) then
		return
	end
	pendingWrites += 1
	local ok, err = pcall(function()
		store:SetAsync("u_" .. tostring(userId), value)
	end)
	pendingWrites -= 1
	if not ok then
		noteStoreError(board, "write failed", err)
	elseif Players:GetPlayerByUserId(userId) then
		board.Written[userId] = value
	end
end

local function fetch(board: Board)
	local store = board.Store
	if not store or storesBlocked then
		return
	end
	local ok, result = pcall(function()
		return store:GetSortedAsync(false, STORED_ENTRIES):GetCurrentPage()
	end)
	if not ok then
		noteStoreError(board, "read failed", result)
		return
	end
	local stored: { [number]: number } = {}
	for _, row in result :: { { key: string, value: number } } do
		local userId = tonumber(string.match(row.key, "^u_(%d+)$"))
		if userId then
			stored[userId] = row.value
		end
	end
	board.Stored = stored
end

local function syncBoard(board: Board)
	for _, player in Players:GetPlayers() do
		local value = board.Read(player)
		if value then
			write(board, player.UserId, value)
		end
	end
	fetch(board)
end

local function resolveNames(userIds: { number })
	local now = os.clock()
	local missing: { number } = {}
	for _, userId in userIds do
		local player = Players:GetPlayerByUserId(userId)
		local cached = nameCache[userId]
		if player then
			nameCache[userId] =
				{ Name = player.DisplayName, ExpiresAt = now + NAME_LIFETIME_SECONDS }
		elseif (not cached or cached.ExpiresAt <= now) and not table.find(missing, userId) then
			table.insert(missing, userId)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok then
		for _, info in infos :: { { Id: number, DisplayName: string } } do
			nameCache[info.Id] =
				{ Name = info.DisplayName, ExpiresAt = now + NAME_LIFETIME_SECONDS }
		end
	end
end

local function rankBoard(board: Board): { LeaderEntry }
	local values = table.clone(board.Stored)
	local now = os.clock()
	for userId, departed in board.Departed do
		if departed.Until > now then
			values[userId] = departed.Value
		else
			board.Departed[userId] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local value = board.Read(player)
		if value then
			values[player.UserId] = value
		end
	end

	local entries: { LeaderEntry } = {}
	for userId, value in values do
		if value > 0 then
			table.insert(entries, { UserId = userId, Name = "", Value = value })
		end
	end
	table.sort(entries, function(a: LeaderEntry, b: LeaderEntry): boolean
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.UserId < b.UserId
	end)
	return table.move(entries, 1, math.min(#entries, ROW_COUNT), 1, {})
end

---------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------
local function addText(
	parent: Instance,
	name: string,
	left: number,
	width: number,
	align: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.fromScale(left, 0.5)
	label.Size = UDim2.fromScale(width, 0.7)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextScaled = true
	label.TextXAlignment = align
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 2
	outline.Parent = label
	label.Parent = parent
	return label
end

local function buildRowContent(row: TextLabel): Frame
	row.Text = ""
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1

	addText(content, "Rank", 0.015, 0.085, Enum.TextXAlignment.Center)
	addText(content, "PlayerName", 0.2, 0.47, Enum.TextXAlignment.Left)
	addText(content, "Value", 0.685, 0.295, Enum.TextXAlignment.Right)

	local headshot = Instance.new("ImageLabel")
	headshot.Name = "Headshot"
	headshot.AnchorPoint = Vector2.new(0, 0.5)
	headshot.Position = UDim2.fromScale(0.115, 0.5)
	headshot.Size = UDim2.fromScale(0.9, 0.9)
	headshot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	headshot.BackgroundColor3 = INK
	headshot.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = headshot
	local dot = Instance.new("Frame")
	dot.Name = "HereNow"
	dot.AnchorPoint = Vector2.new(1, 1)
	dot.Position = UDim2.fromScale(1.05, 1.02)
	dot.Size = UDim2.fromScale(0.36, 0.36)
	dot.BackgroundColor3 = LIVE_GREEN
	dot.BorderSizePixel = 0
	round:Clone().Parent = dot
	local dotOutline = Instance.new("UIStroke")
	dotOutline.Color = INK
	dotOutline.Thickness = 2
	dotOutline.Parent = dot
	dot.Parent = headshot
	headshot.Parent = content

	local hereNow = Instance.new("UIStroke")
	hereNow.Name = "HereNowBorder"
	hereNow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hereNow.Color = LIVE_GREEN
	hereNow.Thickness = 2
	hereNow.Parent = content

	content.Parent = row
	return content
end

local function fillRow(row: TextLabel, rank: number, entry: LeaderEntry?, valueText: string)
	local content = row:FindFirstChild("Content") or buildRowContent(row)
	local rankLabel = content:FindFirstChild("Rank") :: TextLabel
	local nameLabel = content:FindFirstChild("PlayerName") :: TextLabel
	local valueLabel = content:FindFirstChild("Value") :: TextLabel
	local headshot = content:FindFirstChild("Headshot") :: ImageLabel
	local border = content:FindFirstChild("HereNowBorder") :: UIStroke
	local style = RANK_STYLES[rank] or PLAIN_STYLE
	local isHere = entry ~= nil and Players:GetPlayerByUserId(entry.UserId) ~= nil

	row.BackgroundColor3 = if entry then style.Back else PLAIN_STYLE.Back
	rankLabel.Text = "#" .. tostring(rank)
	rankLabel.TextColor3 = if entry then style.Text else DIM
	nameLabel.Text = if entry then entry.Name else "This spot is free!"
	nameLabel.TextColor3 = if entry then WHITE else DIM
	valueLabel.Text = valueText
	valueLabel.TextColor3 = style.Text
	headshot.Visible = entry ~= nil
	headshot.Image = if entry
		then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", entry.UserId)
		else ""
	border.Enabled = isHere
	local dot = headshot:FindFirstChild("HereNow") :: Frame
	dot.Visible = isHere
end

local function renderBoard(folder: Instance, board: Board, entries: { LeaderEntry })
	local part = folder:FindFirstChild(board.PartName)
	local surface = if part then part:FindFirstChild("BoardSurface") else nil
	local back = if surface then surface:FindFirstChild("Bg") else nil
	local rows = if back then back:FindFirstChild("Rows") else nil
	if not rows then
		return
	end
	for rank = 1, ROW_COUNT do
		local row = rows:FindFirstChild("Row_" .. tostring(rank))
		if row and row:IsA("TextLabel") then
			local entry = entries[rank]
			fillRow(row, rank, entry, if entry then board.Format(entry.Value) else "")
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Podium
---------------------------------------------------------------------------------------------------
local function findStep(podium: Instance, rank: number): BasePart?
	local step = podium:FindFirstChild("PodiumStep_" .. tostring(rank))
	return if step and step:IsA("BasePart") then step else nil
end

local function getTop(step: BasePart): CFrame
	return step.CFrame * CFrame.new(0, step.Size.Y / 2, 0)
end

local function addPlatePart(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function addPlateLine(
	parent: Instance,
	name: string,
	y: number,
	height: number,
	color: Color3
)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromScale(0.03, y)
	label.Size = UDim2.fromScale(0.94, height)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = color
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 5
	outline.Parent = label
	label.Parent = parent
end

local function buildPlate(rank: number): Model
	local style = RANK_STYLES[rank]
	local shape = if rank == 1 then CENTER_PLATE else SIDE_PLATE
	local plate = Instance.new("Model")
	plate.Name = "ChampionPlate_" .. tostring(rank)
	addPlatePart(plate, "Pole", Vector3.new(0.6, shape.Lift, 0.6), INK)
	addPlatePart(
		plate,
		"Frame",
		Vector3.new(shape.Width, PLATE_HEIGHT, PLATE_THICKNESS),
		style.Text
	)
	local face = addPlatePart(
		plate,
		"Face",
		Vector3.new(shape.Width - 0.6, PLATE_HEIGHT - 0.6, PLATE_THICKNESS),
		INK
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PlateSurface"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	addPlateLine(gui, "PlayerName", 0.05, 0.44, WHITE)
	addPlateLine(gui, "Value", 0.5, 0.46, style.Text)
	gui.Parent = face
	return plate
end

local function placePlate(plate: Model, rank: number, podium: Instance, step: BasePart)
	local first = findStep(podium, 1)
	local side = if first and rank > 1 then first.CFrame:PointToObjectSpace(step.Position).X else 0
	local shape = if rank == 1 then CENTER_PLATE else SIDE_PLATE
	local plateX = if rank == 1
		then 0
		else math.sign(side) * (SIDE_PLATE.InnerEdge + SIDE_PLATE.Width / 2 - math.abs(side))
	local poleX = if rank == 1 then 0 else math.sign(side) * SIDE_PLATE.PoleX
	local top = getTop(step)
	local middle = top * CFrame.new(plateX, shape.Lift + PLATE_HEIGHT / 2, PLATE_BEHIND)
	local pole = plate:FindFirstChild("Pole") :: BasePart
	local frame = plate:FindFirstChild("Frame") :: BasePart
	local face = plate:FindFirstChild("Face") :: BasePart
	pole.CFrame = top * CFrame.new(poleX, shape.Lift / 2, PLATE_BEHIND)
	frame.CFrame = middle
	face.CFrame = middle * CFrame.new(0, 0, -0.12)
end

local function renderPlate(podium: Instance, rank: number, entry: LeaderEntry?)
	local step = findStep(podium, rank)
	local plate: Model? = plates[rank]
	if plate and (not entry or not step or plate.Parent ~= podium) then
		plate:Destroy()
		plates[rank] = nil
		plate = nil
	end
	if not entry or not step then
		return
	end
	local shown = plate or buildPlate(rank)
	placePlate(shown, rank, podium, step)
	local nameLabel = shown:FindFirstChild("PlayerName", true) :: TextLabel
	local valueLabel = shown:FindFirstChild("Value", true) :: TextLabel
	nameLabel.Text = string.format("#%d %s", rank, entry.Name)
	valueLabel.Text = RICHEST.Format(entry.Value)
	shown.Parent = podium
	plates[rank] = shown
end

local function placeStatue(statue: Statue, podium: Instance)
	local model = statue.Model
	local step = findStep(podium, statue.Rank)
	if not model or not step then
		return
	end
	local top = getTop(step)
	if statue.Top ~= top then
		AvatarStatue.StandOn(model, top, LobbyLayoutConfig.StatueScale)
		statue.Top = top
	end
	model.Name = "ChampionStatue_" .. tostring(statue.Rank)
	model.Parent = podium
end

local function loadStatue(userId: number, statue: Statue, podium: Instance)
	statue.Loading = true
	task.spawn(function()
		local model = AvatarStatue.Create(userId)
		statue.Loading = false
		if not model then
			statue.RetryAt = os.clock() + STATUE_RETRY_SECONDS
		elseif statues[userId] ~= statue or not podium.Parent then
			model:Destroy()
		else
			statue.Model = model
			placeStatue(statue, podium)
		end
	end)
end

-- Statues belong to people, not to steps: when two champions swap places, the models move.
local function renderStatues(podium: Instance, entries: { LeaderEntry })
	local rankOf: { [number]: number } = {}
	for rank = 1, math.min(3, #entries) do
		rankOf[entries[rank].UserId] = rank
	end
	for userId, statue in statues do
		local model = statue.Model
		if not rankOf[userId] or (model and model.Parent ~= podium) then
			if model then
				model:Destroy()
			end
			statues[userId] = nil
		end
	end
	for userId, rank in rankOf do
		local statue: Statue = statues[userId]
			or { Rank = rank, Model = nil, Top = nil, Loading = false, RetryAt = 0 }
		statues[userId] = statue
		statue.Rank = rank
		if statue.Model then
			placeStatue(statue, podium)
		elseif not statue.Loading and os.clock() >= statue.RetryAt then
			loadStatue(userId, statue, podium)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------------------------------
local function findBoardFolder(): Instance?
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local plaza = if lobby then lobby:FindFirstChild("M11_ConversionPlaza") else nil
	return if plaza then plaza:FindFirstChild("LobbyLeaderboards") else nil
end

local function render()
	local ranked: { [Board]: { LeaderEntry } } = {}
	local userIds: { number } = {}
	for _, board in BOARDS do
		local entries = rankBoard(board)
		ranked[board] = entries
		for _, entry in entries do
			table.insert(userIds, entry.UserId)
		end
	end
	resolveNames(userIds)

	local folder = findBoardFolder()
	if not running or not folder then
		return
	end
	for _, board in BOARDS do
		for _, entry in ranked[board] do
			local cached = nameCache[entry.UserId]
			entry.Name = if cached then cached.Name else "Player"
		end
		renderBoard(folder, board, ranked[board])
	end
	local podium = folder:FindFirstChild("ChampionPodium")
	if podium then
		local richest = ranked[RICHEST]
		for rank = 1, 3 do
			renderPlate(podium, rank, richest[rank])
		end
		renderStatues(podium, richest)
	end
end

function LobbyLeaderboardService.Init()
	for _, board in BOARDS do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(board.StoreName)
		end)
		if ok then
			board.Store = store
		else
			noteStoreError(board, "unavailable", store)
		end
	end
end

function LobbyLeaderboardService.Start()
	if running then
		return
	end
	running = true
	for _, board in BOARDS do
		task.spawn(function()
			while running do
				syncBoard(board)
				task.wait(SYNC_SECONDS)
			end
		end)
	end
	task.spawn(function()
		task.wait(FIRST_RENDER_SECONDS)
		while running do
			renderRequested = false
			render()
			local nextRender = os.clock() + RENDER_SECONDS
			while running and not renderRequested and os.clock() < nextRender do
				task.wait(0.5)
			end
		end
	end)
end

-- The profile was loaded by the services before this one
function LobbyLeaderboardService.OnPlayerAdded(_player: Player)
	renderRequested = true
end

function LobbyLeaderboardService.OnPlayerRemoving(player: Player)
	local userId = player.UserId
	for _, board in BOARDS do
		local value = board.Read(player)
		if value then
			-- Keeps the player on the board until the store returns the value written here
			board.Departed[userId] = { Value = value, Until = os.clock() + DEPARTED_SECONDS }
			task.spawn(write, board, userId, value)
		end
		board.Written[userId] = nil
	end
	renderRequested = true
end

function LobbyLeaderboardService.OnShutdown()
	running = false
	for _, board in BOARDS do
		for _, player in Players:GetPlayers() do
			local value = board.Read(player)
			if value then
				task.spawn(write, board, player.UserId, value)
			end
		end
	end
	local deadline = os.clock() + SHUTDOWN_WAIT_SECONDS
	while pendingWrites > 0 and os.clock() < deadline do
		task.wait()
	end
end

return table.freeze(LobbyLeaderboardService)
