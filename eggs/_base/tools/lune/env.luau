--!strict
-- A pretend Roblox for the hatch modules: game, script and require work on the files of the repo, so the real modules
-- run unchanged. Everything a show must not use says so in plain words.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Env = {}

-- ------------------------------------------------------------------ Random (same rules as Roblox, other numbers)

local Random = {}
Random.__index = Random
Random.__type = "Random"

function Random.new(seed)
	local self = setmetatable({ _state = 0 }, Random)
	self._state = (math.floor(seed or 1) * 2654435761 + 1013904223) % 4294967296
	for _ = 1, 3 do
		self:_next()
	end
	return self
end

function Random:_next()
	local s = (self._state + 0x6D2B79F5) % 4294967296
	self._state = s
	local t = bit32.bxor(s, bit32.rshift(s, 15))
	t = Env.mul(t, bit32.bor(1, s))
	t = bit32.bxor(
		t,
		(t + Env.mul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(61, t))) % 4294967296
	)
	return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
end

-- 32-bit product; a plain one would lose the low bits
function Env.mul(a, b)
	local low, high = a % 65536, a // 65536
	return ((high * b % 65536) * 65536 + low * b) % 4294967296
end

function Random:NextNumber(low, high)
	if low == nil then
		return self:_next()
	end
	return low + (high - low) * self:_next()
end

function Random:NextInteger(low, high)
	if low > high then
		error(`NextInteger: {low} is greater than {high}`, 2)
	end
	return low + math.floor(self:_next() * (high - low + 1))
end

function Random:NextUnitVector()
	local z = self:_next() * 2 - 1
	local a = self:_next() * math.pi * 2
	local r = math.sqrt(1 - z * z)
	return roblox.Vector3.new(r * math.cos(a), r * math.sin(a), z)
end

function Random:Shuffle(list)
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

function Random:Clone()
	local copy = Random.new(0)
	copy._state = self._state
	return copy
end

Env.Random = { new = Random.new }

-- ------------------------------------------------------------------ instances made of files

local Node = {}
Node.__index = function(self, key)
	local method = Node[key]
	if method ~= nil then
		return method
	end
	local child = self:FindFirstChild(key)
	if child then
		return child
	end
	error(`{key} is not a valid member of {self:GetFullName()}`, 2)
end
Node.__tostring = function(self)
	return self.Name
end

local function newNode(name, className, path)
	return setmetatable({
		Name = name,
		ClassName = className,
		Parent = false,
		_path = path,
		_children = {},
		_isListed = false,
		_dir = false,
	}, Node)
end

local function attach(parent, node)
	node.Parent = parent
	parent._children[node.Name] = node
	return node
end

local function nodeOfFolder(name, dir)
	local init = dir .. "/init.luau"
	local node = newNode(
		name,
		if fs.isFile(init) then "ModuleScript" else "Folder",
		if fs.isFile(init) then init else nil
	)
	node._dir = dir
	return node
end

local function list(node)
	if node._isListed or not node._dir then
		return
	end
	node._isListed = true
	for _, file in fs.readDir(node._dir) do
		local path = node._dir .. "/" .. file
		local name = string.match(file, "^([^%.]+)%.luau$")
		if name and name ~= "init" and not node._children[name] then
			attach(node, newNode(name, "ModuleScript", path))
		elseif not name and fs.isDir(path) and not node._children[file] then
			attach(node, nodeOfFolder(file, path))
		end
	end
end

function Node:FindFirstChild(name)
	list(self)
	return self._children[name]
end

function Node:WaitForChild(name)
	local child = self:FindFirstChild(name)
	if not child then
		error(`{self:GetFullName()} has no child "{name}" (WaitForChild would wait forever)`, 2)
	end
	return child
end

function Node:GetChildren()
	list(self)
	local out = {}
	for _, child in self._children do
		table.insert(out, child)
	end
	table.sort(out, function(a, b)
		return a.Name < b.Name
	end)
	return out
end

function Node:IsA(className)
	return self.ClassName == className or className == "Instance"
end

function Node:GetFullName()
	local parent = rawget(self, "Parent")
	return if parent then parent:GetFullName() .. "." .. self.Name else self.Name
end

-- ------------------------------------------------------------------ things a show must not touch

local function forbidden(what, instead)
	return setmetatable({}, {
		__index = function(_, key)
			error(`{what}.{key} is not allowed in a show: {instead}`, 2)
		end,
		__call = function()
			error(`{what} is not allowed in a show: {instead}`, 2)
		end,
	})
end

-- ------------------------------------------------------------------ the world

