--!strict
-- M18: camera path of a show. Keys say where the camera is at a time; the path between them is eased.
-- "Flow" glides through a key without stopping, every other ease starts and stops at the keys.

local HatchEase = require(script.Parent:WaitForChild("HatchEase"))

type Key = {
	At: number,
	Eye: Vector3,
	Target: Vector3,
	Fov: number,
	Ease: string,
	Cut: boolean,
	Index: number,
}

type Fields = {
	_keys: { Key },
	_isSorted: boolean,
	_shakes: { { At: number, Power: number, Seconds: number } },
	_holds: { { From: number, To: number } },
	-- Extra motion on top of the path; reset every frame
	AddEye: Vector3,
	AddTarget: Vector3,
	AddFov: number,
	Roll: number,
	Reduced: boolean,
	-- The player's camera shake setting
	CanShake: boolean,
}

local DEFAULT_FOV = 42
local MAX_FOV = 100
-- On narrow screens the lens gets wider more and more slowly from the first number on and never reaches the second:
-- a wider shot is still a little wider there, but a zoom does little (WORLD_API.md, section 2)
local NARROW_FROM, NARROW_MOST = 90, 110
local HOLD_SECONDS = 0.7
-- A key this little before a hush belongs to it
local HOLD_EARLY = 0.1
-- Narrower screens than this (portrait phones) get a wider lens so the egg is never cut off at the sides
local DESIGN_ASPECT = 1.35

local HatchCamera = {}
HatchCamera.__index = HatchCamera

export type HatchCamera = typeof(setmetatable({} :: Fields, HatchCamera))

function HatchCamera.new(isReduced: boolean): HatchCamera
	return setmetatable(
		{
			_keys = {},
			_isSorted = true,
			_shakes = {},
			_holds = {},
			AddEye = Vector3.zero,
			AddTarget = Vector3.zero,
			AddFov = 0,
			Roll = 0,
			Reduced = isReduced,
			CanShake = true,
		} :: Fields,
		HatchCamera
	)
end

-- Moves the camera so that it is at `eye`, looking at `target`, at time `at`
function HatchCamera.Key(
	self: HatchCamera,
	at: number,
	eye: Vector3,
	target: Vector3,
	fov: number?,
	ease: string?
)
	if ease and ease ~= "Flow" and not HatchEase[ease] then
		error("Unknown ease " .. ease, 2)
	end
	self._isSorted = false
	table.insert(self._keys, {
		At = at,
		Eye = eye,
		Target = target,
		Fov = fov or DEFAULT_FOV,
		Ease = ease or "InOutSine",
		Cut = false,
		Index = #self._keys,
	})
end

-- With reduced motion the first key between these times is never left out: the close-up of a hush
function HatchCamera.Hold(self: HatchCamera, from: number, to: number)
	table.insert(self._holds, { From = from, To = to })
end

