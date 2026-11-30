--[[
	ValidateMap — run in Roblox Studio's Command Bar.
	Select your map Model (in ServerStorage.Maps), paste this file, press Enter.
	Prints a checklist of everything the game needs (see docs/MAP_CONTRACT.md).
]]

local Selection = game:GetService("Selection")

local REQUIRED = { "Geometry", "Spawns", "FireNodes", "FireOrigins", "AssemblyPoint" }
local OPTIONAL = { "Exits", "Doors", "AlarmPoints", "Extinguishers", "Elevators", "Belongings" }

local function countParts(folder)
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local map = Selection:Get()[1]
if not (map and map:IsA("Model")) then
	warn("Select the map Model first.")
	return
end

local problems = 0
local function bad(msg)
	problems += 1
	warn("  ✗ " .. msg)
end
local function good(msg)
	print("  ✓ " .. msg)
end

print(`=== Validating map "{map.Name}" ===`)

for _, name in REQUIRED do
	local folder = map:FindFirstChild(name)
	if folder then
		good(`{name}: {#folder:GetChildren()} children, {countParts(folder)} parts`)
	else
		bad(`Missing REQUIRED folder "{name}"`)
	end
end
for _, name in OPTIONAL do
	local folder = map:FindFirstChild(name)
	if folder then
		good(`{name}: {#folder:GetChildren()} children`)
	else
		print(`  - {name}: not used (optional)`)
	end
end

local assembly = map:FindFirstChild("AssemblyPoint")
if assembly and not assembly:FindFirstChild("Zone") then
	bad('AssemblyPoint needs a Part named "Zone"')
end

local nodes = map:FindFirstChild("FireNodes")
if nodes and countParts(nodes) < 10 then
	bad("Very few FireNodes. Use tools/GenerateFireNodes.luau")
end

local doors = map:FindFirstChild("Doors")
if doors then
	for _, door in doors:GetChildren() do
		local panel = door:FindFirstChild("Panel")
		local hinge = door:FindFirstChild("Hinge")
		if not (door:IsA("Model") and panel and panel:IsA("BasePart") and hinge and hinge:IsA("BasePart")) then
			bad(`Door "{door.Name}" must be a Model with Parts named Panel and Hinge`)
		elseif not panel.Anchored then
			bad(`Door "{door.Name}" Panel must be Anchored`)
		end
	end
end

for _, d in map:GetDescendants() do
	if d:IsA("SpawnLocation") then
		bad(`Remove SpawnLocation {d:GetFullName()}. Use the Spawns folder (plain Parts).`)
	end
end

if not map.Parent or map.Parent.Name ~= "Maps" then
	bad("Map should live in ServerStorage.Maps")
end

print(if problems == 0 then "=== All good! ===" else `=== {problems} problem(s) found ===`)