-- overlays: { {"Hatch/Eggs", "Stellar", "c:/.../show.luau"} } puts a file where it will be installed later
function Env.new(root, overlays)
	local world = { Loaded = {}, Files = {} }
	local shared = attach(
		newNode("ReplicatedStorage", "ReplicatedStorage"),
		nodeOfFolder("Shared", root .. "/src/shared")
	)
	local player = newNode("StarterPlayer", "StarterPlayer")
	local scripts = attach(player, newNode("StarterPlayerScripts", "StarterPlayerScripts"))
	local client = attach(scripts, nodeOfFolder("Client", root .. "/src/client"))
	world.Shared, world.Hatch = shared, client:WaitForChild("Hatch")
	for _, overlay in overlays do
		local folder = client
		for step in string.gmatch(overlay[1], "[^/]+") do
			folder = folder:FindFirstChild(step) or attach(folder, newNode(step, "Folder"))
		end
		list(folder)
		attach(folder, newNode(overlay[2], "ModuleScript", overlay[3]))
	end

	local services = { ReplicatedStorage = shared.Parent, StarterPlayer = player }
	local game = {
		GetService = function(_, name)
			return services[name]
				or forbidden(
					`game:GetService("{name}")`,
					"use only ctx, shows also run in the offline preview"
				)
		end,
	}

	function world.Require(node)
		if type(node) ~= "table" or not rawget(node, "ClassName") then
			error(
				'require needs a ModuleScript, for example require(script.Parent.Parent:WaitForChild("HatchReveal"))',
				2
			)
		end
		if node.ClassName ~= "ModuleScript" then
			error(`{node:GetFullName()} is not a ModuleScript`, 2)
		end
		local known = world.Loaded[node]
		if known then
			if known.Busy then
				error(`{node:GetFullName()} requires itself in a circle`, 2)
			end
			return known.Value
		end
		world.Loaded[node] = { Busy = true }
		local short = string.gsub(node._path, "^" .. string.gsub(root, "%p", "%%%0") .. "/", "")
		local source = fs.readFile(node._path)
		table.insert(world.Files, short)
		-- The factories and the adapter of the game build real parts; a show or a pet motion never does
		local home = rawget(node, "Parent")
		local isShow = home and (home.Name == "Eggs" or home.Name == "Pets")
		local environment = {
			game = game,
			script = node,
			require = world.Require,
			Random = Env.Random,
			CFrame = roblox.CFrame,
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			Color3 = roblox.Color3,
			Enum = roblox.Enum,
			Instance = if isShow
				then forbidden("Instance", "use ctx:Prop, ctx:Block, ctx:Light...")
				else roblox.Instance,
			task = forbidden("task", "use ctx:Cue, ctx:Track or ctx:Loop"),
			workspace = forbidden("workspace", "use ctx"),
			tick = forbidden("tick", "use the time the loop gets"),
			wait = forbidden("wait", "use ctx:Cue"),
			spawn = forbidden("spawn", "use ctx:Cue"),
			delay = forbidden("delay", "use ctx:Cue"),
			typeof = typeof,
			warn = warn,
			print = print,
		}
		local ok, chunk = pcall(
			luau.load,
			source,
			{ debugName = short, environment = environment, codegenEnabled = true }
		)
		if not ok then
			world.Loaded[node] = nil
			error(Env.Clean(tostring(chunk)), 0)
		end
		local result = table.pack(chunk())
		if result.n ~= 1 then
			error(`{short} must return exactly one value`, 0)
		end
		world.Loaded[node] = { Value = result[1] }
		return result[1]
	end
	return world
end

-- "show.luau:12: message" without the noise of Lune
function Env.Clean(text)
	text = string.gsub(text, '%[string "([^"]+)"%]', "%1")
	text = string.gsub(text, "\n%[Stack Begin%].*", "")
	text = string.gsub(text, "\n+stack traceback:.*", "")
	text = string.gsub(text, "^<LuaError%(%s*", "")
	text = string.gsub(text, "runtime error: ", "")
	return text
end

-- Runs fn; on an error stops with the message and only the lines of the hatch files
function Env.Try(what, fn, ...)
	local args = table.pack(...)
	local result = table.pack(xpcall(function()
		return fn(table.unpack(args, 1, args.n))
	end, function(problem)
		if type(problem) == "table" and problem.Clear then
			return problem.Clear
		end
		local message = Env.Clean(tostring(problem))
		local where = {}
		for line in string.gmatch(debug.traceback("", 2), "[^\n]+") do
			line = Env.Clean(line)
			if
				string.find(line, "%.luau:%d+")
				or string.find(line, "eggs/")
				or string.find(line, "src/")
			then
				table.insert(where, "    " .. line)
			end
		end
		return `{what}: {message}`
			.. (
				if #where > 0 then "\n" .. table.concat(where, "\n", 1, math.min(#where, 6)) else ""
			)
	end))
	if not result[1] then
		error({ Clear = result[2] }, 0)
	end
	return table.unpack(result, 2, result.n)
end

return Env
