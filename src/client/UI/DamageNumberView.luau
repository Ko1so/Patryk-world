--!strict

type DamageSlot = {
	Part: BasePart,
	Gui: BillboardGui,
	Label: TextLabel,
	Stroke: UIStroke,
	Active: boolean,
	Elapsed: number,
	Duration: number,
	StartPos: Vector3,
	Velocity: Vector3,
}

local POOL_SIZE = 12
local DEFAULT_DURATION = 0.75
local NORMAL_COLOR = Color3.fromRGB(255, 255, 255)
local CRIT_COLOR = Color3.fromRGB(255, 210, 55)

local folder: Folder? = nil
local pool: { DamageSlot } = {}
local nextIndex = 1
local rng = Random.new()

local DamageNumberView = {}

function DamageNumberView.Init()
	if folder then
		return
	end

	local container = Instance.new("Folder")
	container.Name = "_PatrykDamageNumbers"
	container.Parent = workspace.CurrentCamera or workspace
	folder = container

	table.clear(pool)
	for i = 1, POOL_SIZE do
		local anchor = Instance.new("Part")
		anchor.Name = "DmgAnchor_" .. tostring(i)
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CFrame = CFrame.new(0, -500, 0)
		anchor.Parent = container

		local bb = Instance.new("BillboardGui")
		bb.Name = "DmgBillboard"
		bb.Size = UDim2.fromOffset(110, 44)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.Enabled = false
		bb.Parent = anchor

		local label = Instance.new("TextLabel")
		label.Name = "ValueLabel"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = NORMAL_COLOR
		label.Text = ""
		label.Parent = bb

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(20, 20, 30)
		stroke.Thickness = 2.5
		stroke.Parent = label

		table.insert(pool, {
			Part = anchor,
			Gui = bb,
			Label = label,
			Stroke = stroke,
			Active = false,
			Elapsed = 0,
			Duration = DEFAULT_DURATION,
			StartPos = Vector3.zero,
			Velocity = Vector3.new(0, 6, 0),
		})
	end
end

function DamageNumberView.Spawn(worldPos: Vector3, amount: number, isCrit: boolean?)
	if #pool == 0 then
		return
	end

	local slot = pool[nextIndex]
	nextIndex = (nextIndex % #pool) + 1

	local bigHit = isCrit == true or amount >= 50
	local rounded = math.max(1, math.round(amount))

	slot.Active = true
	slot.Elapsed = 0
	slot.Duration = if bigHit then 0.9 else DEFAULT_DURATION
	slot.StartPos = worldPos
		+ Vector3.new(
			rng:NextNumber(-1.5, 1.5),
			rng:NextNumber(0.5, 2.0),
			rng:NextNumber(-1.5, 1.5)
		)
	slot.Velocity = Vector3.new(
		rng:NextNumber(-2.5, 2.5),
		if bigHit then 9.5 else 7.0,
		rng:NextNumber(-2.5, 2.5)
	)

	slot.Part.CFrame = CFrame.new(slot.StartPos)
	slot.Label.Text = if bigHit
		then string.format("-%d!", rounded)
		else string.format("-%d", rounded)
	slot.Label.TextColor3 = if bigHit then CRIT_COLOR else NORMAL_COLOR
	slot.Label.TextTransparency = 0
	slot.Stroke.Transparency = 0
	slot.Gui.Size = if bigHit then UDim2.fromOffset(135, 54) else UDim2.fromOffset(105, 42)
	slot.Gui.Enabled = true
end

function DamageNumberView.Step(dt: number)
	for i = 1, #pool do
		local slot = pool[i]
		if not slot.Active then
			continue
		end

		slot.Elapsed += dt
		local t = slot.Elapsed / slot.Duration
		if t >= 1 then
			slot.Active = false
			slot.Gui.Enabled = false
			continue
		end

		local easeOut = 1 - (1 - t) * (1 - t)
		local pos = slot.StartPos + slot.Velocity * (easeOut * 0.85)
		slot.Part.CFrame = CFrame.new(pos)

		local fade = if t > 0.55 then (t - 0.55) / 0.45 else 0
		slot.Label.TextTransparency = fade
		slot.Stroke.Transparency = fade
	end
end

function DamageNumberView.Destroy()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(pool)
end

return DamageNumberView
