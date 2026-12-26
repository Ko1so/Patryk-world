--!strict

-- Launch & community Promo Codes (100% English deadpan Patrik responses per docs/PATRYK_STUDY.md)

export type PromoCodeDef = {
	Code: string,
	RewardCoins: number,
	SpeedBoostMultiplier: number?,
	SpeedBoostDuration: number?,
	RewardSummary: string,
	PatrikQuote: string,
}

local codeList: { PromoCodeDef } = {
	table.freeze({
		Code = "PATRIK",
		RewardCoins = 300,
		SpeedBoostMultiplier = nil,
		SpeedBoostDuration = nil,
		RewardSummary = "+300 Coins",
		PatrikQuote = "*slow blink* Code accepted. Take coins.",
	}),
	table.freeze({
		Code = "KAPUSTOCHKA",
		RewardCoins = 450,
		SpeedBoostMultiplier = nil,
		SpeedBoostDuration = nil,
		RewardSummary = "+450 Coins",
		PatrikQuote = "Crunchy code. *tiny paw twitch* Acceptable.",
	}),
	table.freeze({
		Code = "PHONK",
		RewardCoins = 350,
		SpeedBoostMultiplier = 1.25,
		SpeedBoostDuration = 20,
		RewardSummary = "+350 Coins & 20s Phonk Speed Boost",
		PatrikQuote = "Bass up. Speed up. ...Still standing.",
	}),
	table.freeze({
		Code = "SPEEDRUN4",
		RewardCoins = 500,
		SpeedBoostMultiplier = nil,
		SpeedBoostDuration = nil,
		RewardSummary = "+500 Coins",
		PatrikQuote = "Run faster. Do not stop.",
	}),
	table.freeze({
		Code = "MIRROR2026",
		RewardCoins = 750,
		SpeedBoostMultiplier = nil,
		SpeedBoostDuration = nil,
		RewardSummary = "+750 Coins",
		PatrikQuote = "...You found the mirror code. Good.",
	}),
}

local byCode: { [string]: PromoCodeDef } = {}
for _, def in codeList do
	byCode[def.Code] = def
end

local PromoCodes = {
	List = table.freeze(codeList),
	ByCode = table.freeze(byCode),
}

function PromoCodes.GetByCode(code: string): PromoCodeDef?
	return byCode[code]
end

return table.freeze(PromoCodes)
