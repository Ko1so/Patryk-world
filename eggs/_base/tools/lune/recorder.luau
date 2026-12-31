--!strict
-- The offline HatchTypes.Backend. Behaves like HatchStage.luau (same particle rules, same quality rules) but writes
-- everything down. Capture() returns what is on screen right now.
local roblox = require("@lune/roblox")
local Env = require("./env")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local GONE = 0.99
local LN2 = math.log(2)

local Recorder = {}
Recorder.__index = Recorder

function Recorder.new(options)
	local self = setmetatable({
		Time = 0,
		Particles = {},
		Events = {},
		Items = {},
		Lights = {},
		Rays = {},
		Look = nil,
		CamCF = CFrame.identity,
		Fov = 40,
		CardAt = nil,
		FlashNow = nil,
		CaptionNow = nil,
		CounterNow = nil,
		Sun = nil,
		BurstCount = 0,
		PeakBurst = 0,
		Born = 0,
		IsCapturing = false,
		_rng = Env.Random.new(4711),
		_owed = {},
	}, Recorder)

	local function event(kind, text, extra)
		table.insert(self.Events, { Time = self.Time, Kind = kind, Text = text, Extra = extra })
	end

	self.Backend = {
		Reduced = options.Reduced,
		Quality = options.Quality,
		NewModel = function(def)
			return { Def = def }
		end,
		NewBlock = function(spec)
			return { Spec = spec }
		end,
		Apply = function(puppet)
			if not self.IsCapturing or self.IsGame then
				return
			end
			local spec = puppet.Handle.Spec
			for i, mesh in puppet.Def.Meshes do
				local alpha = puppet.OutAlpha[i]
				if alpha < GONE then
					table.insert(self.Items, {
						Name = if spec then spec.Shape or "Block" else mesh.Name,
						Kind = if spec then spec.Material or "Plastic" else mesh.Kind,
						CF = puppet.OutCF[i],
						Size = puppet.OutSize[i],
						Color = puppet.OutColor[i],
						Alpha = alpha,
					})
				end
			end
		end,
		Burst = function(spec, cf, count)
			self.BurstCount += 1
			self.PeakBurst = math.max(self.PeakBurst, count)
			event("burst", `{count} {spec.Texture}`)
			for _ = 1, count do
				self:_emit(spec, cf, self.Time)
			end
		end,
		NewStream = function(stream)
			self._owed[stream] = 0
			return true
		end,
		ApplyStream = function(stream)
			if stream.On then
				local rate = if options.Quality <= 1 then stream.Rate * 0.5 else stream.Rate
				local owed = self._owed[stream] + rate * self.Dt
				while owed >= 1 do
					owed -= 1
					self:_emit(stream.Spec, stream.CF, self.Time)
				end
				self._owed[stream] = owed
			end
		end,
		NewLight = function(light)
			table.insert(self.Lights, light)
			return true
		end,
		ApplyLight = function() end,
		NewRays = function(rays)
			table.insert(self.Rays, rays)
			return true
		end,
		ApplyRays = function() end,
		ApplyLook = function(look)
			self.Look = look
		end,
		ApplySun = function(sun)
			self.Sun = sun
		end,
		-- The line around the black shape is a Highlight in the game; here only the glowing rim can be seen
		Outline = function(puppet, color)
			event("outline", if color then puppet.Def.Name else "off")
		end,
		Counter = function(counter)
			if counter and not self.CounterNow then
				event("counter", "begins")
			end
			self.CounterNow = if counter then table.clone(counter) else nil
		end,
		Flash = function(color, strength, fade)
			event("flash", `{math.floor(strength * 100 + 0.5)} %`, strength)
			self.FlashNow = { At = self.Time, Color = color, Strength = strength, Fade = fade }
		end,
		Sound = function(name, _soundOptions, seconds)
			event("sound", name, seconds)
		end,
		Caption = function(text, color, seconds)
			event("caption", text, seconds)
			self.CaptionNow = { At = self.Time, Text = text, Color = color, Seconds = seconds }
		end,
		Card = function()
			event("card", "name card")
			self.CardAt = self.CardAt or self.Time
		end,
		Camera = function(cf, fov)
			self.CamCF, self.Fov = cf, fov
		end,
		Commit = function() end,
	}
	self.Dt = 1 / 60
	-- True while the picture shows the real game behind the pieces of the veil
	self.IsGame = false
	return self
end

-- What HatchStage.NewLayer is in the game: for the pieces of HatchVeil
function Recorder:NewLayer()
	return {
		NewModel = self.Backend.NewModel,
		NewBlock = self.Backend.NewBlock,
		Apply = function(puppet)
			local isGame = self.IsGame
			self.IsGame = false
			self.Backend.Apply(puppet)
			self.IsGame = isGame
		end,
		Commit = function() end,
		Destroy = function() end,
	}
end

-- A stand-in for the lobby behind the veil: its lawn, seen by a usual game camera
function Recorder:CaptureGame(camera, fov)
	self.CamCF, self.Fov = camera, fov
	table.insert(self.Items, {
		Name = "Block",
		Kind = "Plastic",
		CF = CFrame.new(0, -0.5, 0),
		Size = Vector3.new(900, 1, 900),
		Color = roblox.Color3.fromRGB(104, 186, 92),
		Alpha = 0,
	})
	local frame = self:Capture()
	frame.Particles, frame.Lights, frame.Rays = {}, {}, {}
	frame.Card, frame.Caption, frame.Counter, frame.Flash, frame.Look = false, nil, nil, nil, nil
	frame.Sun = { ClockTime = 14.4, SunPower = 2, Ambient = { 0.6, 0.6, 0.65 }, Real = 1, Dim = 0 }
	return frame
