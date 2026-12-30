--!strict
-- [DEV 1] M15-05: Opens the right window when the player triggers a lobby station's prompt (Order = 5).
--
-- With StreamingEnabled a station's Model and its tag reach the client before its parts do. A prompt
-- looked up when the tag arrives is therefore still missing, and pressing E did nothing on every
-- Model station. This controller listens to ProximityPromptService instead and finds the station by
-- walking up from the prompt that was triggered, so it does not matter when the parts stream in.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local janitor = Janitor.new()
local openByTag: { [string]: () -> () } = {}

local StationPromptController = {
	Order = 5,
}

-- `tag` is the CollectionService tag on the station (or on any ancestor of its prompt).
function StationPromptController.Bind(tag: string, open: () -> ())
	openByTag[tag] = open
end

local function findOpener(prompt: ProximityPrompt): (() -> ())?
	local node = prompt.Parent
	while node do
		for _, tag in node:GetTags() do
			local open = openByTag[tag]
			if open then
				return open
			end
		end
		node = node.Parent
	end
	return nil
end

function StationPromptController.Init()
	janitor:Add(
		ProximityPromptService.PromptTriggered:Connect(
			function(prompt: ProximityPrompt, player: Player)
				if player ~= localPlayer then
					return
				end
				local open = findOpener(prompt)
				if open then
					open()
				end
			end
		)
	)
end

function StationPromptController.Cleanup()
	janitor:Cleanup()
	table.clear(openByTag)
end

return table.freeze(StationPromptController)
