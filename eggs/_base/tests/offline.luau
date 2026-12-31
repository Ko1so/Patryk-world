--!strict
-- Runs client_recorder.luau and server_bugs.luau outside Studio (Lune). The real services run against small stand-ins
-- for the Roblox objects they touch. Start it with offline.sh. A pass here is not a playtest.
-- Arguments: <src folder> <tests folder> [ids of the checks to run, separated by commas]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox: any = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local SRC, TESTS, ONLY = process.args[1], process.args[2], process.args[3]
local SERVICES = {
	"GameEventBus",
	"PolicyGateService",
	"GamepassService",
	"MonetizationProfileService",
	"PlotAndEconomyService",
	"RewardGrantService",
	"DevProductService",
	"PetFuseService",
	"HotStreakService",
	"ExtractionService",
	"FTUEService",
}
-- Only loaded by the check that needs them
local EXTRA_SERVICES = { "DailyWheelService", "RateLimitGuard", "SeasonPassService" }
local USER_ID = 4242

local realTypeof = typeof
-- The stand-ins are untyped: they replace Roblox classes and are checked by running them
local read: any = rawget

-- ---------------------------------------------------------------- signals and instances

local Signal: any = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ Handlers = {} }, Signal)
end
function Signal:Connect(handler)
	local connection: any = { IsConnection = true, Connected = true }
	function connection.Disconnect()
		connection.Connected = false
		self.Handlers[connection] = nil
	end
	self.Handlers[connection] = handler
	return connection
end
function Signal:Once(handler)
	local connection: any
	connection = self:Connect(function(...)
		connection.Disconnect()
		handler(...)
	end)
	return connection
end
function Signal:Fire(...)
	for _, handler in table.clone(self.Handlers) do
		task.spawn(handler, ...)
	end
end

local BASE_CLASSES: any = {
	Part = { "BasePart", "PVInstance" },
	MeshPart = { "BasePart", "PVInstance" },
	WedgePart = { "BasePart", "PVInstance" },
	Model = { "PVInstance" },
	TextLabel = { "GuiObject" },
	Frame = { "GuiObject" },
}
local SIGNALS: any = {}
for _, name in
	{
		"OnServerEvent",
		"OnClientEvent",
		"Triggered",
		"Touched",
		"CharacterAdded",
		"CharacterRemoving",
		"PlayerAdded",
		"PlayerRemoving",
		"Heartbeat",
		"RenderStepped",
		"PromptGamePassPurchaseFinished",
		"PromptProductPurchaseFinished",
		"Changed",
		"Destroying",
		"AncestryChanged",
	}
do
	SIGNALS[name] = true
end

local tagged: any = {}
local game: any = nil
local Methods: any = {}
local Mock: any = {}

local function newInstance(className: string, parent: any?, name: string?): any
	local self: any = setmetatable({}, Mock)
	rawset(self, "_", {
		Class = className,
		Children = {},
		Attributes = {},
		Signals = {},
		Props = { Name = name or className },
	})
	if roblox and (className == "Part" or className == "MeshPart" or className == "WedgePart") then
		self.CFrame = roblox.CFrame.new()
		self.Size = roblox.Vector3.new(4, 1.2, 2)
		self.Color = roblox.Color3.new(0.6, 0.6, 0.6)
		self.Transparency = 0
	end
	if parent then
		self.Parent = parent
	end
	return self
end

Mock.__index = function(self, key)
	local state = read(self, "_")
	if Methods[key] then
		return Methods[key]
	elseif key == "ClassName" then
		return state.Class
	elseif key == "Position" and state.Props.CFrame then
		return state.Props.CFrame.Position
	elseif SIGNALS[key] then
		state.Signals[key] = state.Signals[key] or Signal.new()
		return state.Signals[key]
	end
	local value = state.Props[key]
	if value ~= nil then
		return value
	end
	return Methods.FindFirstChild(self, key)
end
Mock.__newindex = function(self, key, value)
	local state = read(self, "_")
	if key == "Parent" then
		local old = state.Props.Parent
		if old then
			local list = read(old, "_").Children
			local index = table.find(list, self)
			if index then
				table.remove(list, index)
			end
		end
		if value then
			table.insert(read(value, "_").Children, self)
		end
	elseif key == "Position" and state.Props.CFrame then
		state.Props.CFrame = roblox.CFrame.new(value)
		return
	end
	state.Props[key] = value
end
Mock.__tostring = function(self)
	return self.Name
end

function Methods:GetChildren()
	return table.clone(read(self, "_").Children)
end
function Methods:GetDescendants()
	local list = {}
	for _, child in read(self, "_").Children do
		table.insert(list, child)
		for _, inner in child:GetDescendants() do
			table.insert(list, inner)
		end
	end
	return list
end
function Methods:FindFirstChild(name, recursive)
	for _, child in read(self, "_").Children do
		if child.Name == name then
			return child
		end
	end
	if recursive then
		for _, child in self:GetDescendants() do
			if child.Name == name then
				return child
			end
		end
	end
	return nil
end
function Methods:WaitForChild(name)
	return Methods.FindFirstChild(self, name) or error(`WaitForChild: {self.Name} has no {name}`, 2)
end
function Methods:FindFirstChildOfClass(class)
	for _, child in read(self, "_").Children do
		if child.ClassName == class then
			return child
		end
	end
	return nil
end
function Methods:FindFirstChildWhichIsA(class, recursive)
	local list: { any } = if recursive then self:GetDescendants() else self:GetChildren()
	for _, child in list do
		if child:IsA(class) then
			return child
		end
	end
	return nil
end
function Methods:IsA(class)
	local own = read(self, "_").Class
	return own == class or class == "Instance" or table.find(BASE_CLASSES[own] or {}, class) ~= nil
end
function Methods:IsDescendantOf(other)
	local parent = self.Parent
	while parent do
		if parent == other then
			return true
		end
		parent = parent.Parent
	end
	return false
end
function Methods:GetAttribute(name)
	return read(self, "_").Attributes[name]
end
function Methods:GetAttributes()
	return table.clone(read(self, "_").Attributes)
end
function Methods:SetAttribute(name: string, value: any)
	local state = read(self, "_")
	state.Attributes[name] = value
	local signal = state.Signals["@" .. name]
	if signal then
		signal:Fire()
	end
end
function Methods:GetAttributeChangedSignal(name: string)
	local state = read(self, "_")
	state.Signals["@" .. name] = state.Signals["@" .. name] or Signal.new()
	return state.Signals["@" .. name]
end
function Methods:GetPropertyChangedSignal(name: string)
	return self:GetAttributeChangedSignal("#" .. name)
end
function Methods:Destroy()
	self.Parent = nil
end
function Methods:Clone()
	local copy = newInstance(self.ClassName)
	for key, value in read(self, "_").Props do
		if key ~= "Parent" then
			copy[key] = value
		end
	end
	for _, child in self:GetChildren() do
		child:Clone().Parent = copy
	end
	return copy
end
function Methods:AddTag(tag)
	tagged[tag] = tagged[tag] or {}
	table.insert(tagged[tag], self)
end
function Methods:PivotTo(cframe)
	for _, part in self:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = cframe
		end
	end
	self.PivotFrame = cframe
end
function Methods:GetPivot()
	local primary = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
	return self.PivotFrame or (primary and primary.CFrame) or roblox.CFrame.new()
end
function Methods:FireAllClients(...)
	self.OnClientEvent:Fire(...)
end
function Methods:FireClient(_player, payload)
	self.OnClientEvent:Fire(payload)
end
function Methods:FireServer(...)
	self.OnServerEvent:Fire(Methods.FindFirstChild(game, "Players"):GetPlayers()[1], ...)
end
function Methods:InvokeClient(_player, ...)
	return (self.OnClientInvoke or error("no OnClientInvoke"))(...)
end

-- ---------------------------------------------------------------- the game

game = newInstance("DataModel", nil, "game")
local function service(name)
	return Methods.FindFirstChild(game, name) or newInstance(name, game)
end
function Methods:GetService(name)
	return service(name)
end

local stores: any = {}
local function never(_kind: string, _key: string): boolean
	return false