end

function Recorder:_emit(spec, cf, time)
	local rng = self._rng
	local spread = math.rad(spec.Spread or 180)
	local turn = CFrame.Angles(rng:NextNumber(-spread, spread), 0, 0)
		* CFrame.Angles(0, 0, rng:NextNumber(-spread, spread))
	local direction = (cf * turn).YVector
	local function pick(range)
		return rng:NextNumber(range[1], math.max(range[2] or range[1], range[1]))
	end
	self.Born += 1
	table.insert(self.Particles, {
		Spec = spec,
		Born = time,
		Life = pick(spec.Life),
		From = cf.Position,
		Speed = direction * pick(spec.Speed),
		Turn = rng:NextNumber(0, 360),
		Spin = rng:NextNumber(-1, 1) * (spec.Spin or 0),
	})
end

function Recorder:Begin(time, dt)
	self.Time, self.Dt = time, dt
	table.clear(self.Items)
	local kept = 0
	local list = self.Particles
	for i = 1, #list do
		local particle = list[i]
		if time - particle.Born < particle.Life then
			kept += 1
			list[kept] = particle
		end
	end
	for i = #list, kept + 1, -1 do
		list[i] = nil
	end
end

function Recorder:ClearParticles()
	table.clear(self.Particles)
end

local function along(values, a)
	if #values == 1 then
		return values[1]
	end
	local place = math.clamp(a, 0, 1) * (#values - 1)
	local i = math.min(math.floor(place), #values - 2)
	local low, high, f = values[i + 1], values[i + 2], place - i
	return if type(low) == "number" then low + (high - low) * f else low:Lerp(high, f)
end

local function short(value)
	return math.floor(value * 10000 + 0.5) / 10000
end

local function rgb(color)
	return { short(color.R), short(color.G), short(color.B) }
end

local function components(cf)
	local out = { cf:GetComponents() }
	for i, value in out do
		out[i] = short(value)
	end
	return out
end

function Recorder:Capture()
	local time = self.Time
	local items, particles, lights, rays = {}, {}, {}, {}
	for _, item in self.Items do
		local size = item.Size
		table.insert(items, {
			item.Name,
			item.Kind,
			components(item.CF),
			{ short(size.X), short(size.Y), short(size.Z) },
			rgb(item.Color),
			short(item.Alpha),
		})
	end
	for _, p in self.Particles do
		local spec, age = p.Spec, time - p.Born
		local a = age / p.Life
		-- Drag n: the speed halves n times per second
		local k = (spec.Drag or 0) * LN2
		local pull = spec.Accel or Vector3.zero
		local place = if k > 0.001
			then p.From + (p.Speed - pull / k) * ((1 - math.exp(-k * age)) / k) + pull * (age / k)
			else p.From + p.Speed * age + pull * (0.5 * age * age)
		local base = spec.Alpha or 0
		local alpha = if a < 0.6 then base else base + (1 - base) * (a - 0.6) / 0.4
		local size = along(spec.Size, a)
		if size > 0.01 and alpha < 0.995 and age >= 0 then
			table.insert(particles, {
				short(place.X),
				short(place.Y),
				short(place.Z),
				short(size),
				short(p.Turn + p.Spin * age),
				rgb(along(spec.Colors, a)),
				short(1 - alpha),
				spec.Texture,
				spec.Light or 1,
			})
		end
	end
	for _, light in self.Lights do
		if light.Power > 0.01 then
			local at = light.CF.Position
			table.insert(lights, {
				{ short(at.X), short(at.Y), short(at.Z) },
				rgb(light.Color),
				short(light.Power),
				short(light.Range),
			})
		end
	end
	for _, ray in self.Rays do
		if ray.Power > 0.01 then
			table.insert(rays, {
				CF = components(ray.CF),
				Color = rgb(ray.Color),
				Length = ray.Length,
				Width = ray.Width,
				Power = short(ray.Power),
				Turn = ray.Turn,
				Count = ray.Count,
			})
		end
	end
	local look = self.Look
	local flash, caption = nil, nil
	if self.FlashNow then
		local a = (time - self.FlashNow.At) / self.FlashNow.Fade
		if a >= 0 and a < 1 then
			flash = {
				self.FlashNow.Color.R,
				self.FlashNow.Color.G,
				self.FlashNow.Color.B,
				self.FlashNow.Strength * (1 - a) ^ 2,
			}
		end
	end
	if self.CaptionNow and time - self.CaptionNow.At < self.CaptionNow.Seconds then
		caption = { Text = self.CaptionNow.Text, Color = rgb(self.CaptionNow.Color) }
	end
	local counter = self.CounterNow
	local sun = self.Sun
	return {
		Time = short(time),
		Counter = counter and {
			Text = counter.Text,
			Color = rgb(counter.Color),
			Word = counter.Word,
			WordColor = rgb(counter.WordColor),
			Punch = short(counter.Punch),
			Alpha = short(counter.Alpha),
		},
		Sun = sun and {
			ClockTime = sun.ClockTime,
			SunPower = sun.SunPower,
			Ambient = rgb(sun.Ambient),
			Real = short(sun.Real),
			Dim = short(sun.Dim),
		},
		Items = items,
		Particles = particles,
		Lights = lights,
		Rays = rays,
		Camera = components(self.CamCF),
		Fov = short(self.Fov),
		Look = look and {
			Bloom = look.Bloom,
			Tint = rgb(look.Tint),
			Brightness = look.Brightness,
			Contrast = look.Contrast,
			Saturation = look.Saturation,
		},
		Flash = flash,
		Caption = caption,
		Card = self.CardAt ~= nil,
	}
end

return Recorder
