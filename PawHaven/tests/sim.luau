--[[
	sim.luau - runs the real server and client code outside of Roblox (with Lune).

	* Instances are Lua mocks backed by a "shadow" Lune instance, so writing an unknown property or a value
	  of the wrong type raises an error just like in Roblox.
	* Time is virtual: Sim:Advance(60) simulates one minute within milliseconds.
	* Server and every client have separate module caches, remotes copy their arguments.
	Not simulated: physics, rendering, raycasts (return nil unless Sim.Raycast is set), real networking.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local EVENTS = {}
for name in string.gmatch([[
	Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged Destroying AttributeChanged
	PlayerAdded PlayerRemoving CharacterAdded CharacterRemoving CharacterAppearanceLoaded Chatted Idled Heartbeat Stepped
	RenderStepped PreRender PreSimulation PostSimulation PreAnimation OnServerEvent OnClientEvent Triggered TriggerEnded
	PromptButtonHoldBegan PromptButtonHoldEnded PromptShown PromptHidden Touched TouchEnded Activated MouseButton1Click
	MouseButton1Down MouseButton1Up MouseButton2Click MouseEnter MouseLeave MouseMoved InputBegan InputChanged InputEnded
	FocusLost Focused Completed Ended Loaded Died Running Seated StateChanged Jumping MoveToFinished JumpRequest
	TouchTap TouchTapInWorld TouchStarted TouchMoved TouchEnded TouchPan TouchPinch TouchRotate WindowFocused WindowFocusReleased
	LastInputTypeChanged PromptProductPurchaseFinished PromptGamePassPurchaseFinished Event DidLoop Played Stopped
	PromptPurchaseFinished SelectionGained SelectionLost HumanoidDescriptionApplied ServiceAdded Close MouseClick
	TextBoxFocused TextBoxFocusReleased
]], "%S+") do
	EVENTS[name] = true
end

local SERVICES = { "Workspace", "Players", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage",
	"StarterGui", "StarterPlayer", "StarterPack", "SoundService", "CollectionService", "TweenService", "HttpService",
	"UserInputService", "ContextActionService", "GuiService", "MarketplaceService", "DataStoreService", "TextService",
	"TextChatService", "PhysicsService", "Debris", "ProximityPromptService", "PolicyService", "BadgeService",
	"PathfindingService", "MemoryStoreService", "TeleportService", "ContentProvider", "SocialService", "LocalizationService",
	"HapticService", "Teams", "Chat", "MessagingService", "AnalyticsService", "ReplicatedFirst", "GamepadService" }

-- File system calls yield in Lune, so all sources are read once up front.
local function readTree(path)
	local out = {}
	for _, name in fs.readDir(path) do
		local full = path .. "/" .. name
		local entry = { name = name, path = full }
		if fs.isDir(full) then
			entry.children = readTree(full)
		else
			entry.source = fs.readFile(full)
		end
		table.insert(out, entry)
	end
	return out
end
local TREE = { ["src/shared"] = readTree("src/shared"), ["src/server"] = readTree("src/server"), ["src/client"] = readTree("src/client") }

local Sim = {}
Sim.__index = Sim

-- options: { Files = extra {path = source} }
function Sim.new()
	local self = setmetatable({}, Sim)
	self.Time = 0
	self.Epoch = 1_800_000_000
	self.Errors = {}
	self.Warnings = {}
	self.Raycast = nil -- function(origin, direction, params) -> result
	self.StoreData = {} -- storeName -> key -> value
	self.StoreFail = false -- true: every DataStore call errors
	self.Friends = {} -- ["idA_idB"] = true
	self.NextUserId = 1001
	self._queue = {}
	self._seq = 0
	self._tags = {}
	self._tagSignals = {}
	self._closers = {}
	self._sources = {}
	self:_buildScheduler()
	self:_buildInstances()
	self:_buildTree()
	return self
end

-- Scheduler ---------------------------------------------------------------------------------------

function Sim:_resume(thread, ...)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(self.Errors, tostring(err) .. "\n" .. debug.traceback(thread))
	end
end

function Sim:_schedule(at, thread, ...)
	self._seq += 1
	table.insert(self._queue, { at = at, seq = self._seq, thread = thread, args = table.pack(...) })
end

function Sim:_buildScheduler()
	local function asThread(fn)
		return if type(fn) == "thread" then fn else coroutine.create(fn)
	end
	self.task = {
		spawn = function(fn, ...)
			local thread = asThread(fn)
			self:_resume(thread, ...)
			return thread
		end,
		defer = function(fn, ...)
			local thread = asThread(fn)
			self:_schedule(self.Time, thread, ...)
			return thread
		end,
		delay = function(t, fn, ...)
			local thread = asThread(fn)
			self:_schedule(self.Time + math.max(t or 0, 0.001), thread, ...)
			return thread
		end,
		wait = function(t)
			local start = self.Time
			self:_schedule(self.Time + math.max(t or 0, 1 / 60), coroutine.running())
			coroutine.yield()
			return self.Time - start
		end,
		cancel = function(thread)
			for i = #self._queue, 1, -1 do
				if self._queue[i].thread == thread then
					table.remove(self._queue, i)
				end
			end
			if coroutine.status(thread) == "suspended" then
				coroutine.close(thread)
			end
		end,
		synchronize = function() end,
		desynchronize = function() end,
	}
end

function Sim:_runDue()
	for _ = 1, 100000 do
		local best
		for i, item in self._queue do
			if item.at <= self.Time + 1e-9 then
				local b = best and self._queue[best]
				if not b or item.at < b.at or (item.at == b.at and item.seq < b.seq) then
					best = i
				end
			end
		end
		if not best then
			return
		end
		local item = table.remove(self._queue, best)
		self:_resume(item.thread, table.unpack(item.args, 1, item.args.n))
	end
	error("sim: scheduler did not settle (endless loop without waiting?)")
end

-- Advances virtual time. Frame events (Heartbeat, ...) fire every `step` seconds (default 1/30).
function Sim:Advance(seconds, step)
	step = step or 1 / 30
	local target = self.Time + seconds
	self:_runDue()
	while self.Time < target - 1e-9 do
		local dt = math.min(step, target - self.Time)
		self.Time += dt
		self:_runDue()
		for _, rs in self._runServices do
			for _, name in { "PreRender", "RenderStepped", "PreAnimation", "Stepped", "PreSimulation", "PostSimulation", "Heartbeat" } do
				local signal = rs[1]._events[name]
				if signal and #signal._handlers > 0 then
					if name == "Stepped" then
						signal:Fire(self.Time, dt)
					else
						signal:Fire(dt)
					end
				end
			end
			for _, fn in table.clone(rs[2]) do
				self.task.spawn(fn, dt)
			end
		end
		self:_runDue()
	end
end

-- Runs fn in a sim thread, advancing time until it returns. Returns its results.
function Sim:Await(fn, ...)
	local result
	local before = #self.Errors
	local args = table.pack(...)
	self.task.spawn(function()
		result = table.pack(fn(table.unpack(args, 1, args.n)))
	end)
	local waited = 0
	while not result do
		if #self.Errors > before then
			error("Await failed: " .. self.Errors[#self.Errors], 2)
		end
		if waited > 120 then
			error("Await timed out after 120 virtual seconds", 2)
		end
		self:Advance(0.05)
		waited += 0.05
	end
	self:Advance(0)
	return table.unpack(result, 1, result.n)
end

-- Instances ---------------------------------------------------------------------------------------

local function newSignal(sim)
	local signal = { _handlers = {}, _isSignal = true }
	function signal.Connect(_, fn)
		assert(type(fn) == "function", "Connect expects a function")
		local conn = { Connected = true, _isConnection = true, fn = fn }
		function conn.Disconnect(c)
			c.Connected = false
			local i = table.find(signal._handlers, c)
			if i then
				table.remove(signal._handlers, i)
			end
		end
		table.insert(signal._handlers, conn)
		return conn
	end
	signal.connect = nil
	function signal.Once(s, fn)
		local conn
		conn = s:Connect(function(...)
			conn:Disconnect()
			fn(...)
		end)
		return conn
	end
	function signal.Wait(s)
		local thread = coroutine.running()
		s:Once(function(...)
			sim.task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end
	function signal.Fire(s, ...)
		for _, conn in table.clone(s._handlers) do
			if conn.Connected then
				sim.task.spawn(conn.fn, ...)
			end
		end
	end
	return signal
end

local ISA_EXTRA = { Workspace = { "Model", "PVInstance", "WorldRoot" } }

function Sim:_buildInstances()
	local sim = self
	local Methods = {}
	local meta = {}
	sim._meta = meta

	local function isInstance(v)
		return type(v) == "table" and getmetatable(v) == meta
	end
	sim.IsInstance = isInstance

	local function raw(inst)
		return rawget(inst, "_raw")
	end

	local function event(inst, name)
		local r = raw(inst)
		local s = r._events[name]
		if not s then
			s = newSignal(sim)
			r._events[name] = s
		end
		return s
	end
	sim.Event = event -- sim.Event(instance, "Activated"):Fire(...)

	local function isA(inst, className)
		local r = raw(inst)
		if r.ClassName == className or className == "Instance" then
			return true
		end
		if ISA_EXTRA[r.ClassName] and table.find(ISA_EXTRA[r.ClassName], className) then
			return true
		end
		return r.shadow ~= nil and r.shadow:IsA(className)
	end

	local function create(className, isService)
		local ok, shadow = pcall(roblox.Instance.new, className)
		if not ok then
			if not isService then
				error(`Unable to create an Instance of type "{className}"`, 3)
			end
			shadow = nil
		end
		local inst = setmetatable({}, meta)
		rawset(inst, "_raw", {
			ClassName = className, Name = className, Parent = nil, children = {}, props = {}, attributes = {},
			_events = {}, propSignals = {}, attrSignals = {}, tags = {}, shadow = shadow, destroyed = false,
		})
		return inst
	end
	sim._create = create

	local function fireUp(inst, name, target)
		local node = inst
		while node do
			local s = raw(node)._events[name]
			if s then
				s:Fire(target)
			end
			node = raw(node).Parent
		end
	end

	local function inGame(inst)
		local node = inst
		while node do
			if node == sim.game then
				return true
			end
			node = raw(node).Parent
		end
		return false
	end
	sim.InGame = inGame

	local function descendants(inst, out)
		out = out or {}
		for _, child in raw(inst).children do
			table.insert(out, child)
			descendants(child, out)
		end
		return out
	end

	local function tagSignal(kind, tag)
		local key = kind .. tag
		sim._tagSignals[key] = sim._tagSignals[key] or newSignal(sim)
		return sim._tagSignals[key]
	end

	local function setParent(inst, parent)
		local r = raw(inst)
		if r.Parent == parent then
			return
		end
		if r.destroyed and parent then
			error(`The Parent property of {r.Name} is locked, current parent: NULL, new parent {raw(parent).Name}`, 3)
		end
		assert(parent == nil or isInstance(parent), "Parent must be an Instance or nil")
		local node = parent
		while node do
			assert(node ~= inst, "circular parenting")
			node = raw(node).Parent
		end
		local wasIn = inGame(inst)
		local old = r.Parent
		if old then
			local i = table.find(raw(old).children, inst)
			fireUp(old, "DescendantRemoving", inst)
			table.remove(raw(old).children, i)
		end
		r.Parent = parent
		if parent then
			table.insert(raw(parent).children, inst)
		end
		local isIn = inGame(inst)
		if old and raw(old)._events.ChildRemoved then
			raw(old)._events.ChildRemoved:Fire(inst)
		end
		local subtree = descendants(inst)
		table.insert(subtree, 1, inst)
		if wasIn ~= isIn then
			for _, d in subtree do
				for tag in raw(d).tags do
					tagSignal(if isIn then "+" else "-", tag):Fire(d)
				end
			end
		end
		if parent then
			if raw(parent)._events.ChildAdded then
				raw(parent)._events.ChildAdded:Fire(inst)
			end
			for _, d in subtree do
				fireUp(parent, "DescendantAdded", d)
			end
		end
		for _, d in subtree do
			local s = raw(d)._events.AncestryChanged
			if s then
				s:Fire(inst, parent)
			end
		end
		local s = r.propSignals.Parent
		if s then
			s:Fire()
		end
	end

	-- methods available on every instance
	function Methods.IsA(inst, className)
		return isA(inst, className)
	end
	function Methods.GetChildren(inst)
		return table.clone(raw(inst).children)
	end
	function Methods.GetDescendants(inst)
		return descendants(inst)
	end
	function Methods.FindFirstChild(inst, name, recursive)
		for _, child in if recursive then descendants(inst) else raw(inst).children do
			if raw(child).Name == name then
				return child
			end
		end
		return nil
	end
	function Methods.FindFirstChildOfClass(inst, className)
		for _, child in raw(inst).children do
			if raw(child).ClassName == className then
				return child
			end
		end
		return nil
	end
	function Methods.FindFirstChildWhichIsA(inst, className, recursive)
		for _, child in if recursive then descendants(inst) else raw(inst).children do
			if isA(child, className) then
				return child
			end
		end
		return nil
	end
	function Methods.FindFirstAncestor(inst, name)
		local node = raw(inst).Parent
		while node and raw(node).Name ~= name do
			node = raw(node).Parent
		end
		return node
	end
	function Methods.FindFirstAncestorOfClass(inst, className)
		local node = raw(inst).Parent
		while node and raw(node).ClassName ~= className do
			node = raw(node).Parent
		end
		return node
	end
	function Methods.FindFirstAncestorWhichIsA(inst, className)
		local node = raw(inst).Parent
		while node and not isA(node, className) do
			node = raw(node).Parent
		end
		return node
	end
	function Methods.IsDescendantOf(inst, other)
		local node = raw(inst).Parent
		while node do
			if node == other then
				return true
			end
			node = raw(node).Parent
		end
		return other == nil
	end
	function Methods.IsAncestorOf(inst, other)
		return Methods.IsDescendantOf(other, inst)
	end
	function Methods.WaitForChild(inst, name, timeout)
		local start = sim.Time
		local limit = timeout or 60
		while true do
			local child = Methods.FindFirstChild(inst, name)
			if child then
				return child
			end
			if sim.Time - start >= limit then
				if not timeout then
					error(`sim: infinite yield on {Methods.GetFullName(inst)}:WaitForChild("{name}")`, 2)
				end
				return nil
			end
			sim.task.wait(0.05)
		end
	end
	function Methods.GetFullName(inst)
		local parts = {}
		local node = inst
		while node and node ~= sim.game do
			table.insert(parts, 1, raw(node).Name)
			node = raw(node).Parent
		end
		return table.concat(parts, ".")
	end
	function Methods.Destroy(inst)
		local r = raw(inst)
		if r.destroyed then
			return
		end
		if r._events.Destroying then
			r._events.Destroying:Fire()
		end
		setParent(inst, nil)
		r.destroyed = true
		for _, child in table.clone(r.children) do
			Methods.Destroy(child)
		end
		for _, s in r._events do
			for _, conn in table.clone(s._handlers) do
				conn:Disconnect()
			end
		end
	end
	function Methods.ClearAllChildren(inst)
		for _, child in table.clone(raw(inst).children) do
			Methods.Destroy(child)
		end
	end
	function Methods.Clone(inst)
		local map = {}
		local function copy(source)
			local r = raw(source)
			local new = create(r.ClassName)
			local n = raw(new)
			n.Name = r.Name
			n.props = table.clone(r.props)
			n.attributes = table.clone(r.attributes)
			n.tags = table.clone(r.tags)
			n.shadow = if r.shadow then r.shadow:Clone() else nil
			map[source] = new
			for _, child in r.children do
				local c = copy(child)
				raw(c).Parent = new
				table.insert(n.children, c)
			end
			return new
		end
		local new = copy(inst)
		for _, c in map do
			for k, v in raw(c).props do
				if map[v] then
					raw(c).props[k] = map[v]
				end
			end
		end
		return new
	end
	function Methods.GetAttribute(inst, name)
		return raw(inst).attributes[name]
	end
	function Methods.GetAttributes(inst)
		return table.clone(raw(inst).attributes)
	end
	function Methods.SetAttribute(inst, name, value)
		assert(#name <= 100 and name:match("^[%w_]+$"), "invalid attribute name: " .. tostring(name))
		assert((type(value) ~= "table" and type(value) ~= "function") or false, "attribute value not supported: " .. name)
		local r = raw(inst)
		if r.attributes[name] == value then
			return
		end
		r.attributes[name] = value
		if r.attrSignals[name] then
			r.attrSignals[name]:Fire()
		end
		if r._events.AttributeChanged then
			r._events.AttributeChanged:Fire(name)
		end
	end
	function Methods.GetAttributeChangedSignal(inst, name)
		local r = raw(inst)
		r.attrSignals[name] = r.attrSignals[name] or newSignal(sim)
		return r.attrSignals[name]
	end
	function Methods.GetPropertyChangedSignal(inst, name)
		local r = raw(inst)
		r.propSignals[name] = r.propSignals[name] or newSignal(sim)
		return r.propSignals[name]
	end
	function Methods.AddTag(inst, tag)
		if not raw(inst).tags[tag] then
			raw(inst).tags[tag] = true
			sim._tags[tag] = sim._tags[tag] or setmetatable({}, { __mode = "k" })
			sim._tags[tag][inst] = true
			if inGame(inst) then
				tagSignal("+", tag):Fire(inst)
			end
		end
	end
	function Methods.RemoveTag(inst, tag)
		raw(inst).tags[tag] = nil
		if sim._tags[tag] then
			sim._tags[tag][inst] = nil
		end
		tagSignal("-", tag):Fire(inst)
	end
	function Methods.HasTag(inst, tag)
		return raw(inst).tags[tag] == true
	end
	function Methods.GetTags(inst)
		local out = {}
		for tag in raw(inst).tags do
			table.insert(out, tag)
		end
		return out
	end

	-- 3D
	local CF, V3 = roblox.CFrame, roblox.Vector3
	local function parts(inst)
		local out = {}
		for _, d in descendants(inst) do
			if isA(d, "BasePart") then
				table.insert(out, d)
			end
		end
		return out
	end
	local function boundingBox(inst)
		local list = parts(inst)
		if #list == 0 then
			return CF.new(), V3.new()
		end
		local min, max = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
		for _, p in list do
			local cf, half = p.CFrame, p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = cf:PointToWorldSpace(V3.new(half.X * sx, half.Y * sy, half.Z * sz))
						min = V3.new(math.min(min.X, c.X), math.min(min.Y, c.Y), math.min(min.Z, c.Z))
						max = V3.new(math.max(max.X, c.X), math.max(max.Y, c.Y), math.max(max.Z, c.Z))
					end
				end
			end
		end
		return CF.new((min + max) / 2), max - min
	end
	function Methods.GetPivot(inst)
		if isA(inst, "BasePart") then
			return inst.CFrame * (raw(inst).props.PivotOffset or CF.new())
		end
		if inst.PrimaryPart then
			return Methods.GetPivot(inst.PrimaryPart)
		end
		return raw(inst).props.WorldPivot or (boundingBox(inst))
	end
	function Methods.PivotTo(inst, target)
		if isA(inst, "BasePart") then
			inst.CFrame = target * (raw(inst).props.PivotOffset or CF.new()):Inverse()
			return
		end
		local pivot = Methods.GetPivot(inst)
		local delta = target * pivot:Inverse()
		for _, p in parts(inst) do
			p.CFrame = delta * p.CFrame
		end
		raw(inst).props.WorldPivot = target
	end
	function Methods.GetBoundingBox(inst)
		return boundingBox(inst)
	end
	function Methods.GetExtentsSize(inst)
		local _, size = boundingBox(inst)
		return size
	end
	function Methods.GetScale(inst)
		return raw(inst).props.__scale or 1
	end
	function Methods.ScaleTo(inst, scale)
		assert(scale > 0, "ScaleTo expects a positive number")
		local factor = scale / Methods.GetScale(inst)
		local pivot = Methods.GetPivot(inst)
		for _, p in parts(inst) do
			local rel = pivot:ToObjectSpace(p.CFrame)
			p.Size *= factor
			p.CFrame = pivot * (CF.new(rel.Position * factor) * (rel - rel.Position))
		end
		raw(inst).props.__scale = scale
	end
	function Methods.ApplyImpulse() end
	function Methods.ApplyAngularImpulse() end
	function Methods.GetMass(inst)
		local s = inst.Size
		return s.X * s.Y * s.Z * 0.7
	end
	function Methods.SetNetworkOwner(inst)
		assert(not inst.Anchored, "Network Ownership API cannot be called on Anchored parts")
	end
	function Methods.GetNetworkOwner()
		return nil
	end
	function Methods.CanSetNetworkOwnership(inst)
		return not inst.Anchored
	end
	function Methods.SetNetworkOwnershipAuto() end
	function Methods.GetTouchingParts()
		return {}
	end
	function Methods.GetConnectedParts(inst)
		return { inst }
	end
	function Methods.BreakJoints() end
	function Methods.Emit() end
	function Methods.Clear() end
	-- workspace
	function Methods.Raycast(_, origin, direction, params)
		return if sim.Raycast then sim.Raycast(origin, direction, params) else nil
	end
	function Methods.Spherecast()
		return nil
	end
	function Methods.Blockcast()
		return nil
	end
	function Methods.GetPartBoundsInBox(_, cf, size)
		local out = {}
		for _, d in descendants(sim.workspace) do
			if isA(d, "BasePart") then
				local p = cf:PointToObjectSpace(d.Position)
				local h = size / 2 + d.Size / 2
				if math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z then
					table.insert(out, d)
				end
			end
		end
		return out
	end
	function Methods.GetPartBoundsInRadius(_, pos, radius)
		return Methods.GetPartBoundsInBox(nil, CF.new(pos), V3.new(radius, radius, radius) * 2)
	end
	function Methods.GetPartsInPart(_, part)
		return Methods.GetPartBoundsInBox(nil, part.CFrame, part.Size)
	end
	function Methods.GetServerTimeNow()
		return sim.Epoch + sim.Time
	end
	function Methods.BulkMoveTo(_, list, cframes)
		for i, p in list do
			p.CFrame = cframes[i]
		end
	end
	-- terrain (no-ops)
	for _, name in { "FillBlock", "FillBall", "FillCylinder", "FillRegion", "FillWedge", "SetMaterialColor", "ReplaceMaterial", "WriteVoxels" } do
		Methods[name] = function() end
	end
	-- camera
	function Methods.ViewportPointToRay(inst, x, y)
		return roblox.Ray.new(inst.CFrame.Position, V3.new(0, 0, -1))
	end
	Methods.ScreenPointToRay = Methods.ViewportPointToRay
	function Methods.WorldToViewportPoint()
		return V3.new(400, 300, 10), true
	end
	Methods.WorldToScreenPoint = Methods.WorldToViewportPoint
	-- animation, sound, humanoid
	function Methods.Play() end
	function Methods.Stop() end
	function Methods.Pause() end
	function Methods.Cancel() end
	function Methods.Resume() end
	function Methods.LoadAnimation()
		local track = create("AnimationTrack", true)
		return track
	end
	function Methods.GetPlayingAnimationTracks()
		return {}
	end
	function Methods.ChangeState() end
	function Methods.SetStateEnabled() end
	function Methods.GetState()
		return roblox.Enum.HumanoidStateType.Running
	end
	function Methods.MoveTo(inst, position)
		if isA(inst, "Model") then
			Methods.PivotTo(inst, CF.new(position))
		end
	end
	function Methods.Move() end
	function Methods.UnequipTools() end
	function Methods.AddAccessory() end
	function Methods.TakeDamage(inst, n)
		inst.Health -= n
	end
	function Methods.Sit(inst, humanoid)
		inst.Occupant = humanoid
		humanoid.Sit = true
	end
	-- gui
	function Methods.CaptureFocus() end
	function Methods.ReleaseFocus() end
	function Methods.IsFocused()
		return false
	end
	function Methods.TweenPosition() end
	function Methods.TweenSize() end
	-- remotes: server side
	function Methods.FireClient(inst, player, ...)
		assert(isInstance(player) and raw(player).ClassName == "Player", "FireClient: argument 1 must be a Player")
		local list = raw(inst).clientQueues or {}
		raw(inst).clientQueues = list
		local args = sim:_copyArgs(...)
		local client = sim.Clients[player]
		if client then
			client:_deliver(inst, args)
		end
	end
	function Methods.FireAllClients(inst, ...)
		for _, player in sim.game:GetService("Players"):GetPlayers() do
			Methods.FireClient(inst, player, ...)
		end
	end
	function Methods.Fire(inst, ...)
		event(inst, "Event"):Fire(...)
	end
	-- players
	function Methods.Kick(inst, message)
		raw(inst).props.__kicked = message or "kicked"
		sim:RemovePlayer(inst)
	end
	function Methods.IsFriendsWith(inst, userId)
		return sim.Friends[inst.UserId .. "_" .. userId] == true or sim.Friends[userId .. "_" .. inst.UserId] == true
	end
	function Methods.IsFriendsWithAsync(inst, userId)
		return Methods.IsFriendsWith(inst, userId)
	end
	function Methods.LoadCharacter(inst)
		sim:SpawnCharacter(inst)
	end
	Methods.LoadCharacterAsync = Methods.LoadCharacter
	function Methods.GetMouse()
		return setmetatable({ Hit = CF.new(), X = 0, Y = 0, Button1Down = newSignal(sim), Button1Up = newSignal(sim), Move = newSignal(sim) }, nil)
	end
	function Methods.RequestStreamAroundAsync() end
	function Methods.DistanceFromCharacter()
		return 0
	end
	function Methods.GetNetworkPing()
		return 0.05
	end
	sim.Methods = Methods

	local ROT = { Rotation = true, Orientation = true }
	meta.__index = function(inst, key)
		local r = raw(inst)
		if key == "Name" or key == "ClassName" then
			return r[key]
		elseif key == "Parent" then
			return r.Parent
		end
		if r.overrides and r.overrides[key] ~= nil then
			return r.overrides[key]
		end
		local value = r.props[key]
		if value ~= nil then
			return value
		end
		if Methods[key] then
			return Methods[key]
		end
		if EVENTS[key] then
			return event(inst, key)
		end
		if isA(inst, "BasePart") then
			if key == "CFrame" then
				return CF.new()
			elseif key == "Position" then
				return inst.CFrame.Position
			elseif ROT[key] then
				local x, y, z = inst.CFrame:ToOrientation()
				return V3.new(math.deg(x), math.deg(y), math.deg(z))
			elseif key == "AssemblyRootPart" then
				return inst
			elseif key == "AssemblyLinearVelocity" or key == "AssemblyAngularVelocity" then
				return V3.new()
			elseif key == "AssemblyMass" or key == "Mass" then
				return Methods.GetMass(inst)
			end
		end
		if key == "AbsoluteSize" and inst:IsA("ScreenGui") then
			local camera = self.workspace.CurrentCamera
			local size = if camera then camera.ViewportSize else roblox.Vector2.new(1280, 720)
			return if inst.IgnoreGuiInset then size else size - roblox.Vector2.new(0, 58)
		elseif key == "AbsoluteSize" then
			return roblox.Vector2.new(400, 300)
		elseif key == "AbsolutePosition" or key == "CanvasPosition" or key == "AbsoluteContentSize" or key == "AbsoluteCanvasSize" or key == "AbsoluteWindowSize" then
			return roblox.Vector2.new()
		elseif key == "TextBounds" then
			return roblox.Vector2.new(100, 20)
		elseif key == "PrimaryPart" or key == "Adornee" or key == "CurrentCamera" or key == "Occupant" or key == "Attachment0" or key == "Attachment1" or key == "Part0" or key == "Part1" or key == "SeatPart" then
			return nil
		elseif key == "IsLoaded" or key == "TimeLength" or key == "IsPlaying" then
			return nil
		end
		for _, child in r.children do
			if raw(child).Name == key then
				return child
			end
		end
		if r.shadow then
			local ok, v = pcall(function()
				return r.shadow[key]
			end)
			if ok and type(v) ~= "function" then
				return v
			end
		end
		error(`{key} is not a valid member of {r.ClassName} "{Methods.GetFullName(inst)}"`, 2)
	end

	local INSTANCE_PROPS = { PrimaryPart = true, Adornee = true, Attachment0 = true, Attachment1 = true, Part0 = true,
		Part1 = true, CurrentCamera = true, Occupant = true, SoundGroup = true, CameraSubject = true, Character = true,
		NextSelectionUp = true, NextSelectionDown = true, NextSelectionLeft = true, NextSelectionRight = true,
		SelectionImageObject = true, RespawnLocation = true, SelectedObject = true }
	local CALLBACKS = { OnServerInvoke = true, OnClientInvoke = true, OnInvoke = true, ProcessReceipt = true }

	meta.__newindex = function(inst, key, value)
		local r = raw(inst)
		if key == "Parent" then
			setParent(inst, value)
			return
		elseif key == "Name" then
			assert(type(value) == "string", "Name must be a string")
			r.Name = value
		elseif CALLBACKS[key] then
			r.props[key] = value
			return
		elseif INSTANCE_PROPS[key] and (value == nil or isInstance(value)) then
			r.props[key] = value
		elseif isInstance(value) then
			error(`{key} of {r.ClassName} cannot be set to an Instance (sim)`, 2)
		elseif isA(inst, "BasePart") and (key == "Position" or ROT[key]) then
			if key == "Position" then
				r.props.CFrame = CF.new(value) * (inst.CFrame - inst.CFrame.Position)
			else
				r.props.CFrame = CF.new(inst.CFrame.Position)
					* CF.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
			end
			key = "CFrame"
		else
			-- properties unknown to the reflection database throw here
			if r.shadow and not (r.overrides and r.overrides[key] ~= nil) then
				if type(value) == "number" and value ~= value then
					error(`NaN assigned to {r.ClassName}.{key}`, 2)
				end
				local ok, err = pcall(function()
					r.shadow[key] = value
				end)
				if not ok and not (value == nil) then
					error(`{r.ClassName}.{key}: {err}`, 2)
				end
			end
			r.props[key] = value
			if key == "Scale" and r.ClassName == "UIScale" then
				assert(value >= 0)
			end
		end
		if r.propSignals[key] then
			r.propSignals[key]:Fire()
		end
		if r._events.Changed then
			r._events.Changed:Fire(key)
		end
	end
	meta.__tostring = function(inst)
		return raw(inst).Name
	end
	sim._tagSignal = tagSignal
	sim._newSignal = function()
		return newSignal(sim)
	end
end

function Sim:_copyArgs(...)
	local sim = self
	local function copy(v, depth)
		if type(v) == "function" or type(v) == "thread" then
			return nil
		end
		if type(v) ~= "table" or sim.IsInstance(v) then
			return v
		end
		assert(depth < 50, "remote argument nested too deeply / cyclic")
		assert(getmetatable(v) == nil, "remote arguments lose their metatables")
		local hasNumber, hasString = false, false
		local out = {}
		for k, x in v do
			if type(k) == "number" then
				hasNumber = true
			elseif type(k) == "string" then
				hasString = true
			else
				error("remote tables only support string or number keys, got " .. type(k))
			end
			out[k] = copy(x, depth + 1)
		end
		assert(not (hasNumber and hasString), "mixed table sent through remote")
		return out
	end
	local args = table.pack(...)
	for i = 1, args.n do
		args[i] = copy(args[i], 0)
	end
	return args
end

-- Checks what a real DataStore would refuse.
local function checkStorable(v, path)
	local t = type(v)
	if t == "table" then
		assert(getmetatable(v) == nil, "DataStore: metatable at " .. path)
		local kinds = {}
		for k, x in v do
			kinds[type(k)] = true
			assert(type(k) == "string" or type(k) == "number", "DataStore: bad key type at " .. path)
			checkStorable(x, path .. "." .. tostring(k))
		end
		assert(not (kinds.string and kinds.number), "DataStore: mixed table at " .. path)
		if kinds.number then
			local n = 0
			for _ in v do
				n += 1
			end
			assert(n == #v, "DataStore: sparse array at " .. path)
		end
	else
		assert(t == "string" or t == "boolean" or (t == "number" and v == v and math.abs(v) ~= math.huge) or t == "nil",
			`DataStore: {t} cannot be stored at {path}`)
	end
end

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

-- Services and tree -------------------------------------------------------------------------------

function Sim:_buildTree()
	local sim = self
	local game = self._create("DataModel", true)
	self.game = game
	self._runServices = {}
	self.Clients = {}
	local raw = function(i)
		return rawget(i, "_raw")
	end
	raw(game).Name = "Game"
	raw(game).overrides = { JobId = "sim-server", PlaceId = 1, GameId = 1, PrivateServerId = "", PrivateServerOwnerId = 0, CreatorId = 1, CreatorType = roblox.Enum.CreatorType.User, PlaceVersion = 1 }

	self._services = {}
	for _, name in SERVICES do
		local service = self._create(name, true)
		raw(service).Name = name
		raw(service).Parent = game
		table.insert(raw(game).children, service)
		self._services[name] = service
	end
	self.workspace = self._services.Workspace
	raw(self.workspace).overrides = { Gravity = 196.2 }
	raw(self.workspace).overrides.Gravity = 196.2
	local terrain = self._create("Terrain", true)
	raw(terrain).Parent = self.workspace
	raw(self.workspace).props.Terrain = terrain
	table.insert(raw(self.workspace).children, terrain)

	local function serviceMethods(name, methods)
		raw(self._services[name]).overrides = methods
	end

	raw(game).overrides.GetService = function(_, name)
		local s = self._services[name]
		if not s then
			error(`'{name}' is not a valid Service name (sim)`, 2)
		end
		return s
	end
	raw(game).overrides.BindToClose = function(_, fn)
		table.insert(self._closers, fn)
	end
	raw(game).overrides.IsLoaded = function()
		return true
	end

	serviceMethods("CollectionService", {
		GetTagged = function(_, tag)
			local out = {}
			for inst in sim._tags[tag] or {} do
				if sim.InGame(inst) then
					table.insert(out, inst)
				end
			end
			return out
		end,
		GetInstanceAddedSignal = function(_, tag)
			return sim._tagSignal("+", tag)
		end,
		GetInstanceRemovedSignal = function(_, tag)
			return sim._tagSignal("-", tag)
		end,
		AddTag = function(_, inst, tag)
			inst:AddTag(tag)
		end,
		RemoveTag = function(_, inst, tag)
			inst:RemoveTag(tag)
		end,
		HasTag = function(_, inst, tag)
			return inst:HasTag(tag)
		end,
		GetTags = function(_, inst)
			return inst:GetTags()
		end,
	})

	local guid = 0
	serviceMethods("HttpService", {
		GenerateGUID = function(_, braces)
			guid += 1
			local s = string.format("%08X-0000-4000-8000-%012X", guid * 2654435761 % 2 ^ 32, guid)
			return if braces == false then s else "{" .. s .. "}"
		end,
		JSONEncode = function(_, v)
			return require("@lune/serde").encode("json", v)
		end,
		JSONDecode = function(_, v)
			return require("@lune/serde").decode("json", v)
		end,
	})

	local function store(name)
		sim.StoreData[name] = sim.StoreData[name] or {}
		local data = sim.StoreData[name]
		local function guard()
			sim.task.wait(0.05)
			if sim.StoreFail then
				error("502: API Services rejected request (sim)", 3)
			end
		end
		return {
			GetAsync = function(_, key)
				guard()
				return deepCopy(data[key])
			end,
			SetAsync = function(_, key, value)
				guard()
				checkStorable(value, key)
				data[key] = deepCopy(value)
			end,
			UpdateAsync = function(_, key, fn)
				guard()
				local new = fn(deepCopy(data[key]))
				if new ~= nil then
					checkStorable(new, key)
					data[key] = deepCopy(new)
				end
				return deepCopy(new)
			end,
			RemoveAsync = function(_, key)
				guard()
				local old = data[key]
				data[key] = nil
				return old
			end,
			IncrementAsync = function(_, key, by)
				guard()
				data[key] = (data[key] or 0) + (by or 1)
				return data[key]
			end,
			GetSortedAsync = function(_, ascending, size)
				guard()
				local list = {}
				for k, v in data do
					table.insert(list, { key = k, value = v })
				end
				table.sort(list, function(a, b)
					return if ascending then a.value < b.value else a.value > b.value
				end)
				while #list > size do
					table.remove(list)
				end
				return {
					IsFinished = true,
					GetCurrentPage = function()
						return list
					end,
				}
			end,
		}
	end
	serviceMethods("DataStoreService", {
		GetDataStore = function(_, name)
			return store(name)
		end,
		GetOrderedDataStore = function(_, name)
			return store("ordered_" .. name)
		end,
		GetRequestBudgetForRequestType = function()
			return 100
		end,
	})

	serviceMethods("TextService", {
		FilterStringAsync = function(_, text)
			return {
				GetNonChatStringForBroadcastAsync = function()
					return (text:gsub("badword", "#######"))
				end,
				GetNonChatStringForUserAsync = function()
					return (text:gsub("badword", "#######"))
				end,
			}
		end,
		GetTextSize = function(_, text, size)
			return roblox.Vector2.new(#text * size * 0.5, size)
		end,
	})
	serviceMethods("MarketplaceService", {
		PromptProductPurchase = function() end,
		PromptGamePassPurchase = function() end,
		UserOwnsGamePassAsync = function()
			return false
		end,
		GetProductInfo = function(_, id)
			return { Name = "Product " .. id, PriceInRobux = 99, IsForSale = true }
		end,
	})
	serviceMethods("Debris", {
		AddItem = function(_, item, t)
			sim.task.delay(t or 10, function()
				item:Destroy()
			end)
		end,
	})
	serviceMethods("TweenService", {
		Create = function(_, inst, info, goal)
			local signal = sim._newSignal()
			local tween = { Completed = signal, Instance = inst, TweenInfo = info, PlaybackState = "Begin" }
			for k in goal do
				local _ = inst[k] -- errors for unknown properties
			end
			local token = 0
			function tween.Play(t)
				token += 1
				local mine = token
				local endless = info.RepeatCount < 0
				if not endless then
					sim.task.delay(info.DelayTime + info.Time * (1 + info.RepeatCount) * (if info.Reverses then 2 else 1), function()
						if mine ~= token then
							return
						end
						if not info.Reverses then
							for k, v in goal do
								inst[k] = v
							end
						end
						signal:Fire(roblox.Enum.PlaybackState.Completed)
					end)
				end
			end
			function tween.Cancel()
				token += 1
			end
			tween.Pause = tween.Cancel
			function tween.Destroy() end
			return tween
		end,
		GetValue = function(_, a)
			return a
		end,
	})
	local function silent(...)
		local t = {}
		for _, k in { ... } do
			t[k] = function() end
		end
		return t
	end
	serviceMethods("ContextActionService", silent("BindAction", "UnbindAction", "BindActionAtPriority", "SetTitle", "SetImage", "SetPosition", "UnbindAllActions"))
	raw(self._services.ContextActionService).overrides.GetButton = function()
		return nil
	end
	serviceMethods("SoundService", silent("PlayLocalSound", "SetListener"))
	serviceMethods("ContentProvider", silent("PreloadAsync"))
	serviceMethods("StarterGui", silent("SetCoreGuiEnabled", "SetCore"))
	serviceMethods("BadgeService", silent("AwardBadge", "UserHasBadgeAsync"))
	serviceMethods("PhysicsService", silent("RegisterCollisionGroup", "CollisionGroupSetCollidable"))
	serviceMethods("AnalyticsService", silent("LogEconomyEvent", "LogCustomEvent"))
	serviceMethods("SocialService", silent("PromptGameInvite"))
	raw(self._services.SocialService).overrides.CanSendGameInviteAsync = function()
		return true
	end
	serviceMethods("GuiService", {
		IsTenFootInterface = function()
			return false
		end,
		GetGuiInset = function()
			return roblox.Vector2.new(0, 58), roblox.Vector2.new()
		end,
		TopbarInset = roblox.Rect.new(0, 0, 1280, 58),
		GetScreenResolution = function()
			return roblox.Vector2.new(1280, 720)
		end,
	})
	serviceMethods("UserInputService", {
		TouchEnabled = false,
		KeyboardEnabled = true,
		MouseEnabled = true,
		GamepadEnabled = false,
		GetMouseLocation = function()
			return roblox.Vector2.new(640, 360)
		end,
		GetLastInputType = function()
			return roblox.Enum.UserInputType.MouseMovement
		end,
		IsKeyDown = function()
			return false
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	})
	serviceMethods("ProximityPromptService", {})
	serviceMethods("PolicyService", {
		GetPolicyInfoForPlayerAsync = function()
			return { ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = true }
		end,
	})

	local playersMethods = {
		MaxPlayers = 16,
		GetPlayers = function()
			local out = {}
			for _, p in raw(sim._services.Players).children do
				if raw(p).ClassName == "Player" then
					table.insert(out, p)
				end
			end
			return out
		end,
		GetPlayerByUserId = function(_, id)
			for _, p in raw(sim._services.Players).children do
				if p.UserId == id then
					return p
				end
			end
			return nil
		end,
		GetPlayerFromCharacter = function(_, model)
			for _, p in raw(sim._services.Players).children do
				if model and p.Character == model then
					return p
				end
			end
			return nil
		end,
		GetNameFromUserIdAsync = function(_, id)
			return "User" .. id
		end,
		GetUserThumbnailAsync = function()
			return "rbxassetid://0", true
		end,
	}
	serviceMethods("Players", playersMethods)

	-- source tree: mirrors default.project.json
	local function addDir(entries, parent)
		for _, entry in entries do
			local name, full = entry.name, entry.path
			if entry.children then
				local folder = self._create("Folder")
				folder.Name = name
				folder.Parent = parent
				addDir(entry.children, folder)
			elseif name:match("%.luau$") then
				local class, base = "ModuleScript", name:gsub("%.luau$", "")
				if base:match("%.server$") then
					class, base = "Script", base:gsub("%.server$", "")
				elseif base:match("%.client$") then
					class, base = "LocalScript", base:gsub("%.client$", "")
				end
				local s = self._create(class)
				s.Name = base
				self._sources[s] = { path = full, source = entry.source }
				s.Parent = parent
			end
		end
	end
	local function folder(name, parent)
		local f = self._create("Folder")
		f.Name = name
		f.Parent = parent
		return f
	end
	self.Shared = folder("Shared", self._services.ReplicatedStorage)
	self.Server = folder("Server", self._services.ServerScriptService)
	local sps = folder("StarterPlayerScripts", self._services.StarterPlayer)
	self.ClientFolder = folder("Client", sps)
	addDir(TREE["src/shared"], self.Shared)
	addDir(TREE["src/server"], self.Server)
	addDir(TREE["src/client"], self.ClientFolder)
	-- Specs that do not need the town skip its construction (set by run.luau, see NO_TOWN there).
	if Sim.NoTown then
		self._sources[self.Server.Services.WorldService].source = "return {}"
	end
end

-- Script environments -----------------------------------------------------------------------------

local TweenInfoMock = {
	new = function(time, style, direction, repeatCount, reverses, delayTime)
		return { Time = time or 1, EasingStyle = style, EasingDirection = direction, RepeatCount = repeatCount or 0, Reverses = reverses or false, DelayTime = delayTime or 0, _type = "TweenInfo" }
	end,
}

local function randomMock(sim)
	return {
		new = function(seed)
			-- mulberry32: deterministic, so failures are reproducible
			local state = (seed or (sim._seq + 12345)) % 2 ^ 32
			local r = {}
			function r.NextNumber(_, a, b)
				state = (state + 0x6D2B79F5) % 2 ^ 32
				local t = state
				t = bit32.bxor(t, bit32.rshift(t, 15))
				t = (t * bit32.bor(1, t) % 2 ^ 32)
				t = bit32.bxor(t, bit32.rshift(t, 14))
				local n = (t % 2 ^ 32) / 2 ^ 32
				return if a then a + n * (b - a) else n
			end
			function r.NextInteger(self, a, b)
				return a + math.floor(self:NextNumber() * (b - a + 1))
			end
			function r.NextUnitVector(self)
				return roblox.Vector3.new(self:NextNumber(-1, 1), self:NextNumber(-1, 1), self:NextNumber(-1, 1) + 1e-3).Unit
			end
			function r.Shuffle(self, t)
				for i = #t, 2, -1 do
					local j = self:NextInteger(1, i)
					t[i], t[j] = t[j], t[i]
				end
			end
			function r.Clone()
				return randomMock(sim).new(state)
			end
			return r
		end,
	}
end

-- side: "server" | client object
function Sim:_environment(side)
	local sim = self
	local isServer = side == "server"
	local cache = {}
	local renderSteps = {}
	local runService = self._create("RunService", true)
	rawget(runService, "_raw").overrides = {
		IsServer = function()
			return isServer
		end,
		IsClient = function()
			return not isServer
		end,
		IsStudio = function()
			return sim.IsStudio == true
		end,
		IsRunning = function()
			return true
		end,
		BindToRenderStep = function(_, name, _, fn)
			assert(not isServer, "BindToRenderStep on the server")
			renderSteps[name] = fn
		end,
		UnbindFromRenderStep = function(_, name)
			renderSteps[name] = nil
		end,
	}
	table.insert(self._runServices, { rawget(runService, "_raw"), renderSteps })

	-- side specific view on `game` / `Players.LocalPlayer`
	local gameProxy = setmetatable({}, {
		__index = function(_, key)
			if key == "GetService" then
				return function(_, name)
					if name == "RunService" then
						return runService
					elseif name == "Players" and not isServer then
						return side.Players
					end
					return sim.game:GetService(name)
				end
			end
			local v = sim.game[key]
			if type(v) == "function" then
				return function(_, ...)
					return v(sim.game, ...)
				end
			end
			return v
		end,
	})

	local env
	local function mockTypeof(v)
		if type(v) == "table" then
			if sim.IsInstance(v) or v == gameProxy or (not isServer and v == side.Players) then
				return "Instance"
			elseif rawget(v, "_isConnection") then
				return "RBXScriptConnection"
			elseif rawget(v, "_isSignal") then
				return "RBXScriptSignal"
			elseif rawget(v, "_type") then
				return v._type
			end
		end
		return typeof(v)
	end
	local osMock = setmetatable({
		clock = function()
			return sim.Time
		end,
		time = function(t)
			return if t then os.time(t) else math.floor(sim.Epoch + sim.Time)
		end,
		date = function(fmt, t)
			return os.date(fmt, t or math.floor(sim.Epoch + sim.Time))
		end,
	}, { __index = os })
	env = {
		game = gameProxy,
		workspace = self.workspace,
		task = self.task,
		os = osMock,
		time = function()
			return sim.Time
		end,
		tick = function()
			return sim.Epoch + sim.Time
		end,
		Instance = {
			new = function(className, parent)
				local i = sim._create(className)
				if parent then
					i.Parent = parent
				end
				return i
			end,
		},
		typeof = mockTypeof,
		type = function(v)
			return if type(v) == "table" and sim.IsInstance(v) then "userdata" else type(v)
		end,
		warn = function(...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			table.insert(sim.Warnings, (if isServer then "[S] " else "[C] ") .. table.concat(parts, " "))
		end,
		Random = randomMock(self),
		TweenInfo = TweenInfoMock,
		RaycastParams = {
			new = function()
				return { FilterDescendantsInstances = {}, IgnoreWater = false, _type = "RaycastParams", AddToFilter = function() end }
			end,
		},
		OverlapParams = {
			new = function()
				return { FilterDescendantsInstances = {}, MaxParts = 0, _type = "OverlapParams" }
			end,
		},
	}
	-- luau.load copies the environment table, so it has to be flat
	for key, value in roblox :: any do
		if env[key] == nil then
			env[key] = value
		end
	end

	function env.require(module)
		assert(sim.IsInstance(module), "require expects a ModuleScript, got " .. typeof(module))
		local entry = cache[module]
		if entry then
			if entry.loading then
				error("Requested module was required recursively: " .. module:GetFullName(), 2)
			end
			return entry.value
		end
		entry = { loading = true }
		cache[module] = entry
		local ok, result = pcall(sim._run, sim, module, env)
		if not ok then
			cache[module] = nil
			error(result, 0)
		end
		entry.loading = false
		entry.value = result
		return result
	end
	return env
end

function Sim:_run(scriptInstance, env)
	local src = self._sources[scriptInstance]
	assert(src, "no source for " .. scriptInstance:GetFullName())
	local scriptEnv = table.clone(env)
	scriptEnv.script = scriptInstance
	local fn = luau.load(src.source, { debugName = src.path, environment = scriptEnv, injectGlobals = true, codegenEnabled = false })
	return fn()
end

-- Public test API ---------------------------------------------------------------------------------

-- Boots the server (Main.server), including the town unless Sim.NoTown is set.
function Sim:StartServer()
	self.ServerEnv = self:_environment("server")
	self.task.spawn(function()
		self:_run(self.Server.Main, self.ServerEnv)
	end)
	self:Advance(1)
end

-- require on the server, by path below Server or Shared: sim:Require("Services.DataService"), sim:Require("Shared.PetMath")
function Sim:Require(path, env)
	env = env or self.ServerEnv
	if not env then
		self.ServerEnv = self:_environment("server")
		env = self.ServerEnv
	end
	local node = self.Server
	for i, part in path:split(".") do
		if i == 1 and part == "Shared" then
			node = self.Shared
		else
			local child = node:FindFirstChild(part)
			assert(child, `no module "{path}" ({part} missing in {node:GetFullName()})`)
			node = child
		end
	end
	return env.require(node)
end

function Sim:SpawnCharacter(player)
	if player.Character then
		player.Character:Destroy()
	end
	local character = self._create("Model")
	character.Name = player.Name
	local function part(name, size, cf)
		local p = self._create("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Parent = character
		return p
	end
	local at = roblox.CFrame.new(0, 5, 40)
	local root = part("HumanoidRootPart", roblox.Vector3.new(2, 2, 1), at)
	part("Head", roblox.Vector3.new(1, 1, 1), at + roblox.Vector3.new(0, 2, 0))
	part("UpperTorso", roblox.Vector3.new(2, 2, 1), at)
	character.PrimaryPart = root
	local humanoid = self._create("Humanoid")
	humanoid.Parent = character
	local r = rawget(humanoid, "_raw")
	r.props.MoveDirection = roblox.Vector3.new()
	r.props.Health = 100
	r.props.MaxHealth = 100
	r.props.RootPart = root
	character.Parent = self.workspace
	rawget(player, "_raw").props.Character = character
	player.CharacterAdded:Fire(character)
	return character
end

-- Joins a player (server side). Returns the Player after their data had time to load.
function Sim:AddPlayer(name, userId)
	local player = self._create("Player", true)
	local r = rawget(player, "_raw")
	r.overrides = {}
	if not userId then
		userId = self.NextUserId
		self.NextUserId += 1
	end
	r.Name = name or ("Player" .. userId)
	r.overrides.UserId = userId
	r.overrides.DisplayName = r.Name
	r.overrides.AccountAge = 100
	r.overrides.MembershipType = roblox.Enum.MembershipType.None
	r.overrides.LocaleId = "de-de"
	r.overrides.FollowUserId = 0
	r.overrides.GetJoinData = function()
		return {}
	end
	local gui = self._create("PlayerGui", true)
	gui.Parent = player
	local scripts = self._create("Folder")
	scripts.Name = "PlayerScripts"
	scripts.Parent = player
	player.Parent = self._services.Players
	self._services.Players.PlayerAdded:Fire(player)
	self:SpawnCharacter(player)
	self:Advance(1)
	return player
end

function Sim:RemovePlayer(player)
	if not player.Parent then
		return
	end
	self._services.Players.PlayerRemoving:Fire(player)
	self.Clients[player] = nil
	if player.Character then
		player.Character:Destroy()
	end
	player:Destroy()
end

function Sim:KickMessage(player)
	return rawget(player, "_raw").props.__kicked
end

-- Runs all BindToClose callbacks.
function Sim:Shutdown()
	local pending = #self._closers
	for _, fn in self._closers do
		self.task.spawn(function()
			fn()
			pending -= 1
		end)
	end
	local waited = 0
	while pending > 0 and waited < 30 do
		self:Advance(0.1)
		waited += 0.1
	end
end

function Sim:MoveTo(player, position)
	player.Character:PivotTo(roblox.CFrame.new(position))
end

-- Calls a RemoteFunction as `player` (through Net, with validation and rate limiting).
function Sim:Call(player, name, ...)
	local args = self:_copyArgs(...)
	return self:Await(function()
		local remote = self.Shared:FindFirstChild("NetRemotes"):FindFirstChild(name)
		assert(remote, "no remote " .. name)
		local handler = rawget(remote, "_raw").props.OnServerInvoke
		assert(handler, "no OnServerInvoke for " .. name)
		local result = table.pack(handler(player, table.unpack(args, 1, args.n)))
		local copied = self:_copyArgs(table.unpack(result, 1, result.n))
		return table.unpack(copied, 1, copied.n)
	end)
end

-- Fires a RemoteEvent as `player`.
function Sim:Send(player, name, ...)
	local args = self:_copyArgs(...)
	local remote = self.Shared:FindFirstChild("NetRemotes"):FindFirstChild(name)
	assert(remote, "no remote " .. name)
	remote.OnServerEvent:Fire(player, table.unpack(args, 1, args.n))
	self:Advance(0)
end

-- Records everything the server sends to `player` (works with and without a running client).
-- Returns a list of { Name, Args } that keeps growing.
function Sim:Record(player)
	local log = {}
	self.Clients[player] = self.Clients[player] or { _deliver = function() end }
	local client = self.Clients[player]
	local original = client._deliver
	client._deliver = function(c, remote, args)
		table.insert(log, { Name = remote.Name, Args = args })
		return original(c, remote, args)
	end
	return log
end

-- Boots the whole client for `player`. client.Require("MenuController"), client.Require("Controllers.X").
function Sim:StartClient(player)
	local sim = self
	local existing = self.Clients[player]
	local client = { Player = player, _signals = {}, _pending = {} }
	client.Players = setmetatable({}, {
		__index = function(_, key)
			if key == "LocalPlayer" then
				return player
			end
			local v = sim._services.Players[key]
			if type(v) == "function" then
				return function(_, ...)
					return v(sim._services.Players, ...)
				end
			end
			return v
		end,
	})
	-- OnClientEvent queues until the first connection, as in Roblox
	client._deliver = function(_, remote, args)
		local signal = client._signals[remote]
		if signal and #signal._handlers > 0 then
			signal:Fire(table.unpack(args, 1, args.n))
		else
			client._pending[remote] = client._pending[remote] or {}
			table.insert(client._pending[remote], args)
		end
	end
	if existing then
		local record, real = existing._deliver, client._deliver
		client._deliver = function(c, remote, args)
			record(existing, remote, args)
			real(c, remote, args)
		end
	end
	self.Clients[player] = client

	if not self.workspace.CurrentCamera then
		local camera = self._create("Camera")
		camera.Parent = self.workspace
		rawget(camera, "_raw").overrides = { ViewportSize = roblox.Vector2.new(1280, 720) }
		self.workspace.CurrentCamera = camera
	end

	local env = self:_environment(client)
	-- remotes behave differently on the client: wrap them when Net fetches them
	local wrapped = {}
	local function wrap(remote)
		if wrapped[remote] then
			return wrapped[remote]
		end
		local signal = client._signals[remote] or sim._newSignal()
		client._signals[remote] = signal
		local connect = signal.Connect
		signal.Connect = function(s, fn)
			local conn = connect(s, fn)
			local pending = client._pending[remote]
			if pending then
				client._pending[remote] = nil
				for _, args in pending do
					signal:Fire(table.unpack(args, 1, args.n))
				end
			end
			return conn
		end
		local proxy = {
			Name = remote.Name,
			OnClientEvent = signal,
			FireServer = function(_, ...)
				local args = sim:_copyArgs(...)
				remote.OnServerEvent:Fire(player, table.unpack(args, 1, args.n))
			end,
			InvokeServer = function(_, ...)
				local args = sim:_copyArgs(...)
				sim.task.wait(0.05)
				local handler = rawget(remote, "_raw").props.OnServerInvoke
				while not handler do
					sim.task.wait(0.1)
					handler = rawget(remote, "_raw").props.OnServerInvoke
				end
				local result = table.pack(handler(player, table.unpack(args, 1, args.n)))
				local copied = sim:_copyArgs(table.unpack(result, 1, result.n))
				return table.unpack(copied, 1, copied.n)
			end,
		}
		wrapped[remote] = proxy
		return proxy
	end
	client._wrapRemote = wrap

	-- Net gets its own environment in which NetRemotes:WaitForChild returns the wrapped remotes.
	local shared = self.Shared
	local netModule = shared:FindFirstChild("Net")
	local realRequire = env.require
	local netCache
	env.require = function(module)
		if module == netModule then
			if not netCache then
				local scriptProxy = {
					Parent = setmetatable({
						WaitForChild = function(_, name)
							if name == "NetRemotes" then
								return {
									WaitForChild = function(_, remoteName)
										return wrap(shared:WaitForChild("NetRemotes"):WaitForChild(remoteName))
									end,
								}
							end
							return shared:WaitForChild(name)
						end,
					}, { __index = shared }),
				}
				local src = sim._sources[netModule]
				local netEnv = table.clone(env)
				netEnv.script = scriptProxy
				netCache = luau.load(src.source, {
					debugName = src.path,
					environment = netEnv,
					codegenEnabled = false,
				})()
			end
			return netCache
		end
		return realRequire(module)
	end

	client.Env = env
	client.Require = function(path)
		local node = if path:match("^Shared%.") then self._services.ReplicatedStorage else self.ClientFolder
		for _, part in path:split(".") do
			node = assert(node:FindFirstChild(part), `no client module "{path}"`)
		end
		return env.require(node)
	end
	self.task.spawn(function()
		self:_run(self.ClientFolder.Main, env)
	end)
	self:Advance(2)
	return client
end

-- Finds the first visible GuiButton whose text contains `text` (plain) below `root` and clicks it.
function Sim:Click(player, text, root)
	for _, d in (root or player.PlayerGui):GetDescendants() do
		if d:IsA("TextButton") then
			local found = d.Text:find(text, 1, true)
			if not found then
				for _, label in d:GetDescendants() do
					if label:IsA("TextLabel") and label.Text:find(text, 1, true) then
						found = true
						break
					end
				end
			end
			if found then
				d.Activated:Fire()
				self:Advance(0.3)
				return d
			end
		end
	end
	error(`no button "{text}"`, 2)
end

-- Raises if anything failed in the background. allow: list of plain substrings that are expected.
function Sim:AssertClean(allow)
	local problems = {}
	for _, list in { self.Errors, self.Warnings } do
		for _, message in list do
			local ok = false
			for _, a in allow or {} do
				ok = ok or message:find(a, 1, true) ~= nil
			end
			if not ok then
				table.insert(problems, message)
			end
		end
	end
	if #problems > 0 then
		error("background errors/warnings:\n" .. table.concat(problems, "\n---\n", 1, math.min(#problems, 8)), 2)
	end
end

return Sim
