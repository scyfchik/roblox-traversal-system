local Motion = {}

function Motion.GetLift(startY, peak, arcHeight)
    return math.max(0, peak - (startY - 3)) + arcHeight
end

function Motion.Sample(kind, start, target, progress, lift)
    local t = math.clamp(progress, 0, 1)
    if kind == "Crawl" then
        return start:Lerp(target, (1 - math.cos(math.pi * t)) / 2)
    end
    assert(kind == "Vault", "Unknown traversal kind")
    local along = t < 0.5 and 2 * t * t or 1 - ((-2 * t + 2)^2) / 2
    return start:Lerp(target, along) + Vector3.new(0, math.sin(math.pi * t) * lift, 0)
end

return Motion
