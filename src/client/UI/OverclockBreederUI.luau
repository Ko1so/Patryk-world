--!strict
-- [M15 DEV 3] Overclock Breeder screen (Order = 73): evolve one pet Normal -> Cosmic Prismatic (20x).
-- OverclockBreederService validates and rolls; this screen only sends the target and the fuel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local OverclockConfig = require(ConfigFolder:WaitForChild("OverclockConfig") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)
local Janitor = require(Shared:WaitForChild("Utils"):WaitForChild("Janitor") :: ModuleScript)
local MasteryUI = require(script.Parent:WaitForChild("MasteryUI") :: ModuleScript)
local MonetizationUi = require(script.Parent:WaitForChild("MonetizationUi") :: ModuleScript)
local OverclockLabKit = require(script.Parent:WaitForChild("OverclockLabKit") :: ModuleScript)
local Theme = require(script.Parent:WaitForChild("CartoonUiTheme") :: ModuleScript)

type Pet = OverclockLabKit.Pet
type HeaderView = {
	ShowPet: (pet: Pet?) -> (),
	Name: TextLabel,
	Step: TextLabel,
	Detail: TextLabel,
	Pity: TextLabel,
}

local HEADER_HEIGHT = 104
local PICTURE_SIZE = 90
local TEXT_LEFT = PICTURE_SIZE + 14
local MAX_FUEL_PETS = 60 -- same limit as OverclockBreederService

local janitor = Janitor.new()
local lab: OverclockLabKit.Lab? = nil
local headerView: HeaderView? = nil

local OverclockBreederUI = {
	Order = 73,
}

local function buildHeader(header: Frame)
	local card = MonetizationUi.Card(header, UDim2.new(1, -4, 1, -4), Theme.Palette.GoldTop)
	card.Position = UDim2.fromOffset(2, 2)
	local showPet = OverclockLabKit.CreatePicture(
		card,
		UDim2.fromOffset(PICTURE_SIZE, PICTURE_SIZE),
		UDim2.fromOffset(6, 4)
	)
	local nameLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, -TEXT_LEFT - 128, 0, 30),
		Position = UDim2.fromOffset(TEXT_LEFT, 6),
		TextSize = 24,
		AlignX = Enum.TextXAlignment.Left,
	})
	local pityBadge = OverclockLabKit.Badge(card, UDim2.fromOffset(112, 26), UDim2.new(1, -8, 0, 8))
	local stepLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, -TEXT_LEFT - 12, 0, 30),
		Position = UDim2.fromOffset(TEXT_LEFT, 38),
		TextSize = 22,
		AlignX = Enum.TextXAlignment.Left,
	})
	local detailLabel = MonetizationUi.Label(card, {
		Text = "",
		Size = UDim2.new(1, -TEXT_LEFT - 12, 0, 20),
		Position = UDim2.fromOffset(TEXT_LEFT, 71),
		TextSize = 15,
		Font = Theme.Fonts.Body,
		Color = Theme.Palette.TextSoft,
		AlignX = Enum.TextXAlignment.Left,
	})
	headerView = {
		ShowPet = showPet,
		Name = nameLabel,
		Step = stepLabel,
		Detail = detailLabel,
		Pity = pityBadge,
	}
end

