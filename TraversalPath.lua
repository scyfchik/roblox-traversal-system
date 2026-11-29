local Path = {}
Path.__index = Path

local Config = {LandingClearance = 2.2, CrawlMaxReach = 9, CrawlReachStep = 0.3}
local ROOT_HEIGHT = 3
local BODY_SIZE = Vector3.new(2.2, 4.6, 1.6)
local CRAWL_BODY_SIZE = Vector3.new(2.2, 3, 1.6)

function Path.new()
    local probe = Instance.new("Part")
    probe.Name = "TraversalProbe"
    probe.Size = BODY_SIZE
    probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CanTouch = true, false, false, false
    probe.Transparency = 1
    probe.Parent = workspace
    return setmetatable({Probe = probe}, Path)
end

function Path:Destroy()
    if self.Probe then self.Probe:Destroy(); self.Probe = nil end
end

function Path:BodyFits(candidate, across, overlap, crawl)
    local center = candidate + Vector3.new(0, crawl and -0.5 or 0.4, 0)
    self.Probe.Size = crawl and CRAWL_BODY_SIZE or BODY_SIZE
    self.Probe.CFrame = CFrame.lookAt(center, center + across)
    return #workspace:GetPartsInPart(self.Probe, overlap) == 0
end

function Path:GetPath(part, root)
	local look = part.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.001 then return nil end
	look = look.Unit
	local depth = math.abs(part.Size.Z)
	local side = (root.Position - part.Position):Dot(look) >= 0 and 1 or -1
	local across = -look * side
	local near = part.Position + look * side * (depth / 2 + 0.6)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { root.Parent, part, self.Probe }
	params.RespectCanCollide = true

	local farDistance = depth / 2 + Config.LandingClearance

	local backLanding = tonumber(part:GetAttribute("LandingDistanceBack"))
	if backLanding and side == 1 then farDistance = math.clamp(backLanding, depth / 2 + 0.6, depth / 2 + 12) end

	local probeY = root.Position.Y + 0.5
	if part:GetAttribute("Traversal") == "Vault" then
		probeY = math.max(probeY, part.Position.Y + part.Size.Y / 2 + 1)
	end
	local probeStart = Vector3.new(part.Position.X, probeY, part.Position.Z) + across * (depth / 2 + 0.05)
	local wall = workspace:Raycast(probeStart, across * (farDistance - depth / 2 + 1), params)
	if wall then farDistance = math.min(farDistance, depth / 2 + 0.05 + wall.Distance - 1.3) end
	if farDistance < depth / 2 + 0.5 then return nil end
	local far = part.Position + across * farDistance

	local nearFloor = self:FindFloorY(root.Position, params) or self:FindFloorY(near, params) or root.Position.Y - ROOT_HEIGHT
	local farFloor = self:FindFloorY(Vector3.new(far.X, root.Position.Y, far.Z), params)
	if not farFloor or math.abs(farFloor - nearFloor) > 4 then return nil end
	local landY = farFloor + (root.Position.Y - nearFloor)

	local landing = self:FindClearLanding(part, Vector3.new(far.X, landY, far.Z), across, depth, params, root.Position.Y - nearFloor, nearFloor)
	if not landing then return nil end
	return self:StartPoint(near, root, nearFloor, params), landing, across
end

function Path:StartPoint(near, root, nearFloor, params)
	local holeFloor = self:FindFloorY(near, params)
	local y = root.Position.Y
	if holeFloor and nearFloor and holeFloor > nearFloor then y = y + holeFloor - nearFloor end
	return Vector3.new(near.X, y, near.Z)
end

function Path:FindCrawlThroughLanding(part, root, across, near, depth, params)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = true
	local nearFloor = self:FindFloorY(root.Position, params) or self:FindFloorY(near, params) or root.Position.Y - ROOT_HEIGHT
	local right = Vector3.new(0, 1, 0):Cross(across).Unit
	local step = Config.CrawlReachStep or 0.3
	for distance = depth / 2 + 0.6, Config.CrawlMaxReach or 9, step do
		local point = part.Position + across * distance
		local floor = self:FindFloorY(Vector3.new(point.X, root.Position.Y, point.Z), params)
		if floor and math.abs(floor - nearFloor) <= 4 then
			for _, sideways in ipairs({ 0, 0.8, -0.8, 1.6, -1.6 }) do
				local candidate = Vector3.new(point.X, floor + (root.Position.Y - nearFloor), point.Z) + right * sideways
				if self:BodyFits(candidate, across, overlap, true) then return candidate end
			end
		end
	end
	return nil
end

function Path:FindClearLanding(part, landing, across, depth, params, rootOffset, nearFloor)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = true
	local right = Vector3.new(0, 1, 0):Cross(across).Unit
	local spotCenter = Vector3.new(part.Position.X, landing.Y, part.Position.Z)
	local reach = (landing - spotCenter):Dot(across)
	for _, back in ipairs({ 0, 0.6, 1.2 }) do
		if reach - back < depth / 2 + 0.6 then break end
		for _, sideways in ipairs({ 0, 0.8, -0.8, 1.6, -1.6 }) do
			local candidate = landing - across * back + right * sideways

			local floor = self:FindFloorY(candidate, params)
			if floor and math.abs(floor - nearFloor) <= 4 then
				candidate = Vector3.new(candidate.X, floor + rootOffset, candidate.Z)
				if self:BodyFits(candidate, across, overlap, part:GetAttribute("Traversal") == "Crawl") then return candidate end
			end
		end
	end
	return nil
end

function Path:FindFloorY(position, params)

	local hit = workspace:Raycast(Vector3.new(position.X, position.Y + 1, position.Z), Vector3.new(0, -8, 0), params)
	return hit and hit.Position.Y or nil
end

function Path:Solve(part, root)
    if not self.Probe or not part or not root or not root.Parent or not part.Parent then return nil end
    if not part:IsA("BasePart") or not root:IsA("BasePart") then return nil end
    local kind = part:GetAttribute("Traversal")
    if kind ~= "Vault" and kind ~= "Crawl" then return nil end
    if (root.Position - part.Position).Magnitude > 6 + part.Size.Magnitude / 2 + 2 then return nil end
    local from, to, across = self:GetPath(part, root)
    if from or kind ~= "Crawl" then return from, to, across end
    local look = part.CFrame.LookVector
    look = Vector3.new(look.X, 0, look.Z)
    if look.Magnitude < 0.001 then return nil end
    look = look.Unit
    local depth = math.abs(part.Size.Z)
    local side = (root.Position - part.Position):Dot(look) >= 0 and 1 or -1
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {root.Parent, part, self.Probe}
    params.RespectCanCollide = true
    local near = part.Position + look * side * (depth / 2 + 0.6)
    across = -look * side
    to = self:FindCrawlThroughLanding(part, root, across, near, depth, params)
    if not to then return nil end
    return self:StartPoint(near, root, self:FindFloorY(root.Position, params), params), to, across
end

return Path