end
local storeFails = never -- ("Read" or "Write", key)
local writeSeconds = 0
service("DataStoreService").GetDataStore = function(_, name)
	stores[name] = stores[name] or {}
	local store = stores[name]
	return {
		GetAsync = function(_, key)
			if storeFails("Read", key) then
				error("the mocked DataStore is down")
			end
			return if store[key] then serde.decode("json", store[key]) else nil
		end,
		SetAsync = function(_, key, value)
			store[key] = serde.encode("json", value)
		end,
		UpdateAsync = function(_, key, transform)
			if writeSeconds > 0 then
				task.wait(writeSeconds)
			end
			if storeFails("Write", key) then
				error("the mocked DataStore is down")
			elseif string.find(key, "^ftue_") then
				return nil -- not kept, so that S22 can start the tutorial again
			end
			local new = transform(if store[key] then serde.decode("json", store[key]) else nil)
			if new ~= nil then
				store[key] = serde.encode("json", new)
			end
			return new
		end,
	}
end

local runService = service("RunService")
runService.IsServer = function()
	return true
end
runService.IsClient = function()
	return false
end
runService.IsStudio = function()
	return true
end
service("HttpService").GenerateGUID = function()
	return "guid" .. math.random(1, 1e9)
end
service("HttpService").JSONEncode = function(_, value)
	return serde.encode("json", value)
end
service("PolicyService").GetPolicyInfoForPlayerAsync = function()
	return { ArePaidRandomItemsRestricted = false }
end
service("MarketplaceService").UserOwnsGamePassAsync = function()
	return false
end
local collection = service("CollectionService")
collection.GetTagged = function(_, tag)
	return table.clone(tagged[tag] or {})
end
local neverFires = Signal.new()
collection.GetInstanceAddedSignal = function()
	return neverFires
end
collection.GetInstanceRemovedSignal = function()
	return neverFires
end

local players = service("Players")
local joined: any = {}
players.GetPlayers = function()
	return table.clone(joined)
end
players.GetPlayerByUserId = function(_, userId)
	for _, player in joined do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end
players.GetPlayerFromCharacter = function(_, character)
	for _, player in joined do
		if player.Character == character then
			return player
		end
	end
	return nil
end

local workspace = service("Workspace")
workspace.GetServerTimeNow = function()
	return os.time()
end
local world = newInstance("Folder", workspace, "World")
local lobby = newInstance("Folder", world, "Lobby")
local plots = newInstance("Folder", lobby, "Plots")
for index = 1, 2 do
	local plot = newInstance("Model", plots, "Plot_" .. index)
	newInstance("Part", plot, "SpawnPad").CFrame = roblox.CFrame.new(index * 100, 0, 0)
	for slot = 1, 3 do
		local model = newInstance("Model", plot, "EggIncubator_" .. slot)
		newInstance("Part", model, "Pedestal").CFrame =
			roblox.CFrame.new(index * 100 + slot * 10, 0, 40)
		local anchor = newInstance("Part", model, "EggAnchor")
		anchor.CFrame = roblox.CFrame.new(index * 100 + slot * 10, 0, 40)
		local card = newInstance("Frame", newInstance("BillboardGui", anchor, "TimerGui"), "Card")
		newInstance("TextLabel", card, "TitleLabel")
		newInstance("TextLabel", card, "SubLabel")
	end
end
local portal = newInstance("Part", world, "Portal3")
portal.CFrame = roblox.CFrame.new(0, 0, -1800)
local portalAttributes: { [string]: any } = {
	PortalTier = 3,
	QualityMultiplier = 2.25,
	RarityBoost = 0,
	TierPrefix = "Golden ",
	TierLabel = "GOLD GATE",
}
for name, value in portalAttributes do
	portal:SetAttribute(name, value)
end
portal:AddTag("ExtractionPortal")

-- ---------------------------------------------------------------- scripts

local function addScripts(folder: string, parent: any, only: { string }?)
	for _, entry in fs.readDir(folder) do
		local path = folder .. "/" .. entry
		if fs.isDir(path) then
			local isModule = fs.isFile(path .. "/init.luau")
			local node = newInstance(if isModule then "ModuleScript" else "Folder", parent, entry)
			if isModule then
				node.Path = path .. "/init.luau"
			end
			addScripts(path, node)
		else
			local name = string.match(entry, "^([%w_]+)%.luau$")
			if name and name ~= "init" and (not only or table.find(only, name)) then
				newInstance("ModuleScript", parent, name).Path = path
			end
		end
	end
end

local shared = newInstance("Folder", service("ReplicatedStorage"), "Shared")
addScripts(SRC .. "/shared", shared)
local server = newInstance("Folder", service("ServerScriptService"), "Server")
local servicesFolder = newInstance("Folder", server, "Services")
addScripts(SRC .. "/server/Services", servicesFolder, SERVICES)
addScripts(SRC .. "/server/Services", servicesFolder, EXTRA_SERVICES)

local RandomClass: any = {}
RandomClass.__index = RandomClass
function RandomClass.NextNumber(_: any, low: number?, high: number?): number
	return (low or 0) + math.random() * ((high or 1) - (low or 0))
end
function RandomClass.NextInteger(_, low, high)
	return math.random(low, high)
end

local function mockTypeof(value)
	if realTypeof(value) == "table" then
		if (getmetatable :: any)(value) == Mock then
			return "Instance"
		elseif read(value, "IsConnection") then
			return "RBXScriptConnection"
		end
	end
	return realTypeof(value)
end

local loaded: any = {}
local environment: any = {}

local function runScript(path: string, scriptInstance: any?, patch: ((string) -> string)?): any
	local env = table.clone(environment)
	env.script = scriptInstance
	local source = fs.readFile(path)
	if patch then
		source = patch(source)
	end
	return luau.load(source, { debugName = path, environment = env })()
end

local function requireModule(module: any): any
	if loaded[module] == nil then
		loaded[module] = if module.Stub then module.Stub else runScript(module.Path, module)
	end
	return loaded[module]
end

-- Checks can stop the calendar and jump ahead on the clock
local frozenTime: number? = nil
local clockSkip = 0
environment.os = setmetatable({
	time = function(...)
		return if select("#", ...) > 0 then os.time(...) else frozenTime or os.time()
	end,
	clock = function()
		return os.clock() + clockSkip
	end,
}, { __index = os })

environment.game = game
environment.workspace = workspace
environment.typeof = mockTypeof
environment.require = requireModule
environment.task = task
environment.warn = function(...)
	print("[warn]", ...)
end
environment.Instance = {
	new = function(className, parent)
		return newInstance(className, parent)
	end,
}
environment.Random = {
	new = function()
		return setmetatable({}, RandomClass)
	end,
}
for name, value in roblox do
	if name ~= "Instance" then
		environment[name] = value
	end
end

-- The real carried-egg service needs a whole character; this one only holds the egg
local carried: any = {}
local bounce = newInstance("ModuleScript", servicesFolder, "BounceAndEggService")
bounce.Stub = {
	AssignCarriedEgg = function(player, _, rarity)
		carried[player] = { Rarity = rarity }
	end,
	GetCarriedEgg = function(player)
		return carried[player]
	end,
	ConsumeCarriedEggForExtraction = function(player)
		local had = carried[player] ~= nil
		carried[player] = nil
		return had
	end,
}

-- ---------------------------------------------------------------- start the server like init.server.luau does

requireModule(shared.Net.Remotes).EnsureAll()
-- A copy that is not frozen, so that a check can give the passes an id
loaded[shared.Config.GamepassConfig] = table.clone(requireModule(shared.Config.GamepassConfig))
local modules: any = {}
for _, name in SERVICES do
	table.insert(modules, requireModule(servicesFolder[name]))
end
table.sort(modules, function(a, b)
	return (a.Order or 100) < (b.Order or 100)
end)
for _, step in { "Init", "Start" } do
	for _, module in modules :: { any } do
		if module[step] then
			module[step]()
		end
	end
end
task.spawn(function()
	while true do
		runService.Heartbeat:Fire(task.wait(0.05))
	end
end)

