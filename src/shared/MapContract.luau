--!strict
-- The names every map must use. See docs/MAP_CONTRACT.md for how to build a map.

local MapContract = {
	-- Folder in ServerStorage holding all map models.
	MapsFolder = "Maps",
	-- Name of the loaded map's clone in Workspace.
	ActiveMapName = "ActiveMap",

	Folders = {
		Geometry = "Geometry",
		Spawns = "Spawns",
		FireNodes = "FireNodes",
		FireOrigins = "FireOrigins",
		Exits = "Exits",
		Doors = "Doors",
		AlarmPoints = "AlarmPoints",
		Extinguishers = "Extinguishers",
		Elevators = "Elevators",
		Belongings = "Belongings",
		AssemblyPoint = "AssemblyPoint",
	},

	-- Folders a map cannot work without.
	Required = { "Geometry", "Spawns", "FireNodes", "FireOrigins", "AssemblyPoint" },

	-- Child names inside a door model.
	DoorPanel = "Panel",
	DoorHinge = "Hinge",

	-- Part name inside the AssemblyPoint folder.
	AssemblyZone = "Zone",

	Attributes = {
		Flammability = "Flammability", -- number, on FireNodes (default 1)
		Blockable = "Blockable", -- bool, on Exits
		FireDoor = "FireDoor", -- bool, on door models
		StartsOpen = "StartsOpen", -- bool, on door models
		DisplayName = "DisplayName", -- string, on the map model
	},
}

return MapContract