local function refreshHeader(pet: Pet?)
	local view = headerView
	if not view then
		return
	end
	view.ShowPet(pet)
	if not pet then
		view.Name.Text = "Pick a pet to evolve"
		view.Step.Text = ""
		view.Detail.Text = ""
		view.Pity.Visible = false
		return
	end
	local current = OverclockLabKit.GetEvolution(pet)
	local nextEvolution = OverclockConfig.GetNextEvolution(current.Id)
	view.Name.Text = pet.Name
	view.Pity.Text = OverclockLabKit.PityText(pet.OverclockPity)
	view.Pity.Visible = nextEvolution ~= nil
	if not nextEvolution then
		view.Step.Text = "COSMIC PRISMATIC (20x MAX)"
		view.Step.TextColor3 = current.AccentColor
		view.Detail.Text = "Nothing left to prove."
		return
	end
	view.Step.Text = string.format(
		"%s %.1fx  →  %s %.1fx",
		current.DisplayName,
		current.Multiplier,
		nextEvolution.DisplayName,
		nextEvolution.Multiplier
	)
	view.Step.TextColor3 = nextEvolution.AccentColor
	local bonuses = OverclockLabKit.GetBreederBonuses()
	local details = {
		string.format("%.1fx more Cash/s", nextEvolution.Multiplier / current.Multiplier),
		string.format("fail adds +%d%% pity", math.floor(bonuses.PityGain * 100 + 0.5)),
	}
	if bonuses.CriticalChance > 0 then
		table.insert(
			details,
			string.format("%d%% critical", math.floor(bonuses.CriticalChance * 100 + 0.5))
		)
	end
	view.Detail.Text = table.concat(details, " · ")
end

local function getQuote(pet: Pet): OverclockLabKit.Quote
	local nextEvolution = OverclockConfig.GetNextEvolution(OverclockLabKit.GetEvolution(pet).Id)
	if not nextEvolution then
		return { Required = 1, Pity = 0, Blocked = "MAX EVOLUTION" }
	end
	return {
		Required = OverclockConfig.GetRequiredBreedFuel(
			pet.Rarity,
			nextEvolution.Id,
			OverclockLabKit.GetBreederBonuses().FuelDiscount
		),
		Pity = pet.OverclockPity or 0,
	}
end

local function onResult(raw: unknown)
	local window = lab
	if not window or typeof(raw) ~= "table" then
		return
	end
	local data = raw :: { [string]: any }
	local message = if typeof(data.Message) == "string" then data.Message else ""
	if data.Success ~= true then
		window.Resolve({ Kind = "Refused", Title = "NOT YET", Message = message })
	elseif data.RolledSuccess ~= true then
		window.Resolve({ Kind = "SafeFail", Title = "SAFE FAIL (+PITY!)", Message = message })
	elseif data.IsCritical == true then
		window.Resolve({ Kind = "Critical", Title = "CRITICAL OVERCLOCK!", Message = message })
	else
		window.Resolve({ Kind = "Success", Title = "SUCCESS!", Message = message })
	end
end

function OverclockBreederUI.Open()
	if lab then
		lab.Open()
	end
end

function OverclockBreederUI.Init()
	lab = OverclockLabKit.Create({
		GuiName = "PupuOverclockBreederGui",
		Title = "OVERCLOCK BREEDER",
		Icon = "Evolve",
		Tone = "Gold",
		DisplayOrder = 33,
		HeaderHeight = HEADER_HEIGHT,
		MaxFuelPets = MAX_FUEL_PETS,
		Guarantee = "TARGET PET NEVER BREAKS!",
		BuildHeader = buildHeader,
		RefreshHeader = refreshHeader,
		GetQuote = getQuote,
		Send = function(pet: Pet, fuel: OverclockLabKit.FuelPayload)
			Remotes.GetEvent(Remotes.EventNames.OverclockBreed):FireServer({
				PetUid = pet.Uid,
				FuelCash = fuel.FuelCash,
				FuelKapustochka = fuel.FuelKapustochka,
				FuelGoldenKapustochka = fuel.FuelGoldenKapustochka,
				SacrificeUids = fuel.SacrificeUids,
			})
		end,
		OpenMastery = MasteryUI.Open,
	})
end

function OverclockBreederUI.Start()
	task.spawn(OverclockLabKit.StartFeed)
	local remote = Remotes.WaitForEvent(Remotes.EventNames.OverclockBreedResult, 10)
	if remote then
		janitor:Add(remote.OnClientEvent:Connect(onResult))
	end
end

function OverclockBreederUI.Cleanup()
	janitor:Cleanup()
	if lab then
		lab.Cleanup()
		lab = nil
	end
	OverclockLabKit.Cleanup()
end

return table.freeze(OverclockBreederUI)
