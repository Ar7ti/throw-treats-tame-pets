--!strict
-- What the two upgrade signs of a plot say ("the slots sign / the dumbbell price is
-- unclear"). Pure and Lune-tested; Controllers/PlotSlotShop and Controllers/PlotPresentation only draw it.
-- UpgradeSigns.Hint(touch, holdSeconds, key, texts) -> "HOLD E" / "PRESS E" / the touch text
-- UpgradeSigns.CanPay(cash, price) -> may the owner pay it (unknown cash = yes: never red before data arrives)
-- UpgradeSigns.Slots(slots, cap, price, cash) -> the slot board (Config/Plot.SlotShop: attributes PlotSlots,
-- PlotSlotsMax, SlotPrice with 0 = MAX)
-- UpgradeSigns.Dumbbell(tier, cash, power?) -> the BUY sign of the owner's NEXT dumbbell tier (MAX at the last);
-- the XP / rep numbers = Logic/Dumbbells.PerRep at the owner's Power (the top tier's floor included)
-- (tap-to-buy cards, Config/UpgradeSigns): both signs also carry
-- State "Buy" (green: a tap buys) | "Short" (red: a tap says what is missing) | "Max" (grey MAX), and
-- Title / Level / LevelLine ("Level 2 > Level 3", "Level 11 - MAX") / Sub (what the next level gives) / PriceValue;
-- UpgradeSigns.State(max, canPay), UpgradeSigns.Missing(cash, price) -> cash still missing (0 when enough or
-- unknown), UpgradeSigns.ShortText(cash, price) -> "Need $X more" (the server's toast on a short tap).
local Config = require("../Config/UpgradeSigns")
local Dumbbells = require("../Config/Dumbbells")
local DumbbellLogic = require("./Dumbbells")
local Format = require("./Format")
local Plot = require("../Config/Plot")

local UpgradeSigns = {}

local Texts = Config.Texts

export type HintTexts = { Hold: string, Press: string, Touch: string }

export type State = "Buy" | "Short" | "Max"

export type SlotSign = {
	Known: boolean, -- false until the server published the owner's slots
	Count: string, -- "5 / 15"
	Max: boolean,
	Price: string, -- "$1K", "" at MAX or unknown
	CanPay: boolean,
	State: State,
	Title: string,
	Level: number, -- 1 with the start slots, +1 per slot bought with cash (0 = not published yet)
	LevelLine: string, -- "Level 1 > Level 2", "Level 11 - MAX", "" while unknown
	Sub: string, -- "5 > 6 pet slots", "15 pet slots" at MAX, "" while unknown
	PriceValue: number, -- 0 at MAX or unknown
}

export type DumbbellSign = {
	Max: boolean,
	Name: string, -- the next tier's name, "" at MAX
	Price: string, -- "$300", Signs.MaxText at MAX
	Gain: string, -- "+20 -> +90 XP / rep", "" at MAX
	CanPay: boolean,
	State: State,
	Title: string,
	Level: number, -- the owner's tier index
	LevelLine: string,
	Sub: string, -- = Gain; "+N XP / rep" of the last tier at MAX
	PriceValue: number,
}

local function number(value: any): number?
	return if type(value) == "number" and value == value then value else nil
end

local function fill(text: string, now: any, nextValue: any): string
	local out = string.gsub(text, "{now}", tostring(now))
	out = string.gsub(out, "{next}", tostring(nextValue))
	return out
end

local function levelLine(level: number, max: boolean): string
	return if max then fill(Texts.MaxLine, level, "") else fill(Texts.LevelLine, level, level + 1)
end

function UpgradeSigns.Hint(touch: boolean, holdSeconds: number, key: string, texts: HintTexts): string
	if touch then
		return texts.Touch
	end
	local text = if holdSeconds > 0 then texts.Hold else texts.Press
	return (string.gsub(text, "{key}", key))
end

function UpgradeSigns.CanPay(cash: any, price: number): boolean
	local have = number(cash)
	return have == nil or have >= price
end

function UpgradeSigns.State(max: boolean, canPay: boolean): State
	return if max then "Max" elseif canPay then "Buy" else "Short"
end

-- Cash still missing for `price` (0 when the cash covers it or is not known yet).
function UpgradeSigns.Missing(cash: any, price: number): number
	local have = number(cash)
	if have == nil or have >= price then
		return 0
	end
	return price - have
end

function UpgradeSigns.ShortText(cash: any, price: number): string
	return (string.gsub(Texts.Short, "{amount}", Format.Cash(UpgradeSigns.Missing(cash, price))))
end

function UpgradeSigns.Slots(slots: any, cap: any, price: any, cash: any): SlotSign
	local n, m, p = number(slots), number(cap), number(price)
	if not n or not m or not p then
		return {
			Known = false,
			Count = `- / {Plot.MaxSlots}`,
			Max = false,
			Price = "",
			CanPay = true,
			State = "Buy",
			Title = Texts.SlotsTitle,
			Level = 0,
			LevelLine = "",
			Sub = "",
			PriceValue = 0,
		}
	end
	local max = p <= 0
	local canPay = max or UpgradeSigns.CanPay(cash, p)
	-- slots bought with cash = N - the start slots - the pass bonus (the pass raises M past MaxSlots)
	local level = math.max(0, n - Plot.StartSlots - math.max(0, m - Plot.MaxSlots)) + 1
	return {
		Known = true,
		Count = `{n} / {m}`,
		Max = max,
		Price = if max then "" else Format.Cash(p),
		CanPay = canPay,
		State = UpgradeSigns.State(max, canPay),
		Title = Texts.SlotsTitle,
		Level = level,
		LevelLine = levelLine(level, max),
		Sub = if max then fill(Texts.SlotsMaxSub, n, "") else fill(Texts.SlotsSub, n, n + 1),
		PriceValue = if max then 0 else p,
	}
end

function UpgradeSigns.Dumbbell(tier: any, cash: any, power: any?): DumbbellSign
	local _, index = Dumbbells.Get(tier)
	local nextTier = Dumbbells.Next(tier)
	if not nextTier then
		return {
			Max = true,
			Name = "",
			Price = Dumbbells.Signs.MaxText,
			Gain = "",
			CanPay = true,
			State = "Max",
			Title = Texts.DumbbellTitle,
			Level = index,
			LevelLine = levelLine(index, true),
			Sub = string.format(Dumbbells.Rack.GainText, Format.Xp(Dumbbells.Xp(DumbbellLogic.PerRep(index, power)))),
			PriceValue = 0,
		}
	end
	local gain =
		string.gsub(Dumbbells.Signs.GainFormat, "{now}", Format.Xp(Dumbbells.Xp(DumbbellLogic.PerRep(index, power))))
	gain = string.gsub(gain, "{next}", Format.Xp(Dumbbells.Xp(DumbbellLogic.PerRep(index + 1, power))))
	local canPay = UpgradeSigns.CanPay(cash, nextTier.Price)
	return {
		Max = false,
		Name = nextTier.Name,
		Price = Format.Cash(nextTier.Price),
		Gain = gain,
		CanPay = canPay,
		State = UpgradeSigns.State(false, canPay),
		Title = Texts.DumbbellTitle,
		Level = index,
		LevelLine = levelLine(index, false),
		Sub = gain,
		PriceValue = nextTier.Price,
	}
end

return UpgradeSigns