-- Jumps there without a move
function HatchCamera.Cut(self: HatchCamera, at: number, eye: Vector3, target: Vector3, fov: number?)
	self:Key(at, eye, target, fov)
	self._keys[#self._keys].Cut = true
end

-- Power 0.2 = a tick, 1 = the pop, 2 = the biggest moment of a secret
function HatchCamera.Shake(self: HatchCamera, at: number, power: number, seconds: number)
	table.insert(
		self._shakes,
		{ At = at, Power = math.clamp(power, 0, 2), Seconds = math.clamp(seconds, 0.05, 1.5) }
	)
end

local function hermite(a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return a * (2 * t3 - 3 * t2 + 1)
		+ ta * (t3 - 2 * t2 + t)
		+ b * (-2 * t3 + 3 * t2)
		+ tb * (t3 - t2)
end

local function slope(keys: { Key }, i: number, field: string): Vector3
	local before, after = keys[math.max(i - 1, 1)], keys[math.min(i + 1, #keys)]
	local span = after.At - before.At
	if span <= 0 or keys[i].Cut then
		return Vector3.zero
	end
	return ((after :: any)[field] - (before :: any)[field]) / span
end

function HatchCamera.ResetExtra(self: HatchCamera)
	self.AddEye = Vector3.zero
	self.AddTarget = Vector3.zero
	self.AddFov = 0
	self.Roll = 0
end

-- Reduced motion: the camera stands still and changes its place with cuts, not more often than HOLD_SECONDS. Only the
-- close-up of a hush may be shorter.
local function still(keys: { Key }, holds: { { From: number, To: number } }): { Key }
	local held: { [Key]: boolean } = {}
	for _, hold in holds do
		for _, key in keys do
			if key.At >= hold.From - HOLD_EARLY and key.At < hold.To - 0.05 then
				held[key] = true
				break
			end
		end
	end
	local out: { Key } = {}
	for i, key in keys do
		local after = keys[i + 1]
		if i > 1 and after and after.At - key.At < HOLD_SECONDS and not held[key] then
			continue
		end
		local copy = table.clone(key)
		copy.Cut = true
		table.insert(out, copy)
	end
	return out
end

local function blend(keys: { Key }, time: number): (Vector3, Vector3, number)
	local last = #keys
	if last == 0 then
		return Vector3.new(0, 3.2, -12), Vector3.new(0, 1.9, 0), DEFAULT_FOV
	end
	if time <= keys[1].At then
		return keys[1].Eye, keys[1].Target, keys[1].Fov
	end
	for i = 1, last - 1 do
		local a, b = keys[i], keys[i + 1]
		if time < b.At then
			if b.Cut then
				return a.Eye, a.Target, a.Fov
			end
			local span = b.At - a.At
			local t = (time - a.At) / span
			if b.Ease == "Flow" then
				return hermite(
					a.Eye,
					b.Eye,
					slope(keys, i, "Eye") * span,
					slope(keys, i + 1, "Eye") * span,
					t
				),
					hermite(
						a.Target,
						b.Target,
						slope(keys, i, "Target") * span,
						slope(keys, i + 1, "Target") * span,
						t
					),
					a.Fov + (b.Fov - a.Fov) * t
			end
			local alpha = HatchEase[b.Ease](t)
			return a.Eye:Lerp(b.Eye, alpha),
				a.Target:Lerp(b.Target, alpha),
				a.Fov + (b.Fov - a.Fov) * alpha
		end
	end
	return keys[last].Eye, keys[last].Target, keys[last].Fov
end

function HatchCamera.Evaluate(self: HatchCamera, time: number): (CFrame, number)
	if not self._isSorted then
		table.sort(self._keys, function(a: Key, b: Key)
			return if a.At ~= b.At then a.At < b.At else a.Index < b.Index
		end)
		if self.Reduced then
			self._keys = still(self._keys, self._holds)
		end
		self._isSorted = true
	end
	local eye, target, fov = blend(self._keys, time)
	eye += self.AddEye
	target += self.AddTarget
	if (target - eye).Magnitude < 0.01 then
		target = eye + Vector3.zAxis
	end
	local cf = CFrame.lookAt(eye, target)
	if self.Reduced then
		return cf, fov
	end
	local amount = 0
	for _, shake in self._shakes do
		local elapsed = time - shake.At
		if elapsed >= 0 and elapsed < shake.Seconds then
			amount = math.max(amount, shake.Power * (1 - elapsed / shake.Seconds) ^ 2)
		end
	end
	if amount > 0 and self.CanShake then
		cf *= CFrame.new(
			math.sin(time * 71) * amount * 0.16,
			math.sin(time * 83 + 1.7) * amount * 0.13,
			0
		) * CFrame.Angles(0, 0, math.sin(time * 59 + 0.6) * amount * 0.022)
	end
	return cf * CFrame.Angles(0, 0, self.Roll), fov + self.AddFov
end

function HatchCamera.Fit(fov: number, aspect: number): number
	if aspect >= DESIGN_ASPECT then
		return math.clamp(fov, 5, MAX_FOV)
	end
	local half = math.tan(math.rad(fov) / 2) * DESIGN_ASPECT / math.max(aspect, 0.3)
	local wide = math.deg(math.atan(half)) * 2
	if wide > NARROW_FROM then
		local room = NARROW_MOST - NARROW_FROM
		wide = NARROW_FROM + room * (1 - math.exp((NARROW_FROM - wide) / room))
	end
	return math.max(wide, 5)
end

return HatchCamera
