--!strict
-- Lane C (JUOKSU Client): DropInSlide path math (M12-15)
-- Pure geometry & timing for the automatic slide down DropInRamp. MovementController drives it.
--   Path = straight line down the ramp + rounded corner onto the flat EntryLaunchPlaza,
--   so neither the Sky-Drop landing nor the hand-off to the player has a kink in it.

export type SlidePath = {
	Top: Vector3,
	CornerIn: Vector3,
	Corner: Vector3,
	CornerOut: Vector3,
	Direction: Vector3, -- down the ramp
	RampLength: number,
	CornerLength: number,
	EntrySpeed: number,
	Acceleration: number,
	Duration: number,
}

local TOP_INSET_STUDS = 5 -- land on the ramp, not on its edge
local CORNER_RADIUS_STUDS = 8
local FALLBACK_DIRECTION = Vector3.new(0, 0, -1)

local DropInSlide = {}

-- rampStart / rampEnd are on the ramp surface; rootHeight is the root's height above that surface
function DropInSlide.Create(
	rampStart: Vector3,
	rampEnd: Vector3,
	rootHeight: number,
	entrySpeed: number,
	exitSpeed: number
): SlidePath
	local lift = Vector3.new(0, rootHeight, 0)
	local along = rampEnd - rampStart
	local direction = if along.Magnitude > 1e-3 then along.Unit else FALLBACK_DIRECTION
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local forward = if flat.Magnitude > 1e-3 then flat.Unit else FALLBACK_DIRECTION

	local top = rampStart + direction * TOP_INSET_STUDS + lift
	local corner = rampEnd + lift
	local cornerIn = corner - direction * CORNER_RADIUS_STUDS
	local cornerOut = corner + forward * CORNER_RADIUS_STUDS

	local rampLength = math.max(0, (cornerIn - top):Dot(direction))
	-- Standard quadratic Bezier estimate: between its chord and its control polygon
	local cornerLength = (2 * (cornerOut - cornerIn).Magnitude + 2 * CORNER_RADIUS_STUDS) / 3
	local entry = math.max(1, entrySpeed)
	local duration = 2 * (rampLength + cornerLength) / (entry + math.max(1, exitSpeed))

	return {
		Top = top,
		CornerIn = cornerIn,
		Corner = corner,
		CornerOut = cornerOut,
		Direction = direction,
		RampLength = rampLength,
		CornerLength = cornerLength,
		EntrySpeed = entry,
		Acceleration = (exitSpeed - entry) / duration,
		Duration = duration,
	}
end

-- Returns root position, unit travel direction and speed at `elapsed` seconds into the slide
function DropInSlide.Sample(path: SlidePath, elapsed: number): (Vector3, Vector3, number)
	local t = math.clamp(elapsed, 0, path.Duration)
	local distance = path.EntrySpeed * t + 0.5 * path.Acceleration * t * t
	local speed = path.EntrySpeed + path.Acceleration * t
	if distance <= path.RampLength then
		return path.Top + path.Direction * distance, path.Direction, speed
	end

	local u = math.clamp((distance - path.RampLength) / path.CornerLength, 0, 1)
	local a = path.CornerIn:Lerp(path.Corner, u)
	local b = path.Corner:Lerp(path.CornerOut, u)
	return a:Lerp(b, u), (b - a).Unit, speed
end

return table.freeze(DropInSlide)