local function join(userId: number?, beforeLoad: ((any) -> ())?)
	local player = newInstance("Player", players, "Tester")
	player.DisplayName = "Tester"
	player.UserId = userId or USER_ID
	local character = newInstance("Model", workspace, "Tester")
	newInstance("Humanoid", character).Health = 100
	newInstance("Part", character, "HumanoidRootPart")
	player.Character = character
	table.insert(joined, player)
	if beforeLoad then
		beforeLoad(player)
	end
	for _, module in modules :: { any } do
		if module.OnPlayerAdded then
			module.OnPlayerAdded(player)
		end
	end
	return player
end

local function leave(player)
	for index = #modules, 1, -1 do
		if modules[index].OnPlayerRemoving then
			modules[index].OnPlayerRemoving(player)
		end
	end
	table.remove(joined, table.find(joined, player))
	player.Parent = nil
end

local player = join()
task.wait(0.2)
print(runScript(TESTS .. "/client_recorder.luau"))

if ONLY then
	workspace:SetAttribute("ServerBugsOnly", ONLY)
end
local results = runScript(TESTS .. "/server_bugs.luau")

-- ---------------------------------------------------------------- what only works offline

local Plot = requireModule(servicesFolder.PlotAndEconomyService)
local Fuse = requireModule(servicesFolder.PetFuseService)

