--!strict
-- M18: one clock for a whole show. Every pose is a function of time, so skipping is just jumping to a later time.
-- Inside a frame everything that has started runs in order of its start time, then the loops run.

local HatchEase = require(script.Parent:WaitForChild("HatchEase"))

export type TrackFn = (alpha: number, elapsed: number) -> ()
export type LoopFn = (elapsed: number, dt: number) -> ()

type Entry = {
	From: number,
	To: number,
	Index: number,
	Curve: ((number) -> number)?,
	Track: TrackFn?,
	Cue: (() -> ())?,
	-- A state change also runs when the player skips past it; a plain effect does not
	IsState: boolean,
}
type Loop = { From: number, To: number, Run: LoopFn }

type Fields = {
	Time: number,
	_entries: { Entry },
	_loops: { Loop },
	_isSorted: boolean,
	_count: number,
}

local HatchTimeline = {}
HatchTimeline.__index = HatchTimeline

export type Timeline = typeof(setmetatable({} :: Fields, HatchTimeline))

local function byStart(a: Entry, b: Entry): boolean
	if a.From ~= b.From then
		return a.From < b.From
	end
	return a.Index < b.Index
end

function HatchTimeline.new(): Timeline
	return setmetatable(
		{ Time = 0, _entries = {}, _loops = {}, _isSorted = true, _count = 0 } :: Fields,
		HatchTimeline
	)
end

local function add(self: Timeline, entry: Entry)
	self._count += 1
	entry.Index = self._count
	self._isSorted = false
	table.insert(self._entries, entry)
end

-- One-off effect (sound, burst, flash). Dropped when the player skips past it.
function HatchTimeline.Cue(self: Timeline, at: number, run: () -> ())
	add(self, { From = at, To = at, Index = 0, Cue = run, IsState = false })
end

-- One-off change that must also happen when the player skips (show the pet, hide the shell)
function HatchTimeline.State(self: Timeline, at: number, run: () -> ())
	add(self, { From = at, To = at, Index = 0, Cue = run, IsState = true })
end

-- Runs every frame between two times and always once at the very end, also when skipped
function HatchTimeline.Track(self: Timeline, from: number, to: number, ease: string, run: TrackFn)
	local curve = HatchEase[ease]
	if not curve then
		error("Unknown ease " .. tostring(ease), 2)
	end
	add(self, {
		From = from,
		To = math.max(to, from + 1e-3),
		Index = 0,
		Curve = curve,
		Track = run,
		IsState = true,
	})
end

-- Runs every frame between two times, on top of the tracks (Add, AddScale, Pose, camera sway)
function HatchTimeline.Loop(self: Timeline, from: number, to: number, run: LoopFn)
	table.insert(self._loops, { From = from, To = to, Run = run })
end

function HatchTimeline.Step(self: Timeline, time: number, dt: number, isSeeking: boolean)
	local entries = self._entries
	if not self._isSorted then
		table.sort(entries, byStart)
		self._isSorted = true
	end
	self.Time = time
	local kept = 0
	for i = 1, #entries do
		local entry = entries[i]
		local isDone = false
		if entry.From <= time then
			if entry.Cue then
				if entry.IsState or not isSeeking then
					entry.Cue()
				end
				isDone = true
			elseif entry.Track and entry.Curve then
				local alpha = math.clamp((time - entry.From) / (entry.To - entry.From), 0, 1)
				entry.Track(entry.Curve(alpha), math.min(time, entry.To) - entry.From)
				isDone = alpha >= 1
			end
		end
		if not isDone then
			kept += 1
			entries[kept] = entry
		end
	end
	for i = #entries, kept + 1, -1 do
		entries[i] = nil
	end
	for _, loop in self._loops do
		if time >= loop.From and time < loop.To then
			loop.Run(time - loop.From, dt)
		end
	end
end

return HatchTimeline
