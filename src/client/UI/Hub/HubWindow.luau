--!strict
-- M17-03: a window whose tabs are scrolling pages. A page is built the first time it is shown and
-- updated, not rebuilt, when the player's data changes.

local UIFolder = script.Parent.Parent
local HubState = require(script.Parent:WaitForChild("HubState") :: ModuleScript)
local Portraits = require(UIFolder:WaitForChild("Portraits") :: ModuleScript)
local UiKit = require(UIFolder:WaitForChild("UiKit") :: ModuleScript)
local WindowKit = require(UIFolder:WaitForChild("WindowKit") :: ModuleScript)

export type Page = {
	-- Runs when the page is shown and whenever HubState changes
	Update: () -> (),
	-- Once a second while the page is on screen
	Tick: (() -> ())?,
}

export type PageContext = {
	Scroll: ScrollingFrame,
	Lazy: Portraits.LazyList,
}

export type Builder = (context: PageContext) -> Page

export type HubWindow = {
	Window: WindowKit.Window,
	Open: (tab: string?) -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	Toggle: () -> (),
}

type BuiltPage = { Scroll: ScrollingFrame, Lazy: Portraits.LazyList, Page: Page }

local PAGE_GAP = 12

local HubWindow = {}

function HubWindow.Create(
	spec: WindowKit.WindowSpec,
	builders: { [string]: Builder },
	onTabShown: ((tab: string) -> ())?
): HubWindow
	local window = WindowKit.Create(spec)
	local pages: { [string]: BuiltPage } = {}
	local updateQueued = false

	local function current(): BuiltPage?
		return pages[window.GetTab()]
	end

	local function showPage()
		local tab = window.GetTab()
		if not pages[tab] then
			local scroll = UiKit.Scroll(window.Content, UDim2.fromScale(1, 1))
			scroll.Name = "Page_" .. tab
			UiKit.List(scroll, PAGE_GAP)
			local lazy = Portraits.CreateLazyList(scroll)
			pages[tab] = {
				Scroll = scroll,
				Lazy = lazy,
				Page = builders[tab]({ Scroll = scroll, Lazy = lazy }),
			}
		end
		for id, built in pages do
			built.Scroll.Visible = id == tab
		end
		local built = pages[tab]
		built.Page.Update()
		built.Lazy.Refresh()
		if onTabShown then
			onTabShown(tab)
		end
	end

	window.OnTabChanged(function()
		if window.IsOpen() then
			showPage()
		end
	end)
	window.OnOpenChanged(function(open)
		if open then
			showPage()
		end
	end)
	HubState.Observe(function()
		if updateQueued or not window.IsOpen() then
			return
		end
		-- Several remotes often arrive together
		updateQueued = true
		task.defer(function()
			updateQueued = false
			local built = current()
			if built and window.IsOpen() then
				built.Page.Update()
			end
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local built = current()
			if built and window.IsOpen() and built.Page.Tick then
				built.Page.Tick()
			end
		end
	end)

	return {
		Window = window,
		Open = function(tab: string?)
			if tab then
				window.SelectTab(tab)
			end
			window.SetOpen(true)
		end,
		Close = function()
			window.SetOpen(false)
		end,
		IsOpen = window.IsOpen,
		Toggle = window.Toggle,
	}
end

return table.freeze(HubWindow)
