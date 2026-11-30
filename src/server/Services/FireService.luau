--!strict
-- Fire and smoke simulation on a graph of FireNodes.
--
-- * Nodes are invisible parts placed through the map (see docs/MAP_CONTRACT.md).
-- * Two nodes are linked if they are close and nothing solid is between them.
--   A link that passes through a door is open or closed together with that door.
-- * Every tick, burning nodes may ignite and smoke their neighbours.
-- * Only STATE CHANGES are sent to clients; clients draw all the effects.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapContract = require(ReplicatedStorage.Shared.MapContract)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local RoundState = require(script.Parent.Parent.RoundState)
local FireDirector = require(script.Parent.Parent.FireDirectors.FireDirector)
local MapService = require(script.Parent.MapService)

local NodeState = Types.NodeState

type Node = {
	id: number,
	position: Vector3,
	flammability: number,
	state: number,
	burnTime: number,
	links: { Link },
}

type Link = { node: Node, door: Model? }

export type ExtinguishResult = "extinguished" | "tooBig" | "none"

local FireService = {}

local nodes: { Node } = {}
local ctx: MapService.MapContext? = nil
local director: FireDirector.FireDirector? = nil
local running = false
local generation = 0
local startedAt = 0
local pending: { number } = {} -- flat list: id, state, id, state, ...

local function setState(node: Node, state: number)
	if node.state == state then
		return
	end
	node.state = state
	if state == NodeState.Burning then
		node.burnTime = 0
	end
	table.insert(pending, node.id)
	table.insert(pending, state)
end

local function flush()
	if #pending > 0 then
		Remotes.FireNodesChanged:FireAllClients(pending)
		pending = {}
	end
end

local function nearestNode(position: Vector3): Node?
	local best: Node? = nil
	local bestDist = math.huge
	for _, node in nodes do
		local d = (node.position - position).Magnitude
		if d < bestDist then
			best = node
			bestDist = d
		end
	end
	return best
end

local function linkFactor(link: Link, isFire: boolean): number
	local door = link.door
	if not door or door:GetAttribute("Open") == true then
		return 1
	end
	local factor = if isFire then Config.ClosedDoorFireFactor else Config.ClosedDoorSmokeFactor
	if door:GetAttribute(MapContract.Attributes.FireDoor) == true then
		factor *= Config.FireDoorFactor
	end
	return factor
end

local api: FireDirector.FireApi = {
	igniteNearest = function(position: Vector3)
		local node = nearestNode(position)
		if node and node.state ~= NodeState.Burning and node.state ~= NodeState.BurntOut then
			setState(node, NodeState.Burning)
		end
	end,
	getFireOrigins = function()
		return if ctx then ctx.fireOrigins else {}
	end,
	getBlockableExits = function()
		local list: { BasePart } = {}
		if ctx then
			for _, exit in ctx.exits do
				if exit:GetAttribute(MapContract.Attributes.Blockable) == true then
					table.insert(list, exit)
				end
			end
		end
		return list
	end,
	getElapsed = function()
		return os.clock() - startedAt
	end,
	getPlayerCounts = function()
		return RoundState.Counts()
	end,
}

local function tick(dt: number)
	local multiplier = if director then director.spreadMultiplier(api) else 1
	-- Collect first, apply after, so fire doesn't chain across the whole map in one tick.
	local toBurn: { [Node]: boolean } = {}
	local toSmoke: { [Node]: boolean } = {}

	for _, node in nodes do
		local state = node.state
		if state == NodeState.Burning then
			node.burnTime += dt
			for _, link in node.links do
				local other = link.node
				if other.state == NodeState.Clear or other.state == NodeState.Smoke then
					local p = Config.FireSpreadRate * other.flammability * multiplier * linkFactor(link, true) * dt
					if math.random() < p then
						toBurn[other] = true
					end
				end
				if other.state == NodeState.Clear then
					if math.random() < Config.SmokeSpreadRate * linkFactor(link, false) * dt then
						toSmoke[other] = true
					end
				end
			end
			if node.burnTime >= Config.BurnDurationSeconds then
				setState(node, NodeState.BurntOut)
			end
		elseif state == NodeState.Smoke or state == NodeState.BurntOut then
			-- Smoke keeps drifting, a bit slower than right next to the flames.
			for _, link in node.links do
				local other = link.node
				if other.state == NodeState.Clear then
					if math.random() < Config.SmokeSpreadRate * 0.5 * linkFactor(link, false) * dt then
						toSmoke[other] = true
					end
				end
			end
		end
	end

	for node in toSmoke do
		if node.state == NodeState.Clear then
			setState(node, NodeState.Smoke)
		end
	end
	for node in toBurn do
		if node.state == NodeState.Clear or node.state == NodeState.Smoke then
			setState(node, NodeState.Burning)
		end
	end
	flush()
