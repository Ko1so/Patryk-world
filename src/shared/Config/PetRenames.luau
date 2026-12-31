--!strict
-- Written by eggs/_base/tools/pets_to_config.py from eggs/briefs.json. Change the plan, not this file.
-- M18 gave some pets a new name and a new body. Saves keep the old name, so it is changed when a profile loads.

local NEW_NAMES: { [string]: string } = {
	["24K Drip Hare"] = "24K Drip Croc",
	["Ballerina Capuchina"] = "Cha-Cha Cactus",
	["Black Hole Bunny"] = "Comet Corgi",
	["Boba Tea Bunny"] = "Boba Otter",
	["Bombardiro Rabbit"] = "Traffic Cone Pony",
	["Candy Cane Rabbit"] = "Candy Cane Flamingo",
	["Cappuccino Assassino"] = "Ramen Jellyfish",
	["CaseHop"] = "Unboxing Hedgehog",
	["Chronos Rabbit"] = "Moon Rabbit",
	["Cyber Cottontail"] = "Cyber Raccoon",
	["Dew Hop"] = "Dew Duck",
	["Elf Helper Bunny"] = "Workshop Squirrel",
	["Flamingo Hare"] = "Prank Monkey",
	["Frosty Snow Bunny"] = "Snowball Bunny",
	["GigaChad Patrik"] = "Marble Minotaur",
	["Gold Chain Bunny"] = "Gold Chain Bulldog",
	["Grimace Shake Bunny"] = "Definitely Human",
	["Grinchy Hare"] = "Grumpy Fir",
	["Huge Kapustochka Emperor"] = "Huge Banquet Kapustochka",
	["IShowHop"] = "Hype Meerkat",
	["Jingle Bell Cottontail"] = "Jingle Mouse",
	["Jynxzi Hare"] = "Ragequit Rhino",
	["Kai Hopnat"] = "All-Nighter Panda",
	["Kapustochka God"] = "Kapustochka Hydra",
	["KreekHop"] = "Livestream Octopus",
	["Marshmallow Bunny"] = "Mallow Hamster",
	["MrFeast Bunny"] = "Giveaway Elephant",
	["Ninja Shadow Hare"] = "Shuriken Bat",
	["Ohio Boss Bunny"] = "Office Boss Crab",
	["PewDieHare"] = "Reaction Parrot",
	["Pharaoh Bunny"] = "Pharaoh Camel",
	["Phonk DJ Dog"] = "Boombox Dachshund",
	["Pizza Slice Bunny"] = "Pizza Ray",
	["Polar Express Bunny"] = "Choo Choo Cub",
	["Prismatic Hare"] = "Prism Jackalope",
	["Puff Hare"] = "Snooze Pup",
	["RGB Gamer Bunny"] = "RGB Gamer Sloth",
	["Rizzler Cottontail"] = "Rizz Lizard",
	["Rudolph Hare"] = "Lantern Reindeer",
	["Samurai Rabbit"] = "Samurai Beetle",
	["Sigma Mewing Hare"] = "Sigma Llama",
	["Sketchy Bunny"] = "Doodle Chameleon",
	["Skibidi Bunny"] = "Baguette Goose",
	["Sleepy Cottontail"] = "Counting Sheep",
	["Tachyon Overlord"] = "Crystal Gargoyle",
	["Taco Hare"] = "Taco Armadillo",
	["Thunder Bunny"] = "Thunder Bison",
	["Tralalero Hare"] = "Spaghetti Poodle",
	["Triple Choco Snail"] = "Triple Choco Moose",
	["Tung Tung Patrik"] = "Bonk Patrik",
	["Ultra Instinct Bunny"] = "Spectrum Genie",
}

local PetRenames = {}

-- "Golden Puff Hare" -> "Golden Snooze Pup". Names without a new one come back unchanged.
function PetRenames.Current(petName: string): string
	if NEW_NAMES[petName] then
		return NEW_NAMES[petName]
	end
	local from = string.find(petName, " ", 1, true)
	while from do
		local new = NEW_NAMES[string.sub(petName, from + 1)]
		if new then
			return string.sub(petName, 1, from) .. new
		end
		from = string.find(petName, " ", from + 1, true)
	end
	return petName
end

PetRenames.NewNames = table.freeze(NEW_NAMES)

return table.freeze(PetRenames)
