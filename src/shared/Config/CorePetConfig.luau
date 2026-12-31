--!strict
-- Written by eggs/_base/tools/pets_to_config.py from eggs/briefs.json. Change the plan, not this file.

export type CorePet = {
	Name: string,
	-- Out of 1,000 for the whole egg
	Weight: number,
	CashMultiplier: number,
}

local CorePetConfig: { [string]: { CorePet } } = {
	Common = {
		{ Name = "Cloud Bunny", Weight = 340, CashMultiplier = 1 },
		{ Name = "Snooze Pup", Weight = 260, CashMultiplier = 1 },
		{ Name = "Dew Duck", Weight = 200, CashMultiplier = 1 },
		{ Name = "Mallow Hamster", Weight = 130, CashMultiplier = 1.25 },
		{ Name = "Toaster Rabbit", Weight = 62, CashMultiplier = 2 },
		{ Name = "Counting Sheep", Weight = 8, CashMultiplier = 6 },
	},
	Rare = {
		{ Name = "Moss Hopper", Weight = 330, CashMultiplier = 1 },
		{ Name = "Mint Rabbit", Weight = 270, CashMultiplier = 1 },
		{ Name = "Taco Armadillo", Weight = 190, CashMultiplier = 1.1 },
		{ Name = "Pizza Ray", Weight = 128, CashMultiplier = 1.15 },
		{ Name = "Boba Otter", Weight = 75, CashMultiplier = 2 },
		{ Name = "Emerald Ear", Weight = 7, CashMultiplier = 6 },
	},
	Festive = {
		{ Name = "Snowball Bunny", Weight = 205, CashMultiplier = 1 },
		{ Name = "Gingerbread Hopper", Weight = 180, CashMultiplier = 1 },
		{ Name = "Jingle Mouse", Weight = 155, CashMultiplier = 1 },
		{ Name = "Workshop Squirrel", Weight = 135, CashMultiplier = 1 },
		{ Name = "Grumpy Fir", Weight = 120, CashMultiplier = 1.1 },
		{ Name = "Candy Cane Flamingo", Weight = 90, CashMultiplier = 1.3 },
		{ Name = "Lantern Reindeer", Weight = 68, CashMultiplier = 1.5 },
		{ Name = "Choo Choo Cub", Weight = 41, CashMultiplier = 1.9 },
		{ Name = "Santa Patrik", Weight = 6, CashMultiplier = 6 },
	},
	Epic = {
		{ Name = "Volt Hare", Weight = 350, CashMultiplier = 1 },
		{ Name = "Cyber Raccoon", Weight = 270, CashMultiplier = 1.05 },
		{ Name = "Thunder Bison", Weight = 190, CashMultiplier = 1.1 },
		{ Name = "Shuriken Bat", Weight = 120, CashMultiplier = 1.2 },
		{ Name = "RGB Gamer Sloth", Weight = 65, CashMultiplier = 1.9 },
		{ Name = "DJ Phonk Rabbit", Weight = 5, CashMultiplier = 6 },
	},
	Brainrot = {
		{ Name = "Baguette Goose", Weight = 170, CashMultiplier = 1 },
		{ Name = "Cha-Cha Cactus", Weight = 150, CashMultiplier = 1 },
		{ Name = "Spaghetti Poodle", Weight = 135, CashMultiplier = 1 },
		{ Name = "Traffic Cone Pony", Weight = 125, CashMultiplier = 1 },
		{ Name = "Office Boss Crab", Weight = 118, CashMultiplier = 1.1 },
		{ Name = "Rizz Lizard", Weight = 112, CashMultiplier = 1.1 },
		{ Name = "Sigma Llama", Weight = 85, CashMultiplier = 1.3 },
		{ Name = "Ramen Jellyfish", Weight = 62, CashMultiplier = 1.5 },
		{ Name = "Bonk Patrik", Weight = 38, CashMultiplier = 2 },
		{ Name = "Definitely Human", Weight = 5, CashMultiplier = 6 },
	},
	Legendary = {
		{ Name = "Gold Chain Bulldog", Weight = 380, CashMultiplier = 1 },
		{ Name = "Pharaoh Camel", Weight = 300, CashMultiplier = 1.05 },
		{ Name = "24K Drip Croc", Weight = 200, CashMultiplier = 1.1 },
		{ Name = "Samurai Beetle", Weight = 80, CashMultiplier = 1.5 },
		{ Name = "Solar Patrik", Weight = 36, CashMultiplier = 2.5 },
		{ Name = "Sunburst King", Weight = 4, CashMultiplier = 6 },
	},
	Creator = {
		{ Name = "Reaction Parrot", Weight = 190, CashMultiplier = 1 },
		{ Name = "Hype Meerkat", Weight = 170, CashMultiplier = 1 },
		{ Name = "Unboxing Hedgehog", Weight = 155, CashMultiplier = 1 },
		{ Name = "Prank Monkey", Weight = 140, CashMultiplier = 1.05 },
		{ Name = "Doodle Chameleon", Weight = 125, CashMultiplier = 1.1 },
		{ Name = "All-Nighter Panda", Weight = 94, CashMultiplier = 1.25 },
		{ Name = "Ragequit Rhino", Weight = 75, CashMultiplier = 1.5 },
		{ Name = "Giveaway Elephant", Weight = 47, CashMultiplier = 2 },
		{ Name = "Livestream Octopus", Weight = 4, CashMultiplier = 6 },
	},
	Mythic = {
		{ Name = "Marble Minotaur", Weight = 400, CashMultiplier = 1 },
		{ Name = "Crystal Gargoyle", Weight = 300, CashMultiplier = 1.05 },
		{ Name = "Prism Jackalope", Weight = 190, CashMultiplier = 1.1 },
		{ Name = "Kapustochka Hydra", Weight = 72, CashMultiplier = 1.6 },
		{ Name = "Sigma Patrik Prime", Weight = 35, CashMultiplier = 2.5 },
		{ Name = "Spectrum Genie", Weight = 3, CashMultiplier = 6 },
	},
	Cosmic = {
		{ Name = "Comet Corgi", Weight = 410, CashMultiplier = 1 },
		{ Name = "Moon Rabbit", Weight = 300, CashMultiplier = 1.05 },
		{ Name = "Astral Kapustochka", Weight = 180, CashMultiplier = 1.1 },
		{ Name = "Nebula Empress", Weight = 72, CashMultiplier = 1.6 },
		{ Name = "Galaxy Patrik", Weight = 35, CashMultiplier = 2.5 },
		{ Name = "Multiverse King", Weight = 3, CashMultiplier = 6 },
	},
}

return table.freeze(CorePetConfig)
