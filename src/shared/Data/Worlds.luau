--!strict

local Types = require(script.Parent.Parent:WaitForChild("Types") :: ModuleScript)

local worldList: { Types.WorldDef } = {
	table.freeze({
		Id = "World1",
		DisplayName = "World 1: Kapustochka Peak",
		Order = 1,
		BossId = "World1Dragon",
		RequiredWorldId = nil,
		DefaultUnlocked = true,
	}),
	table.freeze({
		Id = "World2",
		DisplayName = "World 2: Phonk Neon Arena",
		Order = 2,
		BossId = "World2Mecha",
		RequiredWorldId = "World1",
		DefaultUnlocked = false,
	}),
	table.freeze({
		Id = "World3",
		DisplayName = "World 3: Cosmic Lava Citadel",
		Order = 3,
		BossId = "World3Titan",
		RequiredWorldId = "World2",
		DefaultUnlocked = false,
	}),
	table.freeze({
		Id = "World4",
		DisplayName = "World 4: Infinite Kapustochka",
		Order = 4,
		BossId = "World4PatrikMirror",
		RequiredWorldId = "World3",
		DefaultUnlocked = false,
	}),
}

local byId: { [string]: Types.WorldDef } = {}
for _, def in worldList do
	byId[def.Id] = def
end

local Worlds = {
	List = table.freeze(worldList),
	ById = table.freeze(byId),
}

function Worlds.GetById(worldId: string): Types.WorldDef?
	return byId[worldId]
end

return table.freeze(Worlds)
