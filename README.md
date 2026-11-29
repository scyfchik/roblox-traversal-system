# Traversal Helpers

Vault/crawl endpoint selection and motion sampling, extracted from TLS `TraversalService`, `TraversalController` and `TraversalConfig`. Includes direction selection, floor raycasts, clearance checks, body overlap tests and a crawl landing search. This is a geometry library, not a complete movement system.

Place both modules in ServerScriptService (the motion module can also be shared if required). Tagging is not necessary for the helper; set the obstacle's `Traversal` attribute to `Vault` or `Crawl`. Its front/back faces define crossing direction. Obstacles and roots should be upright.

```lua
local Path = require(script.Parent.TraversalPath)
local Motion = require(script.Parent.TraversalMotion)
local solver = Path.new()
-- obstacle and root must be live BaseParts in Workspace
local from, to, direction = solver:Solve(obstacle, root)
if from then
    local lift = Motion.GetLift(root.Position.Y, obstacle.Position.Y + obstacle.Size.Y / 2, 1.6)
    local midpoint = Motion.Sample(obstacle:GetAttribute("Traversal"), root.Position, to, 0.5, lift)
    print(midpoint, direction)
end
solver:Destroy()
```

Use a trusted server-selected obstacle and validate character state, cooldowns and authorization before any actual movement. The result is a candidate endpoint, not a guarantee of collision-free motion along the entire arc. A full integration still needs animation, collision checks along the path, movement cancellation, character lifecycle and replication. Fixed probe dimensions assume a typical avatar. No custom animation assets, vent-grate control or TLS-specific systems included.

Motion tests use a vector shim; raycasts and overlap behavior require Studio verification. AI-assisted extraction/refactoring. No license assigned.