local function check(id: string, body: () -> (any, any))
	if ONLY and not table.find(string.split(ONLY, ","), id) then
		return
	end
	local ok, pass, detail = pcall(body)
	table.insert(results, {
		Id = id,
		Pass = ok and pass == true,
		Detail = if ok then detail else "ERROR " .. tostring(pass),
	})
	local last = results[#results]
	print(`[offline] {if last.Pass then "PASS" else "FAIL"} {id}: {last.Detail}`)
end

check("S2-late", function()
	-- The eggs finish while the checkout is open: the receipt arrives and nothing is left to speed up
	-- A second copy of the service in which the product has an id, like in the published game
	local config = shared.Config.DevProductConfig
	loaded[config] = runScript(config.Path, config, function(source)
		local start = string.find(source, 'Id = "InstantHatchAll" :: DevProductId', 1, true)
		local patched =
			string.gsub(string.sub(source, start or 1), "ProductId = 0", "ProductId = 777", 1)
		return string.sub(source, 1, (start or 1) - 1) .. patched
	end)
	loaded[servicesFolder.DevProductService] = nil
	local Live = requireModule(servicesFolder.DevProductService)
	Live.Init()
	local profile = Plot.GetProfile(player)
	for slot = 1, 6 do
		profile.Incubators[slot] = { SlotIndex = slot, StartedAt = 0, FinishesAt = 0 }
	end
	for _ = 1, 2 do
		Live.HandleReceipt({ PlayerId = USER_ID, ProductId = 777, PurchaseId = "late" })
	end
	assert(profile.ProcessedReceipts.late, "the receipt was not processed")
	local credits = profile.InstantHatchCredits or 0
	profile.InstantHatchCredits = nil
	return credits == 1, `credits kept for the unused purchase: {credits} (same receipt sent twice)`
end)

-- Everything the client gets from one remote while `action` runs
local function listen(remoteName: string, action: () -> ()): { any }
	local seen: { any } = {}
	local remote = service("ReplicatedStorage").Remotes[remoteName]
	local connection = remote.OnClientEvent:Connect(function(payload: any)
		table.insert(seen, payload)
	end)
	action()
	connection.Disconnect()
	return seen
end

local function fromClient(remoteName: string, ...: any)
	service("ReplicatedStorage").Remotes[remoteName]:FireServer(...)
end

local function readSave(key: string, storeName: string?): any
	local text = (stores[storeName or "Pupupomppu_Profile_v2"] or {})[key]
	return if text then serde.decode("json", text) else nil
end

local function emptyPlots(profile: any)
	profile.Pets, profile.EquippedPetUids, profile.HeistEggs = {}, {}, {}
	profile.StoredCollectorCash = 0
	for slot = 1, 6 do
		profile.Incubators[slot] = { SlotIndex = slot, StartedAt = 0, FinishesAt = 0 }
	end
end

check("REJOIN", function()
	local before = Plot.GetProfile(player)
	before.Pets = {}
	before.EquippedPetUids = {}
	before.MaxEquippedPets = 4
	before.ClaimedIndexMilestones = { Index_30 = true, Index_90 = true }
	before.InstantHatchCredits = 2
	for index = 1, 12 do
		before.Pets[index] =
			{ Uid = "r" .. index, Name = "Cloud Bunny", Rarity = "Common", CashPerSec = index }
		if index <= 9 then
			before.EquippedPetUids[index] = "r" .. index
		end
	end
	for slot = 1, 3 do
		before.Incubators[slot] =
			{ SlotIndex = slot, Rarity = "Common", StartedAt = 0, FinishesAt = 4e9 }
	end
	before.UnlockedIncubators = 3
	for _ = 1, 2 do
		Plot.DepositExtractedEgg(player, "Epic", {
			GateTier = 5,
			GateMultiplier = 5,
			TierPrefix = "Prismatic ",
			StreakWeightMutationMult = 1.75,
		})
	end
	leave(player)
	player = join()
	task.wait(0.2)
	local after = Plot.GetProfile(player)
	local stack = (after.HeistEggs or {})[1]
	local eggs = stack ~= nil and stack.Count == 2 and stack.Data.StreakWeightMutationMult == 1.75
	local credits = after.InstantHatchCredits == 2
	-- 4 own slots + 2 from the Index; the other 3 belonged to a gamepass that is gone
	local equipped = #after.EquippedPetUids
	return eggs and credits and equipped == 6 and after ~= before,
		`bagged heist eggs: {eggs}, credits: {credits}, equipped: {equipped} (6 expected)`
end)

check("S11-sync", function()
	-- Another action right before the fuse must not stop the bag from updating on the client
	local profile = Plot.GetProfile(player)
	profile.Pets, profile.EquippedPetUids = {}, {}
	for index = 1, 5 do
		profile.Pets[index] =
			{ Uid = "f" .. index, Name = "Cloud Bunny", Rarity = "Common", CashPerSec = index }
	end
	local synced = 0
	local remote = service("ReplicatedStorage").Remotes.Pupu_ProfileSync
	task.wait(1.2)
	Plot.TogglePetLock(player, "none")
	local connection = remote.OnClientEvent:Connect(function(seen: any)
		synced = #seen.Pets
	end)
	Fuse.TryFuse(player, "Golden")
	connection.Disconnect()
	return synced == 1, `pets in the client's bag after fusing 5: {synced} (0 = no sync)`
end)

check("OLD-SAVE", function()
	local old = Plot.ReconcileProfile({
		SchemaVersion = 2,
		Cash = 500,
		EggInventory = { Common = 2, Epic = 3 },
		Incubators = {
			{
				Rarity = "Epic",
				FromHeist = true,
				GateMultiplier = 5,
				TierPrefix = "Prismatic ",
				FinishesAt = 1,
			},
		},
		Pets = {
			{
				Uid = "4242_1700000000_1234",
				Name = "HUGE Golden  Cloud Bunny",
				Rarity = "Common",
				CashPerSec = 9,
				IsHuge = true,
			},
		},
	})
	local stacks = old.HeistEggs or {}
	local slot = old.Incubators[1]
	local pass = old.Cash == 500
		and old.EggInventory.Common == 2
		and old.EggInventory.Epic == 3
		and #stacks == 1
		and stacks[1].Rarity == "Epic"
		and stacks[1].Count == 3
		and slot.GateMultiplier == 5
		and slot.FromHeist == true
		and old.Pets[1].Uid == "4242_1700000000_1234"
		and old.Pets[1].Name == "HUGE Golden Cloud Bunny"
	return pass,
		`a save without the new fields loads, bagged Epic eggs stay heist eggs: {#stacks == 1}`
end)

check("RENAMES", function()
	local Eggs = requireModule(shared.Config.EggConfig)
	local Renames = requireModule(shared.Config.PetRenames)
	local RewardConfig = requireModule(shared.Config.RewardConfig)
	local pets, known, wrong = {}, {}, nil
	for old in Renames.NewNames do
		table.insert(pets, {
			Uid = "o" .. #pets,
			Name = "HUGE Golden " .. old,
			Rarity = "Common",
			CashPerSec = 7,
		})
		known[old] = true
	end
	local loadedPets = Plot.ReconcileProfile({ Pets = pets, DiscoveredPetNames = known })
	for index, pet in loadedPets.Pets do
		local old = string.sub(pets[index].Name, #"HUGE Golden " + 1)
		local new = Renames.NewNames[old]
		if
			pet.Name ~= "HUGE Golden " .. new
			or pet.CashPerSec ~= 7
			or (Eggs.GetRarityForPetName(pet.Name) == nil and not RewardConfig.IsExclusivePetName(
				new
			))
			or Eggs.GetRarityForPetName(old) ~= nil
			or not loadedPets.DiscoveredPetNames[new]
			or loadedPets.DiscoveredPetNames[old]
		then
			wrong = wrong or `{pets[index].Name} became {pet.Name}`
		end
	end
	-- An Overclock puts its word behind "Huge", in the middle of the name of an exclusive pet
	local evolved = 0
	for old, new in Renames.NewNames do
		if string.sub(old, 1, 5) ~= "Huge " then
			continue
		end
		for _, prefix in { "Golden ", "Prismatic ", "Dark Matter ", "Cosmic " } do
			local saved = "Huge " .. prefix .. string.sub(old, 6)
			local expected = "Huge " .. prefix .. string.sub(new, 6)
			local pet = Plot.ReconcileProfile({
				Pets = { { Uid = "e", Name = saved, Rarity = "Cosmic", CashPerSec = 7 } },
			}).Pets[1]
			evolved += 1
			if pet.Name ~= expected then
				wrong = wrong or `{saved} became {pet.Name}`
			end
		end
	end
	-- A second load changes nothing
	local again = Plot.ReconcileProfile(loadedPets)
	local stable = again.Pets[1].Name == loadedPets.Pets[1].Name
	return wrong == nil and stable and #loadedPets.Pets == #pets and evolved > 0,
		wrong
			or `{#pets} owned pets got their new name, in the bag and in the Index, and {evolved} evolved exclusive ones`
end)

check("ODDS", function()
	local Eggs = requireModule(shared.Config.EggConfig)
	math.randomseed(18)
	local random = {
		NextNumber = function()
			return math.random()
		end,
	}
	local wrong = nil
	for _, rarity in Eggs.Order do
		local def = Eggs.GetByRarity(rarity)
		local counts, total = {}, 0
		for _ = 1, 40000 do
			local name = Eggs.PickPetName(rarity, random)
			counts[name] = (counts[name] or 0) + 1
		end
		for _, name in def.PetNames do
			local chance = Eggs.GetPetChance(name)
			total += chance
			local spread = 5 * math.sqrt(chance * (1 - chance) / 40000)
			if math.abs((counts[name] or 0) / 40000 - chance) > spread then
				wrong = `{name}: shown {chance}, rolled {(counts[name] or 0) / 40000}`
			elseif Eggs.GetPetCashMultiplier(name) < 1 then
				wrong = `{name}: earns less than its egg`
			end
		end
		if math.abs(total - 1) > 1e-9 then
			wrong = `{rarity}: odds add up to {total}`
		end
	end
	return wrong == nil, wrong or `40,000 rolls of each of {#Eggs.Order} eggs match the shown odds`
end)

check("M3", function()
	local Streak = requireModule(servicesFolder.HotStreakService)
	player:SetAttribute("IsInFTUE", false)
	for _ = 1, 5 do
		Streak.OnExtractionSuccess(player, false)
	end
	Streak.OnStreakLost(player, "test")
	local lost = Streak.GetStreak(player)
	local tierKey = Streak.GetRestoreTierForStreak(5)
	Streak.RestoreStreakFromReceipt(player, tierKey)
	local restored = Streak.GetStreak(player)
	leave(player)
	player = join(nil, function(joining)
		Streak.GetStreak(joining) -- something asks before the profile is there
	end)
	task.wait(0.2)
	local after = Streak.GetStreak(player)
	local best = Streak.GetBestStreak(player)
	local luck = Streak.GetStreakMultipliers(player).WeightMutationLuckMult
	local shown = player:GetAttribute("StreakWeightMutationMult")
	return lost == 0
		and restored == 5
		and after == 5
		and best == 5
		and luck == 1.75
		and shown == 1.75,
		`5x streak lost ({lost}), bought back ({restored}), after a rejoin {after}, best {best}, luck {luck}`
end)

check("STREAK-SHOP", function()
	local Streak = requireModule(servicesFolder.HotStreakService)
	local Policy = requireModule(servicesFolder.PolicyGateService)
	task.wait(0.2)
	player:SetAttribute("IsInFTUE", false)
	local function loseStreak(): { any }
		for _ = Streak.GetStreak(player) + 1, 5 do
			Streak.OnExtractionSuccess(player, false)
		end
		return listen("StreakRestoreOfferEvent", function()
			Streak.OnStreakLost(player, "test")
		end)
	end
	Policy.SetRestrictedForTesting(player, true)
	local restrictedOffers = #loseStreak()
	Policy.SetRestrictedForTesting(player, false)
	local offers = loseStreak()
	local shown = listen("Pupu_PurchaseDisclosure", function()
		clockSkip += 5
		fromClient("RequestStreakRestorePrompt")
		task.wait(0.1)
	end)
	local waits = Streak.GetStreak(player) == 0
	local id = if shown[1] then shown[1].Id else nil
	-- Reading the odds takes longer than the 75 s in which a receipt used to count
	clockSkip += 120
	fromClient("Pupu_ConfirmDisclosedPurchase", id)
	task.wait(0.2)
	local after = Streak.GetStreak(player)
	return restrictedOffers == 0
		and #offers == 1
		and id == offers[1].TierKey
		and waits
		and after == 5,
		`offers to a restricted player: {restrictedOffers}, odds shown first: {id} (nothing bought yet: {waits}), streak after a purchase 2 minutes later: {after}`
end)

check("STREAK-ODDS", function()
	local Odds = requireModule(shared.Config.PaidOddsConfig)
	local Config = requireModule(shared.Config.GameConfig)
	local Mutations = requireModule(shared.Config.PetMutationConfig)
	local wrong: string? = nil
	for _, tier in Config.StreakRestoreTiers do
		local text = Odds.GetDisclosure(tier.TierKey)
		if not text or not Odds.IsRandom(tier.TierKey) or #text.Sections == 0 then
			return false, `{tier.TierKey} has no odds`
		end
		for _, section in text.Sections do
			for _, row in section.Rows do
				local _, dashes = string.gsub(row, " \u{2014} ", "")
				if dashes > 1 or (dashes == 1 and not string.find(row, "%d")) then
					wrong = wrong or `{tier.TierKey}: "{row}"`
				end
			end
		end
	end
	-- The text for a 5x streak against 60,000 real rolls with the luck of a 5x streak
	math.randomseed(18)
	local random = setmetatable({}, RandomClass)
	local rolls = 60000
	local counts: { [string]: number } = {}
	for _ = 1, rolls do
		local weight = Mutations.RollWeight(random, 1.75)
		local label = Mutations.GetWeightTier(weight).Label
		counts[label] = (counts[label] or 0) + 1
	end
	local compared = 0
	for _, section in Odds.GetDisclosure("StreakRestore_T3").Sections do
		if string.find(section.Title, "^Weight of heist pets") then
			for _, row in section.Rows do
				for label, count in counts do
					if string.sub(row, 1, #label + 2) == label .. " (" then
						local shown = tonumber(string.match(row, "to ([%d%.]+)%%$")) or -1
						local rolled = count / rolls * 100
						local spread = 5 * math.sqrt(shown * (100 - shown) / rolls) + 0.06
						compared += 1
						if math.abs(shown - rolled) > spread then
							wrong = `{label}: shown {shown} %, rolled {rolled} %`
						end
					end
				end
			end
		end
	end
	return wrong == nil and compared == 4,
		wrong or `5 products have odds, {compared} of 4 weight chances match {rolls} rolls`
end)

check("S23-hatches", function()
	-- Real eggs, opened within one second of the calendar
	local profile = Plot.GetProfile(player)
	emptyPlots(profile)
	profile.UnlockedIncubators = 6
	local plotIndex = Plot.GetPlotIndex(player)
	frozenTime = os.time()
	local seen: { [string]: boolean } = {}
	local hatched, repeats = 0, 0
	for _ = 1, 600 do
		clockSkip += 10
		profile.Pets, profile.EquippedPetUids = {}, {}
		profile.Incubators[1] = { SlotIndex = 1, Rarity = "Common", StartedAt = 0, FinishesAt = 0 }
		Plot.InteractIncubator(player, plotIndex, 1)
		local pet = profile.Pets[1]
		if pet then
			hatched += 1
			repeats += if seen[pet.Uid] then 1 else 0
			seen[pet.Uid] = true
		end
	end
	frozenTime = nil
	emptyPlots(profile)
	return hatched == 600 and repeats == 0,
		`{hatched} eggs hatched in one second, {repeats} repeated uids`
end)

check("S5", function()
	for _, name in { "PlayerDataService", "ShopService", "StatService" } do
		newInstance("ModuleScript", servicesFolder, name).Stub = {} -- only the old game uses them
	end
	local Wheel = requireModule(servicesFolder.DailyWheelService)
	Wheel.Init()
	local profile = Plot.GetProfile(player)
	local function spin(): any
		clockSkip += 5
		return listen("DailyWheelResult", function()
			fromClient("RequestSpinDailyWheel", { UsePaidSpin = false })
			task.wait(0.1)
		end)[1] or {}
	end
	profile.BonusWheelSpins = 0
	runService.IsStudio = function()
		return false
	end
	storeFails = function(_, key)
		return string.find(key, "^wheel_") ~= nil
	end
	Wheel.OnPlayerAdded(player)
	local failed = spin()
	storeFails = never
	Wheel.OnPlayerAdded(player)
	local free = spin()
	Wheel.OnPlayerRemoving(player)
	Wheel.OnPlayerAdded(player)
	local again = spin()
	runService.IsStudio = function()
		return true
	end
	return failed.SectorIndex == nil
		and failed.Error ~= nil
		and free.SectorIndex ~= nil
		and again.SectorIndex == nil,
		`spin after a failed load: {failed.Error or "gave a prize"}, first real spin: {free.RewardLabel}, after a rejoin: {again.Error or "gave a prize"}`
end)

-- The real carried-egg service with a launch pad and the Mythic ring, placed like in the map
local MYTHIC_ANCHOR_Y = 1852.2
local realBounce: any = nil
local mythicNews: any = nil
local function startBounce(): any
	if realBounce then
		return realBounce
	end
	newInstance("ModuleScript", servicesFolder, "CollisionService").Stub = setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
	local home = newInstance("ModuleScript", servicesFolder, "RealBounceAndEggService")
	home.Path = SRC .. "/server/Services/BounceAndEggService.luau"
	realBounce = requireModule(home)
	realBounce.Init()
	local pad = newInstance("Part", world, "Pad")
	pad.CFrame = roblox.CFrame.new(0, 2, -45)
	pad:AddTag("BouncePad")
	local anchor = newInstance("Part", world, "Mythic_Anchor_1")
	anchor.CFrame = roblox.CFrame.new(0, MYTHIC_ANCHOR_Y, -45)
	anchor:SetAttribute("Rarity", "Mythic")
	anchor:AddTag("EggSpawnAnchor")
	mythicNews = listen("Pupu_HeistAlert", function()
		realBounce.Start()
	end)[1]
	return realBounce
end

-- Launches the player from the pad. The clock starts at the launch.
local function launchToSpace(jumpPower: number): any
	player.Character:PivotTo(roblox.CFrame.new(0, 5, -45))
	Plot.GetProfile(player).JumpPower = jumpPower
	local launch = listen("Pupu_SkyLaunchApproved", function()
		clockSkip += 100
		fromClient("Pupu_RequestBounceLaunch", { ChargeAlpha = 0.9 })
		task.wait(0.05)
	end)[1]
	return assert(launch, "the launch was refused")
end

-- A launch belongs to the server until it is claimed, from the launch pad to the egg after the next one
check("ENDLESS", function()
	local Bounce = startBounce()
	local launch = launchToSpace(1e9)
	clockSkip += 1000
	fromClient("Pupu_RequestClaimApexEgg", { LaunchId = launch.LaunchId })
	task.wait(0.1)
	local own = player:GetAttribute("ActiveRunEndlessWeightMult")
	assert(Bounce.GetCarriedEgg(player), "the player got no egg")
	Bounce.ConsumeCarriedEggForExtraction(player)
	assert(Bounce.AssignCarriedEgg(player, "stolen", "Epic", true), "the second egg was refused")
	local nextEgg = player:GetAttribute("ActiveRunEndlessWeightMult")
	local nextHuge = player:GetAttribute("ActiveRunEndlessHugeSecretMult")
	Bounce.ClearCarriedEgg(player)
	return own ~= nil and own > 1 and nextEgg == nil and nextHuge == nil,
		`weight luck of the Endless Space egg: {own}, of a stolen egg after it: {nextEgg}`
end)

check("M11", function()
	-- An earned pet of the old season does not fit into the full bag: the new purchase must wait
	local handlers: any = {}
	local real = requireModule(servicesFolder.DevProductService)
	loaded[servicesFolder.DevProductService] = setmetatable({
		Register = function(id, handler)
			handlers[id] = handler
		end,
	}, { __index = real })
	requireModule(servicesFolder.SeasonPassService).Init()
	loaded[servicesFolder.DevProductService] = real
	local profile = Plot.GetProfile(player)
	emptyPlots(profile)
	for index = 1, 96 do
		profile.Pets[index] =
			{ Uid = "s" .. index, Name = "Cloud Bunny", Rarity = "Common", CashPerSec = 1 }
	end
	profile.SeasonPassSeasonId = "old season"
	profile.SeasonPassXP = 1e9
	profile.SeasonPassPremium = false
	profile.ClaimedFreeTiers, profile.ClaimedPremiumTiers = {}, {}
	local products, delivered = 0, 0
	for _, handler in handlers do
		products += 1
		profile.SeasonPassPremium = false
		delivered += if handler.Grant(player, profile) then 1 else 0
	end
	local open = profile.SeasonPassSeasonId == "old season"
	emptyPlots(profile)
	return products == 3 and delivered == 0 and open,
		`{delivered} of {products} purchases counted as delivered while the old season is still open: {open}`
end)

check("S7", function()
	-- One of the two loads fails: the profile on screen is a stand-in. The save is small on purpose, so that
	-- comparing it with the stand-in shows no difference.
	local Money = requireModule(servicesFolder.MonetizationProfileService)
	local profile = Plot.GetProfile(player)
	emptyPlots(profile)
	profile.Cash = 0
	profile.BestStreak = 77
	leave(player)
	local reads = 0
	storeFails = function(kind, key)
		if kind ~= "Read" or not string.find(key, "^player_") then
			return false
		end
		reads += 1
		return reads > 1
	end
	local atJoin = listen("Pupu_ProgressionNotice", function()
		player = join()
	end)
	storeFails = never
	local standIn = Plot.GetProfile(player)
	standIn.EggInventory.Common = 1
	local placed
	local atAction = listen("Pupu_ProgressionNotice", function()
		clockSkip += 1
		placed = Plot.PlaceEgg and Plot.PlaceEgg(player, 1, "Common")
			or standIn.Incubators[1].Rarity ~= nil
	end)
	local shop = Money.Get(player) ~= nil
	Money.SaveNow(player)
	leave(player)
	local kept = readSave("player_" .. USER_ID).BestStreak
	player = join()
	task.wait(0.2)
	local told = #atJoin > 0
		and #atAction > 0
		and atJoin[1].Kind == "SaveNotLoaded"
		and atAction[1].Success == false
	return told and not placed and not shop and kept == 77,
		`told at the join and at the action: {told}, action done: {placed}, purchases on: {shop}, best streak in the save: {kept} (77)`
end)

check("C5", function()
	local camera = newInstance("Camera", nil, "Camera")
	camera.CFrame = roblox.CFrame.new()
	camera.Focus = roblox.CFrame.new()
	workspace.CurrentCamera = camera
	local step: any = nil
	runService.BindToRenderStep = function(_, _, _, callback)
		step = callback
	end
	runService.UnbindFromRenderStep = function() end
	players.LocalPlayer = player
	local gui = service("GuiService")
	gui.ReducedMotionEnabled = false
	-- The camera asks the player's settings; old code has no such module
	local client = newInstance("Folder", nil, "Client")
	addScripts(
		SRC .. "/client/Controllers",
		newInstance("Folder", client, "Controllers"),
		{ "SettingsController" }
	)
	local home =
		newInstance("ModuleScript", newInstance("Folder", client, "ParkourEngine"), "CameraEngine")
	local engine = runScript(SRC .. "/client/ParkourEngine/CameraEngine.luau", home)
	engine.Init()
	engine.Start()
	engine.SetTelemetry(true, "Lobby", 0, 1, 0)
	-- Strongest camera move of one shake
	local function strength(intensity)
		engine.TriggerShake(intensity, 0.25)
		local most = 0
		for _ = 1, 30 do
			camera.CFrame = roblox.CFrame.new()
			step(1 / 60)
			most = math.max(most, camera.CFrame.Position.Magnitude)
		end
		return most
	end
	local small = strength(0.22)
	local big = strength(2.5)
	local smallAgain = strength(0.22)
	gui.ReducedMotionEnabled = true
	local reduced = strength(2.5)
	engine.TriggerFovPunch(18, 0.5)
	step(1 / 60)
	local zoom = camera.FieldOfView
	return big > 1 and smallAgain < small * 1.8 and reduced == 0 and math.abs(zoom - 70) < 0.01,
		string.format(
			"small shake %.2f, big %.2f, small after big %.2f, with reduced motion %.2f and FOV %.1f",
			small,
			big,
			smallAgain,
			reduced,
			zoom
		)
end)

-- The Mythic egg that floats in the launch column. Only a jump that is really up there may take it.
check("SKY-EGG", function()
	local Bounce = startBounce()
	local remote = service("ReplicatedStorage").Remotes:FindFirstChild("Pupu_RequestPickupEgg")
	local function ringEgg(): any
		for _, part in world:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("EggId") then
				return part
			end
		end
		return nil
	end
	-- What a changed client can do: move its own character to the egg, touch it and send the remote
	local function grab(): boolean
		local egg = ringEgg()
		assert(egg, "there is no egg in the ring")
		player.Character:PivotTo(egg.CFrame)
		egg.Touched:Fire(player.Character.HumanoidRootPart)
		if remote then
			remote:FireServer({ EggId = egg:GetAttribute("EggId") })
		end
		task.wait(0.05)
		local got = Bounce.GetCarriedEgg(player) ~= nil or ringEgg() ~= egg
		Bounce.ClearCarriedEgg(player)
		return got
	end
	local function land(launch: any)
		clockSkip += 1000
		fromClient("Pupu_RequestClaimApexEgg", { LaunchId = launch.LaunchId })
		task.wait(0.05)
	end
	local function respawnRing()
		if not ringEgg() then
			error("a cheat took the ring egg, so the honest jump has nothing to test")
		end
	end

	Bounce.ClearCarriedEgg(player)
	local cheats: { string } = {}
	if grab() then
		table.insert(cheats, "without a jump")
	end
	if #cheats == 0 then
		local low = launchToSpace(10)
		assert(low.TargetApexY < MYTHIC_ANCHOR_Y - 100, "the low jump is not low")
		clockSkip += low.Duration
		if grab() then
			table.insert(cheats, `with a jump to {low.TargetApexY} m`)
		end
		land(low)
		Bounce.ClearCarriedEgg(player)
	end
	if #cheats == 0 then
		local early = launchToSpace(3000)
		assert(early.TargetApexY > MYTHIC_ANCHOR_Y + 100, "the high jump is not high")
		clockSkip += early.Duration * 0.05
		if grab() then
			table.insert(cheats, "right after the launch")
		end
		land(early)
		Bounce.ClearCarriedEgg(player)
	end
	if #cheats == 0 then
		-- The character that jumped is gone, its launch is still running
		local jumper = player.Character
		local launch = launchToSpace(3000)
		clockSkip += launch.Duration
		local fresh = newInstance("Model", workspace, "Tester")
		newInstance("Humanoid", fresh).Health = 100
		newInstance("Part", fresh, "HumanoidRootPart")
		player.Character = fresh
		if grab() then
			table.insert(cheats, "with a new character during the jump of the old one")
		end
		player.Character = jumper
		fresh:Destroy()
		land(launch)
		Bounce.ClearCarriedEgg(player)
	end
	if #cheats > 0 then
		return false, `a changed client took the Mythic egg {table.concat(cheats, " and ")}`
	end

	-- The honest jump: it flies through the ring, takes the egg there and keeps the egg it was shown
	respawnRing()
	local launch = launchToSpace(3000)
	clockSkip += launch.Duration
	local egg = ringEgg()
	player.Character:PivotTo(egg.CFrame)
	egg.Touched:Fire(player.Character.HumanoidRootPart)
	task.wait(0.05)
	local taken = ringEgg() == nil
	land(launch)
	local carriedEgg = Bounce.GetCarriedEgg(player)
	local got = if carriedEgg then carriedEgg.Rarity else "nothing"
	Bounce.ClearCarriedEgg(player)
	return taken and got == launch.RewardRarity and remote == nil,
		`changed client: nothing, remote gone: {remote == nil}, honest jump to {launch.TargetApexY} m took the ring egg: {taken}, was shown {launch.RewardRarity}, carries {got}`
end)

check("HEIGHTS", function()
	local Sky = requireModule(shared.Config.SkyBiomeConfig)
	local Eggs = requireModule(shared.Config.EggConfig)
	local Config = requireModule(shared.Config.GameConfig)
	local topRank = #Eggs.Order
	math.randomseed(18)
	-- The worst egg and the chance of `rank` in 3,000 real rolls at one height
	local function roll(y: number, rank: number): (number, number)
		if y >= Sky.EndlessStartY + Config.EndlessDeepSpaceTierStepStuds then
			return topRank, if rank == topRank then 1 else 0 -- BounceAndEggService gives the top egg there
		end
		local worst, hits = topRank, 0
		for _ = 1, 3000 do
			local got = Eggs.GetRank((Sky.RollRewardRarity(y, 1)))
			worst = math.min(worst, got)
			hits += if got == rank then 1 else 0
		end
		return worst, hits / 3000
	end
	local wrong: { string } = {}
	for rank, rarity in Eggs.Order do
		local sureY, chanceY
		if Sky.GetEggHeights then
			sureY, chanceY = Sky.GetEggHeights(rarity)
		else
			sureY = Eggs.GetByRarity(rarity).MinY -- old code: "Jump to 1650 m to find the Mythic Egg!"
		end
		if not sureY and not chanceY then
			table.insert(wrong, `{rarity}: no height`)
		end
		if sureY then
			local worst, share = roll(sureY, rank)
			if worst < rank or share < 0.05 then
				table.insert(wrong, `{rarity} told {sureY} m, but it is not sure there`)
			elseif sureY > 0 and (roll(sureY - 1, rank)) >= rank then
				table.insert(wrong, `{rarity} told {sureY} m, but it is already sure below`)
			end
		end
		if chanceY then
			local _, share = roll(chanceY, rank)
			local _, below = roll(chanceY - 1, rank)
			if share < 0.05 or below >= share then
				table.insert(wrong, `{rarity} chance from {chanceY} m: {share}, below it {below}`)
			end
		end
	end
	startBounce()
	local news = if mythicNews then mythicNews.Message else "no news"
	local toldY = tonumber(string.match(news, "%d+")) or 0
	if (roll(toldY, Eggs.GetRank("Mythic"))) < Eggs.GetRank("Mythic") then
		table.insert(wrong, `news "{news}" sends players too low`)
	end
	return #wrong == 0,
		if #wrong > 0
			then `{#wrong} wrong: {table.concat(wrong, "; ")}`
			else `heights of {#Eggs.Order} eggs match 3,000 rolls each, news: "{news}"`
end)

-- Like the published game: the passes have ids, and Roblox is asked on every join who owns them
local PASS_ID_START = 9000
local passAnswerSeconds = 0
local function withPassIds(owns: (passId: string) -> boolean, body: () -> ())
	local config = requireModule(shared.Config.GamepassConfig)
	local market = service("MarketplaceService")
	local savedList, savedGet, savedOwns =
		config.List, config.GetByGamePassId, market.UserOwnsGamePassAsync
	local list, byId = {}, {}
	for index, def in savedList do
		local copy = table.clone(def)
		copy.GamePassId = PASS_ID_START + index
		list[index] = copy
		byId[copy.GamePassId] = copy
	end
	config.List = list
	config.GetByGamePassId = function(id)
		return byId[id]
	end
	market.UserOwnsGamePassAsync = function(_, _, id)
		if passAnswerSeconds > 0 then
			task.wait(passAnswerSeconds)
		end
		return owns(byId[id].Id)
	end
	local ok, problem = pcall(body)
	config.List, config.GetByGamePassId, market.UserOwnsGamePassAsync =
		savedList, savedGet, savedOwns
	passAnswerSeconds = 0
	assert(ok, problem)
end

-- The checkout of the published game ends like this
local function finishPassPurchase(passId: string)
	for _, def in requireModule(shared.Config.GamepassConfig).List do
		if def.Id == passId then
			service("MarketplaceService").PromptGamePassPurchaseFinished:Fire(
				player,
				def.GamePassId,
				true
			)
		end
	end
end

local function rejoin()
	leave(player)
	player = join()
	task.wait(0.1)
end

check("FAST-HATCH", function()
	local EGG = "Legendary"
	local full = requireModule(shared.Config.EggConfig).GetByRarity(EGG).HatchSeconds
	local wrong: { string } = {}
	local shown: { string } = {}
	frozenTime = os.time()
	local function secondsLeft(): number
		return Plot.GetProfile(player).Incubators[1].FinishesAt - (frozenTime :: number)
	end
	local function expect(name: string, seconds: number)
		local left = secondsLeft()
		table.insert(shown, `{name} {left}`)
		if math.abs(left - seconds) > 1 then
			table.insert(wrong, `{name}: {left} s left, expected {seconds}`)
		end
	end
	local function start(gifted: boolean)
		emptyPlots(Plot.GetProfile(player))
		Plot.GetProfile(player).TotalExtractions = 2 -- the tutorial would shorten the first egg
		Plot.GetProfile(player).GiftedPasses = if gifted then { InstantHatch = true } else {}
		rejoin()
	end
	local function placeEgg()
		clockSkip += 5
		Plot.GetProfile(player).EggInventory[EGG] = 1
		assert(Plot.PlaceEgg(player, 1, EGG), "the egg was not placed")
	end

	start(true)
	placeEgg()
	expect("gifted pass, placed", full / 2)
	rejoin()
	rejoin()
	expect("after two rejoins", full / 2)

	local owned, broken = false, 0
	withPassIds(function(passId)
		if passId ~= "InstantHatch" then
			return false
		elseif broken > 0 then
			broken -= 1
			error("the mocked Roblox is down")
		end
		return owned
	end, function()
		start(false)
		placeEgg()
		expect("no pass", full)
		finishPassPurchase("InstantHatch")
		task.wait(0.05)
		expect("bought while it hatches", full / 2)
		finishPassPurchase("InstantHatch")
		task.wait(0.05)
		expect("same purchase reported twice", full / 2)
		owned = true
		rejoin()
		expect("bought pass after a rejoin", full / 2)

		owned = false
		start(false)
		placeEgg()
		leave(player)
		owned = true
		player = join()
		task.wait(0.1)
		expect("bought outside the game", full / 2)
		rejoin()
		expect("and after one more rejoin", full / 2)

		emptyPlots(Plot.GetProfile(player))
		broken = 1
		rejoin()
		placeEgg()
		expect("placed before Roblox answered", full)
		task.wait(2.1) -- the second try of the service
		expect("once it has answered", full / 2)
		rejoin()
		expect("and after a rejoin", full / 2)
	end)
	emptyPlots(Plot.GetProfile(player))
	Plot.GetProfile(player).GiftedPasses = {}
	rejoin()
	frozenTime = nil
	return #wrong == 0,
		if #wrong > 0
			then table.concat(wrong, "; ")
			else `{full} s egg, seconds left: {table.concat(shown, ", ")}`
end)

check("PET-SLOTS", function()
	local wrong: { string } = {}
	local tried = 0
	-- 12 pets, and a team of the weakest ones in an order of the player's own
	local function pick(count: number, gifted: boolean): string
		local profile = Plot.GetProfile(player)
		emptyPlots(profile)
		profile.MaxEquippedPets = 4
		profile.ClaimedIndexMilestones = {}
		profile.GiftedPasses = if gifted then { ExtraPetSlots = true } else {}
		for index = 1, 12 do
			profile.Pets[index] =
				{ Uid = "t" .. index, Name = "Cloud Bunny", Rarity = "Common", CashPerSec = index }
		end
		for index = count, 1, -1 do
			table.insert(profile.EquippedPetUids, "t" .. index)
		end
		return table.concat(profile.EquippedPetUids, " ")
	end
	local function readTeam(): string
		return table.concat(Plot.GetProfile(player).EquippedPetUids, " ")
	end
	local function expect(name: string, team: string)
		tried += 1
		if readTeam() ~= team then
			table.insert(wrong, `{name}: picked [{team}], after the rejoin [{readTeam()}]`)
		end
	end
	for _, count in { 8, 5, 0 } do
		local team = pick(count, true)
		rejoin()
		expect(`gifted pass, {count} of 8`, team)
	end
	local owned, down = true, false
	withPassIds(function(passId)
		if down and passId == "ExtraPetSlots" then
			error("the mocked Roblox is down")
		end
		return owned and passId == "ExtraPetSlots"
	end, function()
		-- Roblox answers before the save is loaded, or after it
		for _, seconds in { 0, 0.05 } do
			passAnswerSeconds = seconds
			for _, count in { 8, 5, 0 } do
				local team = pick(count, false)
				rejoin()
				expect(`bought pass, answer after {seconds} s, {count} of 8`, team)
			end
		end
		for _, gifted in { false, true } do
			local team = pick(8, gifted)
			down = true
			rejoin()
			expect(if gifted then "gifted, Roblox is down" else "bought, Roblox is down", team)
			leave(player) -- this saves
			down = false
			player = join()
			task.wait(0.1)
			expect("the join after that", team)
		end
		-- While Roblox does not answer, a swap and "Equip best" keep the size of the team
		local function press(remoteName: string, ...: any)
			clockSkip += 5
			fromClient(remoteName, ...)
		end
		local function expectSlots(name: string, slots: number)
			tried += 1
			players.LocalPlayer = player
			local hub =
				runScript(SRC .. "/client/UI/Hub/HubState.luau", newInstance("ModuleScript"))
			local shown = hub.GetMaxPetSlots(Plot.GetProfile(player))
			if shown ~= slots then
				table.insert(wrong, `{name}: the Pets window shows {shown} slots, not {slots}`)
			end
		end
		down = true
		pick(8, false)
		rejoin()
		expectSlots("Roblox is down", 8)
		press("Pupu_RequestToggleEquipPet", "t8")
		press("Pupu_RequestToggleEquipPet", "t8")
		expect("Roblox is down, one pet out and back in", "t7 t6 t5 t4 t3 t2 t1 t8")
		press("Pupu_RequestToggleEquipPet", "t9")
		expect("Roblox is down, a ninth pet", "t7 t6 t5 t4 t3 t2 t1 t8")
		press("Pupu_RequestEquipBestPets")
		expect("Roblox is down, equip best", "t12 t11 t10 t9 t8 t7 t6 t5")
		down = false
		rejoin()
		expect("the join after equip best", "t12 t11 t10 t9 t8 t7 t6 t5")
		-- The same when Roblox answers in the middle of a session, with a no
		owned = false
		passAnswerSeconds = 0.3
		rejoin()
		expectSlots("before the answer", 8)
		task.wait(0.4)
		expect("after a no from Roblox", "t12 t11 t10 t9")
		expectSlots("after a no from Roblox", 4)
		pick(8, false)
		rejoin()
		for index = 1, 5 do
			press("Pupu_RequestToggleEquipPet", "t" .. index)
		end
		task.wait(0.4)
		expect("a no that cuts nothing", "t8 t7 t6")
		expectSlots("a no that cuts nothing", 4)
		pick(3, false)
		passAnswerSeconds = 0
		down = true
		rejoin()
		press("Pupu_RequestEquipBestPets")
		expect("Roblox is down, never had more than 4", "t12 t11 t10 t9")
		expectSlots("Roblox is down, never had more than 4", 4)
		down = false
		-- Without a pass the four extra slots are gone, and a new purchase still fills the new ones
		pick(8, false)
		rejoin()
		expect("no pass", "t8 t7 t6 t5")
		finishPassPurchase("ExtraPetSlots")
		task.wait(0.05)
		expect("bought just now", "t8 t7 t6 t5 t12 t11 t10 t9")
		expectSlots("bought just now", 8)
	end)
	pick(0, false)
	rejoin()
	emptyPlots(Plot.GetProfile(player))
	return #wrong == 0,
		if #wrong > 0
			then `{#wrong} of {tried} wrong: {table.concat(wrong, "; ")}`
			else `{tried} tests with a pass, a gift or an API error: the picked team came back in the picked order and kept its size`
end)

check("SHOWN-ODDS", function()
	local Eggs = requireModule(shared.Config.EggConfig)
	local wrong: { string } = {}
	-- The client, with the show itself replaced by a list
	local client = newInstance("Folder", nil, "Client")
	local shows: any = {}
	newInstance("ModuleScript", newInstance("Folder", client, "Hatch"), "HatchDirector").Stub = {
		Queue = function(request)
			table.insert(shows, request)
		end,
	}
	players.LocalPlayer = player
	local overlay = runScript(
		SRC .. "/client/UI/EggHatchOverlayController.luau",
		newInstance("ModuleScript", newInstance("Folder", client, "UI"), "Overlay")
	)
	local function show(payload: any): number?
		overlay.PlayPreview(payload)
		return shows[#shows].Chance
	end
	local pet = Eggs.GetByRarity("Epic").PetNames[1]
	local fused =
		show({ PetName = "Golden " .. pet, BaseName = pet, Rarity = "Epic", Source = "Fuse" })
	if fused then
		table.insert(wrong, `a fused {pet} is shown with a chance of {fused}`)
	end
	local rolled = show({ PetName = pet, BaseName = pet, Rarity = "Epic", Chance = 0.25 })
	if rolled ~= 0.25 then
		table.insert(wrong, `the server sent 0.25, shown {rolled}`)
	end

	-- What the server sends: every way to get a pet
	local profile = Plot.GetProfile(player)
	local Rewards = requireModule(servicesFolder.RewardGrantService)
	local HUGE_PERCENT = 50 -- not 100, or the chance would look the same without the HUGE roll
	local huges, normals = 0, 0
	local packFault: string? = nil
	for _ = 1, 40 do
		emptyPlots(profile)
		local payload = listen("Pupu_EggHatched", function()
			assert(
				Rewards.Grant(player, {
					{
						Kind = "InstantHatch",
						Label = "Test",
						Amount = 1,
						EggRarity = "Epic",
						HugeChancePercent = HUGE_PERCENT,
					},
				}),
				"no instant pet"
			)
		end)[1]
		local base = Eggs.GetPetChance(payload.PetName)
		local expected = if payload.IsHuge then base * HUGE_PERCENT / 100 else base
		huges += if payload.IsHuge then 1 else 0
		normals += if payload.IsHuge then 0 else 1
		if not payload.Chance or math.abs(payload.Chance - expected) > 1e-9 then
			packFault = `{payload.PetName} from a pack: sent {payload.Chance}, real {expected}`
		end
	end
	if packFault then
		table.insert(wrong, packFault)
	end
	emptyPlots(profile)
	profile.Incubators[1] = { SlotIndex = 1, Rarity = "Epic", StartedAt = 0, FinishesAt = 0 }
	clockSkip += 10
	local hatched = listen("Pupu_EggHatched", function()
		Plot.InteractIncubator(player, Plot.GetPlotIndex(player), 1)
	end)[1]
	if not hatched or hatched.Chance ~= Eggs.GetPetChance(hatched.PetName) then
		table.insert(wrong, "an egg from an incubator has no real chance")
	end
	emptyPlots(profile)
	return #wrong == 0 and huges > 0 and normals > 0,
		if #wrong > 0
			then table.concat(wrong, "; ")
			else `fused pet: no odds, rolled pet: the server's own, pack pets: {huges} HUGE and {normals} normal with their real chance`
end)

check("PET-MODEL", function()
	-- A pack with the exclusive pet, and an egg pack with a pet that got a new name
	local Models = shared.Data.HatchModels
	local meshes = service("ReplicatedStorage"):FindFirstChild("HatchPacks")
		or newInstance("Folder", service("ReplicatedStorage"), "HatchPacks")
	local function addPack(packName: string, petNames: { string })
		local pack: any = {}
		for _, petName in petNames do
			local meshName = "test " .. petName
			newInstance("MeshPart", meshes, meshName)
			pack["pet:" .. petName] = {
				Name = petName,
				Size = roblox.Vector3.new(2, 2, 2),
				Center = roblox.Vector3.new(0, 1, 0),
				Parts = { body = { Joint = roblox.Vector3.new() } },
				Meshes = {
					{
						Name = meshName,
						Part = "body",
						Kind = "skin",
						Color = roblox.Color3.new(1, 1, 1),
						Size = roblox.Vector3.new(2, 2, 2),
						Offset = roblox.Vector3.new(0, 1, 0),
						Coat = true,
					},
				},
			}
		end
		local module = Models:FindFirstChild(packName)
			or newInstance("ModuleScript", Models, packName)
		loaded[module] = pack
	end
	addPack("Exclusives", { "Huge Cyber Patrik", "Neon Phonk Patrik", "Huge Banquet Kapustochka" })
	addPack("Common", { "Snooze Pup" })
	local Builder = requireModule(shared.Utils.PetVisualBuilder)
	local wrong: { string } = {}
	local tried = 0
	for petName, expected in
		{
			["Huge Cyber Patrik"] = "Huge Cyber Patrik",
			["Huge Dark Matter Cyber Patrik"] = "Huge Cyber Patrik",
			["Neon Phonk Patrik"] = "Neon Phonk Patrik",
			["Golden Snooze Pup"] = "Snooze Pup",
			["HUGE Golden Snooze Pup"] = "Snooze Pup",
			-- Names from before M18
			["Golden Puff Hare"] = "Snooze Pup",
			["Huge Kapustochka Emperor"] = "Huge Banquet Kapustochka",
			["Huge Dark Matter Kapustochka Emperor"] = "Huge Banquet Kapustochka",
		} :: { [string]: string }
	do
		tried += 1
		local rarity = if expected == "Snooze Pup" then "Common" else "Mythic"
		local built = Builder.Build(newInstance("Folder"), petName, rarity)
		local found = if built.Hatch then built.Hatch.BaseName else "the plain bunny"
		if found ~= expected then
			table.insert(wrong, `{petName}: {found}`)
		end
	end
	return #wrong == 0,
		if #wrong > 0
			then `{#wrong} of {tried} pets without their model: {table.concat(wrong, "; ")}`
			else `{tried} saved names found their own model`
end)

-- Last, because it shuts the server down
check("SAVES", function()
	local profile = Plot.GetProfile(player)
	emptyPlots(profile)
	local key = "player_" .. USER_ID
	Plot.AddCash(player, 1)
	storeFails = function(kind)
		return kind == "Write"
	end
	runService.Heartbeat:Fire(1000)
	task.wait(3.3) -- three tries
	storeFails = never
	profile.Cash = 123456
	runService.Heartbeat:Fire(1000)
	task.wait(0.2)
	local retried = (readSave(key) or {}).Cash == 123456

	join(USER_ID + 1)
	task.wait(0.2)
	writeSeconds = 0.5
	local started = os.clock()
	Plot.OnShutdown()
	local seconds = os.clock() - started
	writeSeconds = 0
	local both = readSave(key) ~= nil and readSave("player_" .. (USER_ID + 1)) ~= nil
	return retried and both and seconds < 0.9,
		string.format(
			"autosave tries again after a failed one: %s, two players saved at shutdown in %.1f s: %s",
			tostring(retried),
			seconds,
			tostring(both)
		)
end)

local passed = 0
for _, result in results do
	passed += if result.Pass then 1 else 0
end
print(`TOTAL {passed} of {#results} passed`)
process.exit(0)
