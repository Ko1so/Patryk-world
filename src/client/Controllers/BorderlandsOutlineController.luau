--!strict
-- [DEV 1] M13-03: Retired Mass-Outline Controller (Order = 66.5).
-- Mass static Borderlands outlines (28 Highlights on players, incubators, dance pads, wheels &
-- normal pets) have been replaced by HighlightBudgetManager.luau (hard cap MAX_HIGHLIGHTS = 24,
-- strict FTUE -> <12-stud Interaction -> Flex Pets priority).
-- Kept as a clean zero-Highlight compatibility shim so no loader or reference ever breaks.

local Workspace = game:GetService("Workspace")

local BorderlandsOutlineController = {
	Order = 66.5,
}

function BorderlandsOutlineController.Init()
	local legacy = Workspace:FindFirstChild("ClientBorderlandsOutlines")
	if legacy then
		legacy:Destroy()
	end
end

function BorderlandsOutlineController.Start() end

function BorderlandsOutlineController.Cleanup() end

return table.freeze(BorderlandsOutlineController)
