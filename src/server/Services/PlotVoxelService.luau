--!strict
-- M19-26: Upgrades every plot's EggIncubator_1..3 and PlotTrainingPad to VoxelKit booth-style models
-- on server boot (Order = 13, before LobbyPlazaUpgradeService = 14, PlotAndEconomyService = 15, and
-- BounceAndEggService.Start()). Idempotent: plots already built by VoxelKit in Studio skip redundant work
-- only if desired, or rebuild cleanly so client BoothVisualsController tags and prompts are always fresh.

local Workspace = game:GetService("Workspace")

local Booths = script.Parent.Parent:WaitForChild("Booths")
local PlotDancePad = require(Booths:WaitForChild("PlotDancePad") :: ModuleScript)
local PlotIncubator = require(Booths:WaitForChild("PlotIncubator") :: ModuleScript)

local PLOT_HALF_SIZE = 28
local INCUBATOR_X = table.freeze({ -11.2, -18.8, -26.4 })
local INCUBATOR_Z = -(PLOT_HALF_SIZE + 6.5) -- -34.5
local DANCE_PAD_X = 18.5
local DANCE_PAD_Z = -(PLOT_HALF_SIZE + 8.5) -- -36.5

local PlotVoxelService = {
	Order = 13,
}

local function upgradeSinglePlot(plotModel: Model)
	local rawIdx = plotModel:GetAttribute("PlotIndex")
	local plotIndex = if typeof(rawIdx) == "number"
		then math.floor(rawIdx)
		else tonumber(string.match(plotModel.Name, "%d+")) or 1

	local plotFloor = plotModel:FindFirstChild("PlotFloor")
	if not plotFloor or not plotFloor:IsA("BasePart") then
		return
	end

	-- PlotFloor sits at Y = 0.12 (thickness 0.24 -> top Y = 0.24); originCf sits at Y = 0.20 facing plot gate (-Z)
	local originCf = plotFloor.CFrame * CFrame.new(0, 0.08, 0)

	for slot = 1, #INCUBATOR_X do
		local oldInc = plotModel:FindFirstChild("EggIncubator_" .. tostring(slot))
		if oldInc then
			oldInc:Destroy()
		end
		local incCf = originCf * CFrame.new(INCUBATOR_X[slot], 0, INCUBATOR_Z)
		PlotIncubator.Build(plotModel, incCf, plotIndex, slot)
	end

	local oldPad = plotModel:FindFirstChild("PlotTrainingPad")
	if oldPad then
		oldPad:Destroy()
	end
	local padCf = originCf * CFrame.new(DANCE_PAD_X, 0, DANCE_PAD_Z)
	PlotDancePad.Build(plotModel, padCf, plotIndex)
end

function PlotVoxelService.UpgradeAllPlots()
	local world = Workspace:FindFirstChild("World")
	local lobby = if world then world:FindFirstChild("Lobby") else nil
	local plots = if lobby then lobby:FindFirstChild("Plots") else nil
	if not plots then
		return
	end
	for _, child in plots:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, 1, 5) == "Plot_" then
			upgradeSinglePlot(child)
		end
	end
end

function PlotVoxelService.Init()
	PlotVoxelService.UpgradeAllPlots()
end

function PlotVoxelService.Start() end

return table.freeze(PlotVoxelService)