end

local function initPayload(): { Types.FireNodeInit }
	local payload: { Types.FireNodeInit } = {}
	for _, node in nodes do
		table.insert(payload, { id = node.id, position = node.position })
	end
	return payload
end

-- Builds the node graph. Call BEFORE doors are opened (doors must be closed in Studio).
function FireService.Build(mapCtx: MapService.MapContext)
	FireService.Stop()
	ctx = mapCtx
	nodes = {}

	for i, part in mapCtx.fireNodes do
		local flammability = part:GetAttribute(MapContract.Attributes.Flammability)
		table.insert(nodes, {
			id = i,
			position = part.Position,
			flammability = if typeof(flammability) == "number" then flammability else 1,
			state = NodeState.Clear,
			burnTime = 0,
			links = {},
		})
	end

	-- Raycasts only see walls/furniture (Geometry) and door panels.
	local panelToDoor: { [BasePart]: Model } = {}
	local include: { Instance } = { mapCtx.geometry }
	for _, door in mapCtx.doors do
		local panel = door:FindFirstChild(MapContract.DoorPanel)
		if panel and panel:IsA("BasePart") then
			panelToDoor[panel] = door
			table.insert(include, panel)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include

	local maxDist = Config.NodeLinkDistance
	for i = 1, #nodes do
		local a = nodes[i]
		for j = i + 1, #nodes do
			local b = nodes[j]
			local offset = b.position - a.position
			if offset.Magnitude <= maxDist then
				local hit = workspace:Raycast(a.position, offset, params)
				local door: Model? = nil
				local blocked = false
				if hit then
					local hitPart = hit.Instance
					door = if hitPart:IsA("BasePart") then panelToDoor[hitPart] else nil
					blocked = door == nil
				end
				if not blocked then
					table.insert(a.links, { node = b, door = door })
					table.insert(b.links, { node = a, door = door })
				end
			end
		end
	end

	Remotes.FireNodesInit:FireAllClients(initPayload())
end

function FireService.Start(newDirector: FireDirector.FireDirector)
	if running then
		return
	end
	running = true
	director = newDirector
	startedAt = os.clock()
	generation += 1
	local myGeneration = generation

	newDirector.start(api)
	flush()

	task.spawn(function()
		while running and generation == myGeneration do
			local dt = task.wait(Config.FireTickSeconds)
			if running and generation == myGeneration then
				tick(dt)
			end
		end
	end)
end

function FireService.Stop()
	running = false
	generation += 1
	if director then
		director.stop()
		director = nil
	end
	nodes = {}
	pending = {}
	ctx = nil
	Remotes.FireNodesClear:FireAllClients()
end

function FireService.IsRunning(): boolean
	return running
end

-- Strongest hazard near a position: Burning > Smoke (BurntOut counts as smoke) > Clear.
function FireService.GetHazardAt(position: Vector3, radius: number): number
	local worst = NodeState.Clear
	for _, node in nodes do
		if node.state ~= NodeState.Clear and (node.position - position).Magnitude <= radius then
			if node.state == NodeState.Burning then
				return NodeState.Burning
			end
			worst = NodeState.Smoke
		end
	end
	return worst
end

function FireService.IsHotNear(position: Vector3, radius: number): boolean
	for _, node in nodes do
		if node.state == NodeState.Burning and (node.position - position).Magnitude <= radius then
			return true
		end
	end
	return false
end

-- Sprays in a cone. Small (young) fires go out; big ones don't.
function FireService.Extinguish(origin: Vector3, direction: Vector3): ExtinguishResult
	local result: ExtinguishResult = "none"
	local dir = direction.Unit
	for _, node in nodes do
		if node.state == NodeState.Burning then
			local offset = node.position - origin
			local dist = offset.Magnitude
			if dist <= Config.ExtinguisherRange and dist > 0 and offset.Unit:Dot(dir) >= Config.ExtinguisherConeDot then
				if node.burnTime <= Config.SmallFireSeconds then
					setState(node, NodeState.Smoke)
					result = "extinguished"
				elseif result == "none" then
					result = "tooBig"
				end
			end
		end
	end
	flush()
	return result
end

-- Sends the current fire to a player who joined mid-round.
function FireService.SyncPlayer(player: Player)
	if #nodes == 0 then
		return
	end
	Remotes.FireNodesInit:FireClient(player, initPayload())
	local snapshot: { number } = {}
	for _, node in nodes do
		if node.state ~= NodeState.Clear then
			table.insert(snapshot, node.id)
			table.insert(snapshot, node.state)
		end
	end
	if #snapshot > 0 then
		Remotes.FireNodesChanged:FireClient(player, snapshot)
	end
end

return FireService
