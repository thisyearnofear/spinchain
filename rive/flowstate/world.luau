-- Cloud Kingdom renderer. The ride crosses a floating lilac ribbon through a
-- cumulus sea; effort warms the sky and flow reveals the dawn cathedral.

type World = {
    rider: Input<Artboard<Data.Ride>>,
    riderInstance: Artboard<Data.Ride>?,
    size: Vector,
    particleCount: Input<number>,
    dawnIntensity: Input<number>,
    streakIntensity: Input<number>,
    cloudDrift: Input<number>,
    vergeSpeed: Input<number>,
    vm: ViewModel?,
    scrollProp: Property<number>?,
    crankProp: Property<number>?,
    flowProp: Property<number>?,
    effortProp: Property<number>?,
    targetLowProp: Property<number>?,
    targetHighProp: Property<number>?,
    fatigueProp: Property<number>?,
    dawnProp: Property<number>?,
    nextWispProp: Property<number>?,
    nextGateProp: Property<number>?,
    atmosphereCanvas: GPUCanvas?,
    atmospherePipeline: GPUPipeline?,
    atmosphereBindGroup: GPUBindGroup?,
    atmosphereUniformBuffer: GPUBuffer?,
    atmosphereUniformBytes: buffer?,
    atmosphereSampler: ImageSampler?,
    sceneCanvas: Canvas?,
    emissionCanvas: Canvas?,
    bloomCanvas: GPUCanvas?,
    postCanvas: GPUCanvas?,
    bloomPipeline: GPUPipeline?,
    postPipeline: GPUPipeline?,
    bloomBindGroup: GPUBindGroup?,
    postBindGroup: GPUBindGroup?,
    postUniformBuffer: GPUBuffer?,
    postUniformBytes: buffer?,
    postSampler: GPUSampler?,
    postImageSampler: ImageSampler?,
    sceneVertices: VertexBuffer?,
    sceneUVs: VertexBuffer?,
    sceneTriangles: TriangleBuffer?,
    seedImage: Image?,
    seedSampler: ImageSampler?,
    seedVertices: VertexBuffer?,
    seedUVs: VertexBuffer?,
    seedTriangles: TriangleBuffer?,
    seedInstances: MeshInstances?,
    catalystPulse: number,
    catalystAge: number,
    prevDawn: number,
    time: number,
    skyBasePaint: Paint,
    skyWarm: Paint,
    hudShadePaint: Paint,
    rainbowPaint: Paint,
    cloudHighlightPaint: Paint,
    horizonPaint: Paint,
    sunPaint: Paint,
    rayPaint: Paint,
    cloudFarPaint: Paint,
    cloudFarShadePaint: Paint,
    cloudMidPaint: Paint,
    cloudMidShadePaint: Paint,
    cloudHighPaint: Paint,
    islandPaint: Paint,
    lanternPaint: Paint,
    ribbonUnderPaint: Paint,
    ribbonPaint: Paint,
    pipingPaint: Paint,
    dashPaint: Paint,
    ribbonGlowPaint: Paint,
    cloudShadowPaint: Paint,
    contactShadowPaint: Paint,
    windPaint: Paint,
    mistPaint: Paint,
    veilPaint: Paint,
    wakePaint: Paint,
    particlePaint: Paint,
    particleFarPaint: Paint,
    glowPaint: Paint,
    wispPaint: Paint,
    wispCorePaint: Paint,
    wispSparkPaint: Paint,
    skySparklePaint: Paint,
    gatePaint: Paint,
    gateHotPaint: Paint,
    birdPaint: Paint,
    whalePaint: Paint,
    landmarkPaint: Paint,
    beaconLinePaint: Paint,
    beaconGlowPaint: Paint,
    landmarkStrokePaint: Paint,
    landmarkGlowPaint: Paint,
    streakPaint: Paint,
    skyRectPath: Path,
    horizonPath: Path,
    sunPath: Path,
    rayPath: Path,
    rainbowPath: Path,
    cloudHighlightPath: Path,
    cloudFarPath: Path,
    cloudFarShadePath: Path,
    cloudMidPath: Path,
    cloudMidShadePath: Path,
    cloudHighPath: Path,
    islandPath: Path,
    lanternPath: Path,
    ribbonUnderPath: Path,
    ribbonPath: Path,
    pipingPath: Path,
    dashPath: Path,
    ribbonGlowPath: Path,
    cloudShadowPath: Path,
    contactShadowPath: Path,
    windPath: Path,
    mistPath: Path,
    veilPath: Path,
    wakePath: Path,
    fatiguePath: Path,
    particlePath: Path,
    particleFarPath: Path,
    wispPath: Path,
    wispCorePath: Path,
    wispSparkPath: Path,
    skySparklePath: Path,
    gatePath: Path,
    gateHotPath: Path,
    birdPath: Path,
    whalePath: Path,
    landmarkPath: Path,
    beaconLinePath: Path,
    beaconGlowPath: Path,
    landmarkLinePath: Path,
    landmarkGlowPath: Path,
    streakPath: Path,
    seeds: { number },
}

local function clamp(v: number, lo: number, hi: number): number
    return math.max(lo, math.min(hi, v))
end

local function mix(a: number, b: number, t: number): number
    return math.floor(a + (b - a) * clamp(t, 0, 1) + 0.5)
end

local function sceneMetrics(size: Vector): (number, number, number)
    local w = if size.x > 0 then size.x else 640
    local h = if size.y > 0 then size.y else 400
    local scale = math.max(0.05, math.min(w / 640, h / 400))
    return scale, (w - 640 * scale) * 0.5, (h - 400 * scale) * 0.5
end

local function rgbaMix(r1: number, g1: number, b1: number, r2: number, g2: number, b2: number, t: number, a: number)
    return Color.rgba(mix(r1, r2, t), mix(g1, g2, t), mix(b1, b2, t), math.floor(clamp(a, 0, 255) + 0.5))
end

local function hash(n: number): number
    local v = (math.sin(n * 12.9898) * 43758.5453) % 1
    if v < 0 then v += 1 end
    return v
end

local function rect(path: Path, x: number, y: number, w: number, h: number)
    path:moveTo(Vector.xy(x, y))
    path:lineTo(Vector.xy(x + w, y))
    path:lineTo(Vector.xy(x + w, y + h))
    path:lineTo(Vector.xy(x, y + h))
    path:close()
end

local function disc(path: Path, cx: number, cy: number, r: number)
    local n = 28
    for i = 0, n do
        local a = (math.pi * 2 * i) / n
        local x = cx + math.cos(a) * r
        local y = cy + math.sin(a) * r
        if i == 0 then path:moveTo(Vector.xy(x, y)) else path:lineTo(Vector.xy(x, y)) end
    end
    path:close()
end

local function ellipse(path: Path, cx: number, cy: number, rx: number, ry: number)
    local n = 24
    for i = 0, n do
        local a = (math.pi * 2 * i) / n
        local x = cx + math.cos(a) * rx
        local y = cy + math.sin(a) * ry
        if i == 0 then path:moveTo(Vector.xy(x, y)) else path:lineTo(Vector.xy(x, y)) end
    end
    path:close()
end

-- A continuous cauliflower mass built from overlapping lobes. Slight seed
-- variation breaks repetition while the shared fill keeps it one cloud.
local function cloudBlob(path: Path, x: number, y: number, s: number, seed: number)
    -- Hand-authored cauliflower contour: uneven towers, scalloped underside
    -- and seed-shifted lobes. This replaces the telltale rows of primitive
    -- ellipses while remaining one efficient filled path per cloud layer.
    local j1 = hash(seed + 11) - 0.5
    local j2 = hash(seed + 23) - 0.5
    local j3 = hash(seed + 37) - 0.5
    local wobble = 0.92 + hash(seed) * 0.16
    local function px(v: number): number return x + v * s * wobble end
    local function py(v: number): number return y + v * s end
    path:moveTo(Vector.xy(px(-43 + j1 * 5), py(8)))
    path:cubicTo(Vector.xy(px(-50), py(1)), Vector.xy(px(-45 + j2 * 4), py(-9)), Vector.xy(px(-34), py(-11 + j3 * 3)))
    path:cubicTo(Vector.xy(px(-31), py(-24 + j1 * 4)), Vector.xy(px(-15), py(-28 + j2 * 5)), Vector.xy(px(-7), py(-18)))
    path:cubicTo(Vector.xy(px(-2), py(-31 + j3 * 4)), Vector.xy(px(17), py(-30 + j1 * 5)), Vector.xy(px(23), py(-17 + j2 * 3)))
    path:cubicTo(Vector.xy(px(36), py(-20 + j3 * 3)), Vector.xy(px(47), py(-9)), Vector.xy(px(43), py(2)))
    path:cubicTo(Vector.xy(px(49), py(9)), Vector.xy(px(38), py(15 + j1 * 3)), Vector.xy(px(28), py(13)))
    path:cubicTo(Vector.xy(px(22), py(20 + j2 * 3)), Vector.xy(px(9), py(19)), Vector.xy(px(3), py(13)))
    path:cubicTo(Vector.xy(px(-5), py(20 + j3 * 3)), Vector.xy(px(-19), py(19 + j1 * 2)), Vector.xy(px(-25), py(13)))
    path:cubicTo(Vector.xy(px(-34), py(17 + j2 * 2)), Vector.xy(px(-45), py(15)), Vector.xy(px(-43 + j1 * 5), py(8)))
    path:close()
end

local function cloudBlobPair(shade: Path, main: Path, x: number, y: number, s: number, seed: number, highlight: Path?)
    cloudBlob(shade, x + 2 * s, y + 5 * s, s, seed)
    cloudBlob(main, x, y, s, seed)
    if highlight then
        ellipse(highlight, x - 10 * s, y - 13 * s, 15 * s, 6.5 * s)
        ellipse(highlight, x + 12 * s, y - 13 * s, 13 * s, 5.5 * s)
    end
end

local function cloudLayer(shade: Path, main: Path, width: number, travel: number, yBase: number, spacing: number, count: number, scaleBase: number, seedBase: number, highlight: Path?)
    local start = travel % spacing
    local cycle = math.floor(travel / spacing)
    for i = -2, count do
        local idx = i + cycle
        local x = i * spacing - start + (hash(idx * 5 + seedBase) - 0.5) * spacing * 0.45
        local y = yBase + (hash(idx * 7 + seedBase) - 0.5) * 30
        local s = scaleBase * (0.82 + hash(idx * 11 + seedBase) * 0.45)
        cloudBlobPair(shade, main, x, y, s, idx + seedBase, highlight)
    end
end

local function cloudTower(shade: Path, main: Path, x: number, baseY: number, s: number, seed: number, highlight: Path?)
    cloudBlobPair(shade, main, x, baseY, 0.88 * s, seed + 1, highlight)
    cloudBlobPair(shade, main, x + 3 * s, baseY - 22 * s, 0.78 * s, seed + 2, highlight)
    cloudBlobPair(shade, main, x - 3 * s, baseY - 43 * s, 0.68 * s, seed + 3, highlight)
    cloudBlobPair(shade, main, x + 2 * s, baseY - 61 * s, 0.58 * s, seed + 4, highlight)
    cloudBlobPair(shade, main, x - 1 * s, baseY - 77 * s, 0.48 * s, seed + 5, highlight)
    cloudBlobPair(shade, main, x + 1 * s, baseY - 91 * s, 0.38 * s, seed + 6, highlight)
end

local function cloudCathedral(shade: Path, main: Path, x: number, baseY: number, s: number, seed: number, highlight: Path?)
    cloudTower(shade, main, x - 54 * s, baseY, 0.72 * s, seed + 10, highlight)
    cloudTower(shade, main, x + 54 * s, baseY, 0.76 * s, seed + 20, highlight)
    cloudBlobPair(shade, main, x, baseY - 79 * s, 0.82 * s, seed + 30, highlight)
    cloudBlobPair(shade, main, x, baseY - 101 * s, 0.68 * s, seed + 40, highlight)
    cloudBlobPair(shade, main, x + 2 * s, baseY - 123 * s, 0.52 * s, seed + 50, highlight)
    cloudBlobPair(shade, main, x - 1 * s, baseY - 141 * s, 0.38 * s, seed + 60, highlight)
end

local function ribbonY(x: number, scroll: number): number
    return 316 + math.sin((x + scroll * 0.13) * 0.012) * 5.5 + math.sin((x + scroll * 0.21) * 0.031) * 1.8
end

local function ribbonSurface(path: Path, width: number, scroll: number, thickness: number, lift: number)
    path:moveTo(Vector.xy(-24, ribbonY(-24, scroll) + lift))
    for x = -24, width + 24, 20 do
        path:lineTo(Vector.xy(x, ribbonY(x, scroll) + lift))
    end
    for x = width + 24, -24, -20 do
        path:lineTo(Vector.xy(x, ribbonY(x, scroll) + lift + thickness))
    end
    path:close()
end

local function ribbonLine(path: Path, width: number, scroll: number, lift: number)
    local first = true
    for x = -24, width + 24, 20 do
        local y = ribbonY(x, scroll) + lift
        if first then path:moveTo(Vector.xy(x, y)) else path:lineTo(Vector.xy(x, y)) end
        first = false
    end
end

local function windRibbon(path: Path, x: number, y: number, len: number, amp: number, phase: number)
    path:moveTo(Vector.xy(x, y))
    for i = 1, 10 do
        local u = i / 10
        path:lineTo(Vector.xy(x + len * u, y + math.sin(phase + u * math.pi * 2) * amp * math.sin(u * math.pi)))
    end
end

local function birdWing(path: Path, x: number, y: number, s: number, flap: number)
    local lift = (3.5 + flap * 5.5) * s
    path:moveTo(Vector.xy(x - 10 * s, y))
    path:cubicTo(Vector.xy(x - 7 * s, y - lift), Vector.xy(x - 3.5 * s, y - lift), Vector.xy(x, y - 1 * s))
    path:cubicTo(Vector.xy(x + 3.5 * s, y - lift), Vector.xy(x + 7 * s, y - lift), Vector.xy(x + 10 * s, y))
end

local function skyWhale(path: Path, x: number, y: number, s: number, seed: number)
    local drift = hash(seed) * 6 - 3
    -- Rounded head, long back, tapered tail and two simple flukes. At the
    -- distant-alpha treatment used here the silhouette reads as a creature
    -- without needing literal detail.
    path:moveTo(Vector.xy(x - 74 * s, y + 2 * s))
    path:cubicTo(Vector.xy(x - 68 * s, y - 22 * s), Vector.xy(x - 34 * s, y - 35 * s), Vector.xy(x + 4 * s, y - 32 * s))
    path:cubicTo(Vector.xy(x + 40 * s, y - 29 * s), Vector.xy(x + 68 * s, y - 14 * s), Vector.xy(x + 78 * s, y - 2 * s))
    path:lineTo(Vector.xy(x + 101 * s, y - 20 * s))
    path:lineTo(Vector.xy(x + 95 * s, y - 1 * s))
    path:lineTo(Vector.xy(x + 103 * s, y + 16 * s))
    path:lineTo(Vector.xy(x + 76 * s, y + 7 * s))
    path:cubicTo(Vector.xy(x + 56 * s, y + 22 * s), Vector.xy(x + 15 * s, y + 27 * s), Vector.xy(x - 22 * s, y + 20 * s))
    path:cubicTo(Vector.xy(x - 48 * s, y + 17 * s), Vector.xy(x - 68 * s, y + 10 * s), Vector.xy(x - 74 * s, y + 2 * s))
    path:close()
    -- Small underside fin.
    path:moveTo(Vector.xy(x - 8 * s, y + 17 * s))
    path:cubicTo(Vector.xy(x + 2 * s, y + 29 * s), Vector.xy(x + 15 * s, y + 31 * s), Vector.xy(x + 22 * s, y + 22 * s + drift * 0.2))
    path:cubicTo(Vector.xy(x + 9 * s, y + 21 * s), Vector.xy(x, y + 18 * s), Vector.xy(x - 8 * s, y + 17 * s))
    path:close()
end

local function ellipticalArch(path: Path, x: number, baseY: number, rx: number, height: number)
    for i = 0, 28 do
        local a = math.pi + math.pi * i / 28
        local px = x + math.cos(a) * rx
        local py = baseY + math.sin(a) * height
        if i == 0 then path:moveTo(Vector.xy(px, py)) else path:lineTo(Vector.xy(px, py)) end
    end
end

local function crystalShard(path: Path, x: number, y: number, w: number, h: number, lean: number)
    path:moveTo(Vector.xy(x, y))
    path:lineTo(Vector.xy(x + w * 0.52 + lean, y - h * 0.42))
    path:lineTo(Vector.xy(x + w * 0.18 + lean, y - h))
    path:lineTo(Vector.xy(x - w * 0.55 + lean, y - h * 0.36))
    path:close()
end

local function arc(path: Path, cx: number, cy: number, radius: number)
    for i = 0, 32 do
        local a = math.pi + (math.pi * i) / 32
        local x = cx + math.cos(a) * radius
        local y = cy + math.sin(a) * radius
        if i == 0 then path:moveTo(Vector.xy(x, y)) else path:lineTo(Vector.xy(x, y)) end
    end
end

local function drawBirds(self: World, renderer: Renderer, w: number, scroll: number, dawn: number)
    -- A small migrating flock gives the kingdom independent life. Birds fly
    -- with the weather rather than the road station, so they continue moving
    -- even when the rider soft-pedals.
    self.birdPath:reset()
    for i = 0, 5 do
        local seed = hash(3600 + i * 19)
        local depth = 0.35 + hash(3610 + i) * 0.65
        local bx = ((seed * 997 + self.time * (7 + depth * 9) + scroll * (0.018 + depth * 0.018)) % (w + 170)) - 85
        local by = 58 + hash(3620 + i) * 128 + math.sin(self.time * 0.7 + i) * 5
        local bs = 0.48 + depth * 0.52
        local flap = 0.5 + math.sin(self.time * (4.2 + depth * 2.2) + i * 1.31) * 0.5
        birdWing(self.birdPath, bx, by, bs, flap)
    end
    self.birdPaint.color = rgbaMix(24, 38, 74, 116, 87, 128, dawn, 62 + math.floor(30 * dawn))
    renderer:drawPath(self.birdPath, self.birdPaint)

    -- Two distant sky whales migrate on their own slow weather paths. They
    -- are deliberately large, quiet silhouettes rather than collectible noise:
    -- a memorable creature layer that makes the kingdom feel inhabited.
    self.whalePath:reset()
    for i = 0, 1 do
        local seed = 3700 + i * 31
        local depth = 0.45 + i * 0.32
        local station = if i == 0 then 950 else 2750
        local wx = 290 + station - scroll + math.sin(self.time * 0.18 + i * 1.7) * 34
        local wy = 104 + i * 68 + math.sin(self.time * 0.34 + i * 2.1) * 9
        local ws = 0.62 + depth * 0.46 + math.sin(self.time * 0.22 + i) * 0.025
        skyWhale(self.whalePath, wx, wy, ws, seed)
    end
    self.whalePaint.color = rgbaMix(52, 67, 111, 172, 132, 184, dawn, 52 + math.floor(24 * dawn))
    renderer:drawPath(self.whalePath, self.whalePaint)
end

local function drawRouteLandmarks(self: World, renderer: Renderer, w: number, scroll: number, flow: number, dawn: number)
    -- Authored route landmarks. The ride is a fixed seventy-five second
    -- journey, so these are one-off beats rather than endlessly repeating
    -- scenery: Moon Gate, Cathedral Door, Prismfield and Sun Gate. They give
    -- the road a sense of destination and let the art escalate with progress.
    self.landmarkPath:reset()
    self.landmarkLinePath:reset()
    self.landmarkGlowPath:reset()
    self.beaconLinePath:reset()
    self.beaconGlowPath:reset()

    -- Distant destination beacon. A miniature Sun Gate remains visible on the
    -- horizon for most of the journey, so the rider is always chasing a legible
    -- promise rather than pedaling through unrelated scenery. As the physical
    -- final gate approaches, the beacon yields to it.
    do
        local handoff = clamp((scroll - 2920) / 430, 0, 1)
        local beaconAlpha = 1 - handoff
        if beaconAlpha > 0.02 then
            local bx = w * 0.78 - scroll * 0.012
            local by = 128 + math.sin(self.time * 0.25) * 2.5
            local bs = 0.43 + dawn * 0.08
            ellipticalArch(self.beaconLinePath, bx, by + 58 * bs, 58 * bs, 92 * bs)
            ellipse(self.beaconLinePath, bx, by - 4 * bs, 21 * bs, 21 * bs)
            for k = 0, 7 do
                local a = k * math.pi / 4
                local inner = 28 * bs
                local outer = (36 + (k % 2) * 6) * bs
                self.beaconLinePath:moveTo(Vector.xy(bx + math.cos(a) * inner, by - 4 * bs + math.sin(a) * inner))
                self.beaconLinePath:lineTo(Vector.xy(bx + math.cos(a) * outer, by - 4 * bs + math.sin(a) * outer))
            end
            disc(self.beaconGlowPath, bx, by - 4 * bs, 12 * bs)
        end
    end

    -- 1. Moon Gate: the first promise that this is a inhabited cloud kingdom.
    do
        local x = 290 + 720 - scroll
        if x > -150 and x < w + 150 then
            local baseY = ribbonY(x, scroll) + 9
            ellipticalArch(self.landmarkLinePath, x, baseY, 64, 118)
            ellipticalArch(self.landmarkLinePath, x, baseY, 47, 95)
            local moonProximity = 1 - clamp(math.abs(x - 290) / 230, 0, 1)
            if moonProximity > 0.03 then
                for ring = 0, 1 do
                    local breathe = math.sin(self.time * 2.4 + ring * 1.4) * 4 * moonProximity
                    ellipticalArch(self.landmarkLinePath, x, baseY, 72 + ring * 15 + breathe, 126 + ring * 15 + breathe)
                end
            end
            cloudBlob(self.landmarkPath, x - 62, baseY - 5, 0.68, 3100)
            cloudBlob(self.landmarkPath, x + 62, baseY - 5, 0.72, 3101)
            cloudBlob(self.landmarkPath, x, baseY - 103, 0.48, 3102)
            disc(self.landmarkPath, x - 42, baseY - 138, 15)
            ellipse(self.landmarkLinePath, x - 42, baseY - 138, 16, 16)
            for k = 0, 4 do
                local u = 0.22 + k * 0.14
                local a = math.pi + math.pi * u
                local lx = x + math.cos(a) * 48
                local ly = baseY + math.sin(a) * 95
                self.landmarkLinePath:moveTo(Vector.xy(lx, ly))
                self.landmarkLinePath:lineTo(Vector.xy(lx, ly + 8 + (k % 2) * 5))
                disc(self.landmarkGlowPath, lx, ly + 10 + (k % 2) * 5, 2.2)
            end
        end
    end

    -- 2. Cathedral Door: twin close-passing towers make the climb feel like
    -- moving through architecture rather than past endless background decor.
    do
        local x = 290 + 1600 - scroll
        if x > -190 and x < w + 190 then
            local baseY = ribbonY(x, scroll) + 10
            cloudTower(self.landmarkPath, self.landmarkPath, x - 104, baseY, 0.96, 3200)
            cloudTower(self.landmarkPath, self.landmarkPath, x + 104, baseY, 1.02, 3300)
            ellipticalArch(self.landmarkLinePath, x, baseY - 8, 96, 108)
            for side = -1, 1, 2 do
                for level = 0, 4 do
                    local wx = x + side * (96 + hash(3310 + level) * 12)
                    local wy = baseY - 24 - level * (19 + hash(3320 + level) * 4)
                    rect(self.landmarkGlowPath, wx - 1.8, wy - 4.5, 3.6, 8 + math.sin(self.time * (1.4 + level * 0.17) + side) * 1.4)
                end
            end
            for k = 0, 6 do
                local u = k / 6
                local px = x - 54 + u * 108
                local py = baseY - 82 + math.sin(u * math.pi) * -12
                disc(self.landmarkGlowPath, px, py, 1.8 + (k % 2) * 0.5)
            end
        end
    end

    -- 3. Prismfield: breakthrough is preceded by refracted color and sharp
    -- mineral forms, a deliberate contrast to the soft cumulus language.
    do
        local x = 290 + 2450 - scroll
        if x > -170 and x < w + 170 then
            for j = -3, 3 do
                if j ~= 0 then
                    local seed = hash(3400 + j * 13)
                    local sideGap = if j < 0 then -18 else 18
                    local px = x + sideGap + j * 34 + (seed - 0.5) * 12
                    local py = ribbonY(px, scroll) + 16 - hash(3410 + j) * 20
                    local shardW = 13 + hash(3420 + j) * 9
                    local shardH = 42 + hash(3430 + j) * 42
                    local refractLean = (seed - 0.5) * 12 + math.sin(self.time * (0.9 + seed) + j) * (1.5 + flow * 2.4)
                    crystalShard(self.landmarkPath, px, py, shardW, shardH, refractLean)
                    crystalShard(self.landmarkGlowPath, px + 1, py - 6, shardW * 0.38, shardH * 0.48, refractLean * 0.58)
                end
            end
            crystalShard(self.landmarkPath, x, 174, 15, 42, 3)
            crystalShard(self.landmarkGlowPath, x + 1, 169, 6, 22, 2)
            windRibbon(self.landmarkLinePath, x - 82, ribbonY(x, scroll) - 72, 164, 10, self.time * 1.3)
            windRibbon(self.landmarkLinePath, x - 60, ribbonY(x, scroll) - 104, 120, 7, self.time * 1.7 + 2)
        end
    end

    -- 4. Sun Gate: the final destination reads as a luminous portal before
    -- the finish card appears.
    do
        local x = 290 + 3450 - scroll
        if x > -180 and x < w + 180 then
            local baseY = ribbonY(x, scroll) + 8
            ellipticalArch(self.landmarkLinePath, x, baseY, 76, 128)
            ellipse(self.landmarkLinePath, x, baseY - 132, 34, 34)
            for k = 0, 11 do
                local a = k * math.pi / 6
                local inner = 43
                local outer = 57 + (k % 2) * 9
                self.landmarkLinePath:moveTo(Vector.xy(x + math.cos(a) * inner, baseY - 132 + math.sin(a) * inner))
                self.landmarkLinePath:lineTo(Vector.xy(x + math.cos(a) * outer, baseY - 132 + math.sin(a) * outer))
            end
            cloudBlob(self.landmarkPath, x - 72, baseY - 2, 0.68, 3500)
            cloudBlob(self.landmarkPath, x + 72, baseY - 2, 0.7, 3501)
            disc(self.landmarkGlowPath, x, baseY - 132, 17 + math.sin(self.time * 1.8) * (1.5 + dawn * 2.5))
        end
    end

    local beaconHandoff = 1 - clamp((scroll - 2920) / 430, 0, 1)
    self.beaconLinePaint.color = rgbaMix(155, 232, 219, 255, 210, 145, dawn, math.floor((34 + 32 * dawn + 18 * flow) * beaconHandoff))
    renderer:drawPath(self.beaconLinePath, self.beaconLinePaint)
    self.beaconGlowPaint.color = Color.rgba(255, 211, 126, math.floor((28 + 34 * dawn + 22 * flow) * beaconHandoff))
    renderer:drawPath(self.beaconGlowPath, self.beaconGlowPaint)

    self.landmarkPaint.color = rgbaMix(70, 82, 127, 244, 226, 239, dawn, 92 + math.floor(54 * dawn))
    renderer:drawPath(self.landmarkPath, self.landmarkPaint)
    self.landmarkStrokePaint.color = rgbaMix(155, 232, 219, 255, 209, 141, dawn, 55 + math.floor(45 * flow) + math.floor(25 * dawn))
    renderer:drawPath(self.landmarkLinePath, self.landmarkStrokePaint)
    self.landmarkGlowPaint.color = Color.rgba(255, 209, 120, 20 + math.floor(35 * flow) + math.floor(25 * dawn))
    renderer:drawPath(self.landmarkGlowPath, self.landmarkGlowPaint)

end

function init(self: World, context: Context): boolean
    -- GPU Canvas carries the atmospheric sky. The vector world remains fully
    -- functional without it, so shader availability never becomes a gameplay
    -- dependency; when present it replaces the flat poster-like sky entirely.
    local shader = context:shader('atmosphere')
    local canvas = context:gpuCanvas({ width = 640, height = 400 })
    if shader and canvas then
        self.atmosphereCanvas = canvas
        self.atmosphereUniformBytes = buffer.create(32)
        self.atmosphereUniformBuffer = GPUBuffer.new({ size = 32, usage = 'uniform' })
        self.atmospherePipeline = GPUPipeline.new({
            vertex = shader,
            fragment = shader,
            vertexLayout = {},
            colorTargets = { { format = canvas.format } },
        })
        if self.atmospherePipeline and self.atmosphereUniformBuffer then
            self.atmosphereBindGroup = GPUBindGroup.new({
                layout = self.atmospherePipeline:getBindGroupLayout(0),
                ubos = {
                    { slot = 0, buffer = self.atmosphereUniformBuffer, offset = 0, size = 32 },
                },
            })
            self.atmosphereSampler = ImageSampler('clamp', 'clamp', 'bilinear')
        end
    end

    -- Unified scene post-process. The vector world is rendered into a fixed
    -- 640x400 2D canvas, bright/emissive color is extracted and horizontally
    -- blurred into one GPU canvas, then a second pass completes the vertical
    -- blur while compositing the sampled scene over a procedural lit sky.
    -- Every resource is optional: if any piece is unavailable the draw path
    -- falls back to the original direct vector renderer.
    local postShader = context:shader('postprocess')
    self.sceneCanvas = context:canvas({ width = 640, height = 400 })
    self.emissionCanvas = context:canvas({ width = 640, height = 400 })
    self.bloomCanvas = context:gpuCanvas({ width = 640, height = 400 })
    self.postCanvas = context:gpuCanvas({ width = 640, height = 400 })
    if postShader and self.sceneCanvas and self.emissionCanvas and self.bloomCanvas and self.postCanvas then
        self.postUniformBytes = buffer.create(32)
        self.postUniformBuffer = GPUBuffer.new({ size = 32, usage = 'uniform' })
        self.postSampler = GPUSampler.new({ min = 'linear', mag = 'linear', wrapU = 'clamp-to-edge', wrapV = 'clamp-to-edge' })
        self.postImageSampler = ImageSampler('clamp', 'clamp', 'bilinear')
        self.bloomPipeline = GPUPipeline.new({
            vertex = postShader,
            fragment = { module = postShader, entryPoint = 'blur_h' },
            vertexLayout = {},
            colorTargets = { { format = self.bloomCanvas.format } },
        })
        self.postPipeline = GPUPipeline.new({
            vertex = postShader,
            fragment = { module = postShader, entryPoint = 'composite' },
            vertexLayout = {},
            colorTargets = { { format = self.postCanvas.format } },
        })
        if self.bloomPipeline and self.postPipeline and self.postUniformBuffer and self.postSampler and self.sceneCanvas.image then
            local sceneView = self.sceneCanvas.image:view()
            local emissionView = self.emissionCanvas.image:view()
            local resizedBloomBindGroup = GPUBindGroup.new({
                layout = self.bloomPipeline:getBindGroupLayout(0),
                ubos = { { slot = 0, buffer = self.postUniformBuffer, offset = 0, size = 32 } },
                textures = { { slot = 1, view = emissionView } },
                samplers = { { slot = 2, sampler = self.postSampler } },
            })
            local resizedPostBindGroup = GPUBindGroup.new({
                layout = self.postPipeline:getBindGroupLayout(0),
                ubos = { { slot = 0, buffer = self.postUniformBuffer, offset = 0, size = 32 } },
                textures = {
                    { slot = 1, view = sceneView },
                    { slot = 3, view = self.bloomCanvas:colorView() },
                },
                samplers = { { slot = 2, sampler = self.postSampler } },
            })
            if resizedBloomBindGroup and resizedPostBindGroup then
                self.bloomBindGroup = resizedBloomBindGroup
                self.postBindGroup = resizedPostBindGroup
            end
        end
    end

    -- A dynamic lens mesh for the offscreen world texture. Vertices are
    -- rewritten each frame; UVs and indices stay static. The mesh extends
    -- beyond the stage so nonlinear distortion never exposes empty edges.
    do
        local cols = 12
        local rows = 8
        local sceneUVs = VertexBuffer()
        local sceneTriangles = TriangleBuffer()
        for row = 0, rows do
            for col = 0, cols do
                sceneUVs:add(Vector.xy(col / cols, row / rows))
            end
        end
        for row = 0, rows - 1 do
            for col = 0, cols - 1 do
                local a = row * (cols + 1) + col
                local b = a + 1
                local c = a + cols + 1
                local d = c + 1
                sceneTriangles:add(a, c, b)
                sceneTriangles:add(b, c, d)
            end
        end
        self.sceneVertices = VertexBuffer()
        self.sceneUVs = sceneUVs
        self.sceneTriangles = sceneTriangles
    end

    -- Mesh-instanced windborne seeds: one textured quad drawn dozens of times
    -- per frame. This is the modern Rive instancing path rather than hundreds
    -- of individual vector nodes.
    self.seedImage = context:image('seedSprite')
    if self.seedImage then
        self.seedSampler = ImageSampler('clamp', 'clamp', 'bilinear')
        local vertices = VertexBuffer()
        local uvs = VertexBuffer()
        local triangles = TriangleBuffer()
        vertices:add(Vector.xy(-8, -8), Vector.xy(8, -8), Vector.xy(8, 8), Vector.xy(-8, 8))
        uvs:add(Vector.xy(0, 0), Vector.xy(1, 0), Vector.xy(1, 1), Vector.xy(0, 1))
        triangles:add(0, 1, 2)
        triangles:add(0, 2, 3)
        self.seedVertices = vertices
        self.seedUVs = uvs
        self.seedTriangles = triangles
        self.seedInstances = MeshInstances()
    end

    local vm = context:viewModel()
    if vm == nil then
        return true
    end
    self.vm = vm
    self.scrollProp = vm:getNumber('scroll')
    self.crankProp = vm:getNumber('crankAngle')
    self.flowProp = vm:getNumber('flow')
    self.effortProp = vm:getNumber('effort')
    self.targetLowProp = vm:getNumber('targetLow')
    self.targetHighProp = vm:getNumber('targetHigh')
    self.fatigueProp = vm:getNumber('fatigue')
    self.dawnProp = vm:getNumber('dawn')
    self.nextWispProp = vm:getNumber('nextWisp')
    self.nextGateProp = vm:getNumber('nextGate')

    -- Instantiate the rider as a component inside the world rather than
    -- placing it as a separate nested artboard. This is the modern scripted
    -- component pattern and, just as importantly, lets the world own z-depth:
    -- background → contact shadow → rider → airborne wisps/foreground mist.
    local riderProp = vm:getViewModel('rider')
    local riderVM = if riderProp then riderProp.value else nil
    if riderVM then
        self.riderInstance = self.rider:instance(riderVM)
    else
        self.riderInstance = self.rider:instance(Data.Ride.new())
    end
    return true
end

function resize(self: World, size: Vector)
    self.size = size
end

function advance(self: World, seconds: number): boolean
    self.time += math.min(seconds, 0.05)
    local dawn = if self.dawnProp then self.dawnProp.value else 0
    if dawn > 0.55 and self.prevDawn <= 0.55 then
        self.catalystPulse = 1
        self.catalystAge = 0
    end
    self.prevDawn = dawn
    self.catalystPulse = math.max(0, self.catalystPulse - seconds * 0.62)
    self.catalystAge += seconds
    if self.riderInstance then
        self.riderInstance:advance(math.min(seconds, 0.05))
    end
    return true
end

function draw(self: World, finalRenderer: Renderer)
    local viewW = if self.size.x > 0 then self.size.x else 640
    local viewH = if self.size.y > 0 then self.size.y else 400
    local scale, offsetX, offsetY = sceneMetrics(self.size)
    local scroll = if self.scrollProp then self.scrollProp.value else 0
    local flow = clamp(if self.flowProp then self.flowProp.value else 0, 0, 1)
    local effort = clamp(if self.effortProp then self.effortProp.value else 0, 0, 1)
    local fatigue = clamp(if self.fatigueProp then self.fatigueProp.value else 0, 0, 1)
    local dawnInput = if self.dawnProp then self.dawnProp.value else flow
    local dawn = clamp(dawnInput * self.dawnIntensity, 0, 1)

    -- The smooth twilight/pastel sky gradients live in the artboard and
    -- Ride Phase state machine; scripted light and weather sit above them.

    -- Portrait containers letterbox the fixed gameplay stage. Rather than
    -- leaving dead chrome above and below it, continue the cloud kingdom
    -- across the full viewport; the playfield remains a crisp 640x400 stage
    -- while the atmosphere behaves like a responsive environment.
    if offsetY > 8 then
        local gameBottom = offsetY + 400 * scale
        local topY = math.max(42, offsetY * 0.46)
        local bottomY = gameBottom + math.max(48, (viewH - gameBottom) * 0.48)
        local outerCount = math.max(3, math.ceil(viewW / 130) + 1)

        self.cloudHighPath:reset()
        cloudLayer(self.cloudHighPath, self.cloudHighPath, viewW, scroll * 0.022 + self.time * 0.7, topY, 132, outerCount, 0.78, 710)
        self.cloudHighPaint.color = rgbaMix(47, 57, 98, 236, 244, 255, dawn, 74 + math.floor(42 * dawn))
        finalRenderer:drawPath(self.cloudHighPath, self.cloudHighPaint)

        self.cloudHighPath:reset()
        cloudLayer(self.cloudHighPath, self.cloudHighPath, viewW, scroll * 0.052 + self.time * 1.1 + 90, bottomY, 148, outerCount + 1, 1.02, 810)
        self.cloudHighPaint.color = rgbaMix(42, 48, 88, 224, 210, 238, dawn, 88 + math.floor(42 * dawn))
        finalRenderer:drawPath(self.cloudHighPath, self.cloudHighPaint)
    end

    -- A restrained warm wash binds the clouds and ribbon into the reveal.
    if dawn > 0.01 then
        self.skyRectPath:reset()
        rect(self.skyRectPath, 0, 0, viewW, viewH)
        self.skyWarm.color = Color.rgba(255, 164 + math.floor(34 * dawn), 116, math.floor(12 * dawn))
        finalRenderer:drawPath(self.skyRectPath, self.skyWarm)
    end

    local postprocess = false
    local renderer = finalRenderer
    local textureScale = 1
    if self.sceneCanvas and self.emissionCanvas and self.bloomCanvas and self.postCanvas and self.bloomPipeline and self.postPipeline and self.bloomBindGroup and self.postBindGroup and self.postUniformBuffer and self.postUniformBytes and self.postSampler and self.postImageSampler then
        -- Render the offscreen vector scene at the same scale it will be
        -- presented, capped at 2x. This preserves vector crispness on wide
        -- desktop windows instead of bilinearly magnifying a 640px texture.
        textureScale = clamp(scale, 0.75, 2)
        local targetW = math.max(480, math.floor(640 * textureScale + 0.5))
        local targetH = math.max(300, math.floor(400 * textureScale + 0.5))
        if self.sceneCanvas.width ~= targetW or self.sceneCanvas.height ~= targetH then
            self.sceneCanvas:resize(targetW, targetH)
            self.emissionCanvas:resize(targetW, targetH)
            self.bloomCanvas:resize(targetW, targetH)
            self.postCanvas:resize(targetW, targetH)
            -- Resize invalidates texture views; recreate only the two small
            -- bind groups that reference them.
            local sceneView = self.sceneCanvas.image:view()
            local emissionView = self.emissionCanvas.image:view()
            self.bloomBindGroup = GPUBindGroup.new({
                layout = self.bloomPipeline:getBindGroupLayout(0),
                ubos = { { slot = 0, buffer = self.postUniformBuffer, offset = 0, size = 32 } },
                textures = { { slot = 1, view = emissionView } },
                samplers = { { slot = 2, sampler = self.postSampler } },
            })
            self.postBindGroup = GPUBindGroup.new({
                layout = self.postPipeline:getBindGroupLayout(0),
                ubos = { { slot = 0, buffer = self.postUniformBuffer, offset = 0, size = 32 } },
                textures = {
                    { slot = 1, view = sceneView },
                    { slot = 3, view = self.bloomCanvas:colorView() },
                },
                samplers = { { slot = 2, sampler = self.postSampler } },
            })
        end
        renderer = self.sceneCanvas:beginFrame({ clearColor = Color.rgba(0, 0, 0, 0) })
        postprocess = true
    end

    renderer:save()
    -- The breakthrough gets one restrained camera move: a 4.5% push-in around
    -- the rider that arrives and leaves over roughly two seconds. It is small
    -- enough not to disturb input readability, but large enough to make the
    -- dawn catalyst feel authored rather than purely procedural.
    local cameraPulse = 0
    if self.catalystAge < 1.8 then
        cameraPulse = math.sin((self.catalystAge / 1.8) * math.pi)
    end
    local zoom = 1 + cameraPulse * 0.045
    local focalX = 292
    local focalY = 238
    local crank = if self.crankProp then self.crankProp.value else 0
    if postprocess then
        local camX = focalX * (1 - zoom) + math.sin(crank) * effort * 0.75
        local camY = focalY * (1 - zoom) + math.sin(crank * 2) * effort * 1.15
        renderer:transform(Mat2D.values(zoom * textureScale, 0, 0, zoom * textureScale, camX * textureScale, camY * textureScale))
    else
        local camScale = scale * zoom
        local camX = offsetX + focalX * scale * (1 - zoom) + math.sin(crank) * effort * 0.75 * scale
        local camY = offsetY + focalY * scale * (1 - zoom) + math.sin(crank * 2) * effort * 1.15 * scale
        renderer:transform(Mat2D.values(camScale, 0, 0, camScale, camX, camY))
    end
    local w = 640
    local h = 400

    -- Procedural GPU atmosphere: this is the modern replacement for a flat
    -- gradient backdrop. It is drawn inside the design-space transform, so the
    -- responsive playfield scaling remains exact.
    if not postprocess and self.atmosphereCanvas and self.atmospherePipeline and self.atmosphereBindGroup and self.atmosphereUniformBuffer and self.atmosphereUniformBytes and self.atmosphereSampler then
        local bytes = self.atmosphereUniformBytes
        buffer.writef32(bytes, 0, self.time)
        buffer.writef32(bytes, 4, dawn)
        buffer.writef32(bytes, 8, flow)
        buffer.writef32(bytes, 12, effort)
        buffer.writef32(bytes, 16, scroll)
        buffer.writef32(bytes, 20, 640 / 400)
        buffer.writef32(bytes, 24, self.catalystPulse)
        buffer.writef32(bytes, 28, textureScale)
        self.atmosphereUniformBuffer:write(bytes, 0)
        local pass = self.atmosphereCanvas:beginRenderPass({
            color = {
                { loadOp = 'clear', storeOp = 'store', clearColor = { 0.05, 0.09, 0.2, 1 } },
            },
        })
        pass:setPipeline(self.atmospherePipeline)
        pass:setBindGroup(0, self.atmosphereBindGroup)
        pass:draw(3)
        pass:finish()
        renderer:drawImage(self.atmosphereCanvas.image, self.atmosphereSampler, 'softLight', 1)
    end

    -- A single soft top vignette protects the HUD through the pastel reveal.
    self.skyRectPath:reset()
    rect(self.skyRectPath, 0, 0, w, 72)
    self.hudShadePaint.color = Color.rgba(10, 20, 44, 24 + math.floor(14 * dawn))
    renderer:drawPath(self.skyRectPath, self.hudShadePaint)

    -- Horizon glow and sun sit behind the cloud sea, not in front of it.
    self.horizonPath:reset()
    ellipse(self.horizonPath, w * 0.72, 178, 112, 44)
    self.horizonPaint.color = Color.rgba(255, 210, 155, math.floor((2 + 18 * dawn) * dawn))
    renderer:drawPath(self.horizonPath, self.horizonPaint)

    if dawn > 0.02 then
        self.sunPath:reset()
        disc(self.sunPath, w * 0.72, 112 + (1 - dawn) * 64, 26 + dawn * 10)
        self.sunPaint.color = Color.rgba(255, 205, 134, math.floor(38 * dawn))
        renderer:drawPath(self.sunPath, self.sunPaint)
    end

    if dawn > 0.22 then
        self.rayPath:reset()
        local sx = w * 0.72
        local sy = 112 + (1 - dawn) * 64
        for i = 0, 3 do
            local endY = 286 + i * 25
            local spread = 22 + i * 25
            self.rayPath:moveTo(Vector.xy(sx - 8, sy + 8))
            self.rayPath:lineTo(Vector.xy(sx - 150 - spread, endY))
            self.rayPath:lineTo(Vector.xy(sx - 86 - spread, endY + 22))
            self.rayPath:close()
        end
        self.rayPaint.color = Color.rgba(255, 220, 160, math.floor((dawn - 0.22) * 30))
        renderer:drawPath(self.rayPath, self.rayPaint)
    end

    -- The Cloud Kingdom signature: a pastel spectrum arch revealed by flow.
    if dawn > 0.18 then
        local colors = {
            { 255, 159, 210 },
            { 255, 205, 145 },
            { 155, 232, 219 },
            { 143, 205, 255 },
            { 205, 174, 244 },
        }
        local alpha = math.floor((dawn - 0.18) * 34)
        for band = 0, 4 do
            self.rainbowPath:reset()
            arc(self.rainbowPath, w * 0.58, 326, 218 - band * 13)
            local c = colors[band + 1]
            self.rainbowPaint.color = Color.rgba(c[1], c[2], c[3], alpha)
            renderer:drawPath(self.rainbowPath, self.rainbowPaint)
        end
    end

    -- Far cumulus sea: dense overlapping masses below the floating ribbon.
    self.cloudFarShadePath:reset()
    self.cloudFarPath:reset()
    self.cloudHighlightPath:reset()
    cloudLayer(self.cloudFarShadePath, self.cloudFarPath, w, scroll * 0.055 + self.time * 0.8, 360, 88, 9, 0.84, 100, self.cloudHighlightPath)
    cloudLayer(self.cloudFarShadePath, self.cloudFarPath, w, scroll * 0.075 + self.time * 0.55, 392, 104, 8, 1.02, 300, self.cloudHighlightPath)
    self.cloudFarShadePaint.color = rgbaMix(43, 51, 86, 126, 98, 169, dawn, 148)
    renderer:drawPath(self.cloudFarShadePath, self.cloudFarShadePaint)
    self.cloudFarPaint.color = rgbaMix(73, 86, 128, 255, 244, 230, dawn, 112 + math.floor(28 * dawn))
    renderer:drawPath(self.cloudFarPath, self.cloudFarPaint)
    self.cloudHighlightPaint.color = rgbaMix(118, 133, 177, 255, 224, 190, dawn, 18 + math.floor(26 * dawn))
    renderer:drawPath(self.cloudHighlightPath, self.cloudHighlightPaint)

    -- High weather drifts even when the rider stops.
    self.cloudHighPath:reset()
    cloudLayer(self.cloudHighPath, self.cloudHighPath, w, self.time * self.cloudDrift + scroll * 0.025, 105, 164, 7, 0.68, 700)
    self.cloudHighPaint.color = rgbaMix(82, 96, 138, 255, 250, 252, dawn, 54 + math.floor(62 * dawn))
    renderer:drawPath(self.cloudHighPath, self.cloudHighPaint)

    -- Cloud cathedral silhouettes are the world-scale landmark. They are soft
    -- at first, then catch the warm reveal as flow rises.
    self.cloudMidShadePath:reset()
    self.cloudMidPath:reset()
    self.cloudHighlightPath:reset()
    self.lanternPath:reset()
    local cathedralSpacing = 940
    local cathedralTravel = scroll * 0.23
    local cathedralStart = cathedralTravel % cathedralSpacing
    local cathedralCycle = math.floor(cathedralTravel / cathedralSpacing)
    for i = -1, 2 do
        local idx = i + cathedralCycle
        local x = i * cathedralSpacing - cathedralStart + 430 + (hash(idx + 41) - 0.5) * 120
        local cs = 1.0 + hash(idx + 4) * 0.18
        cloudCathedral(self.cloudMidShadePath, self.cloudMidPath, x, 331, cs, idx * 3.1, self.cloudHighlightPath)
        -- Pinpoint warm windows inside the cloud towers give the cathedral
        -- architectural scale rather than reading as another generic cloud.
        for side = -1, 1, 2 do
            local tx = x + side * 54 * cs
            for level = 0, 2 do
                local wy = 314 - level * (17 + hash(idx + level) * 4) * cs
                rect(self.lanternPath, tx - 1.8 * cs, wy - 5.2 * cs, 3.6 * cs, 10.4 * cs)
            end
        end
        disc(self.lanternPath, x, 331 - 91 * cs, 3.2 * cs)
    end
    self.cloudMidShadePaint.color = rgbaMix(50, 58, 96, 126, 98, 169, dawn, 122)
    renderer:drawPath(self.cloudMidShadePath, self.cloudMidShadePaint)
    self.cloudMidPaint.color = rgbaMix(99, 111, 153, 255, 239, 224, dawn, 94 + math.floor(30 * dawn))
    renderer:drawPath(self.cloudMidPath, self.cloudMidPaint)
    renderer:drawPath(self.cloudHighlightPath, self.cloudHighlightPaint)
    self.lanternPaint.color = Color.rgba(255, 205, 112, 60 + math.floor(90 * flow) + math.floor(35 * dawn))
    renderer:drawPath(self.lanternPath, self.lanternPaint)

    -- Mid-level banks pass more quickly and give the sea volume.
    self.cloudMidShadePath:reset()
    self.cloudMidPath:reset()
    self.cloudHighlightPath:reset()
    cloudLayer(self.cloudMidShadePath, self.cloudMidPath, w, scroll * 0.17 + self.time * 1.15, 260, 146, 7, 1.05, 500, self.cloudHighlightPath)
    self.cloudMidShadePaint.color = rgbaMix(49, 56, 94, 122, 94, 164, dawn, 124)
    renderer:drawPath(self.cloudMidShadePath, self.cloudMidShadePaint)
    self.cloudMidPaint.color = rgbaMix(105, 116, 157, 255, 241, 226, dawn, 98 + math.floor(30 * dawn))
    renderer:drawPath(self.cloudMidPath, self.cloudMidPaint)
    renderer:drawPath(self.cloudHighlightPath, self.cloudHighlightPaint)

    -- Floating islands and their wind ribbons give the kingdom authored scale.
    self.islandPath:reset()
    self.windPath:reset()
    local islandSpacing = 500
    local islandTravel = scroll * 0.13
    local islandStart = islandTravel % islandSpacing
    local islandCycle = math.floor(islandTravel / islandSpacing)
    for i = -1, 3 do
        local idx = i + islandCycle
        local x = i * islandSpacing - islandStart + 130 + hash(idx + 71) * 180
        local y = 150 + hash(idx + 72) * 76
        local s = 0.54 + hash(idx + 73) * 0.26
        cloudBlob(self.islandPath, x, y, s, idx + 200)
        windRibbon(self.windPath, x - 34 * s, y + 10 * s, 82 * s, 6 * s, self.time * 1.7 + idx)
        windRibbon(self.windPath, x - 8 * s, y + 13 * s, 62 * s, 5 * s, self.time * 1.45 + idx + 1.5)
    end
    self.islandPaint.color = rgbaMix(91, 104, 148, 255, 250, 252, dawn, 112 + math.floor(74 * dawn))
    renderer:drawPath(self.islandPath, self.islandPaint)
    self.windPaint.color = Color.rgba(155, 232, 219, 38 + math.floor(58 * flow))
    renderer:drawPath(self.windPath, self.windPaint)

    drawBirds(self, renderer, w, scroll, dawn)
    drawRouteLandmarks(self, renderer, w, scroll, flow, dawn)

    -- The road is no longer asphalt: it is a sculpted floating ribbon with a
    -- plum underside, warm lilac deck and mint piping, adapted from Cloud Kingdom.
    self.ribbonUnderPath:reset()
    ribbonSurface(self.ribbonUnderPath, w, scroll, 18, 5)
    self.ribbonUnderPaint.color = rgbaMix(61, 48, 96, 147, 117, 191, dawn, 235)
    renderer:drawPath(self.ribbonUnderPath, self.ribbonUnderPaint)

    self.ribbonPath:reset()
    ribbonSurface(self.ribbonPath, w, scroll, 12, 0)
    self.ribbonPaint.color = rgbaMix(113, 102, 159, 246, 232, 252, dawn, 255)
    renderer:drawPath(self.ribbonPath, self.ribbonPaint)

    if flow > 0.02 then
        self.ribbonGlowPath:reset()
        ribbonSurface(self.ribbonGlowPath, w, scroll, 6, 4)
        self.ribbonGlowPaint.color = Color.rgba(255, 202, 124, math.floor(55 * flow))
        renderer:drawPath(self.ribbonGlowPath, self.ribbonGlowPaint)
    end

    self.pipingPath:reset()
    ribbonLine(self.pipingPath, w, scroll, 1.4)
    ribbonLine(self.pipingPath, w, scroll, 10.8)
    self.pipingPaint.color = Color.rgba(155, 232, 219, 105 + math.floor(95 * flow))
    renderer:drawPath(self.pipingPath, self.pipingPaint)

    self.dashPath:reset()
    local period = 74
    local start = scroll % period
    for i = -1, 11 do
        local x = i * period - start
        local y = ribbonY(x, scroll) + 5.2
        rect(self.dashPath, x, y, 27, 2.4)
    end
    self.dashPaint.color = Color.rgba(255, 240, 204, 82 + math.floor(72 * flow))
    renderer:drawPath(self.dashPath, self.dashPaint)

    -- Moving cloud shadows tie the weather layer to the ribbon. They travel
    -- more slowly than the near mist but faster than the cathedral skyline,
    -- giving the road changing light rather than a uniform flat material.
    self.cloudShadowPath:reset()
    for i = 0, 3 do
        local seed = hash(3900 + i * 23)
        local sx = ((seed * 887 + scroll * (0.34 + i * 0.035) + self.time * 2.2) % (w + 220)) - 110
        local x = w - sx
        local y = ribbonY(x, scroll) + 4.5
        ellipse(self.cloudShadowPath, x, y, 42 + seed * 42, 5.5 + seed * 3)
    end
    self.cloudShadowPaint.color = rgbaMix(31, 35, 77, 103, 70, 133, dawn, 18 + math.floor(12 * (1 - dawn)))
    renderer:drawPath(self.cloudShadowPath, self.cloudShadowPaint)

    -- Contact shadow: small, soft and deck-bound, so the balloon tyres feel
    -- planted rather than pasted over the ribbon.
    self.contactShadowPath:reset()
    ellipse(self.contactShadowPath, 292, ribbonY(292, scroll) + 9.5, 72, 8)
    self.contactShadowPaint.color = Color.rgba(35, 35, 78, 38 + math.floor(16 * dawn))
    renderer:drawPath(self.contactShadowPath, self.contactShadowPaint)

    -- The rider now lives at the correct depth in the scene graph: above the
    -- ribbon/contact shadow, below collectible sparkles and near weather.
    if self.riderInstance then
        renderer:save()
        local riderGround = ribbonY(292, scroll)
        local riderY = 99 + (riderGround - 316)
        local slope = math.atan2(ribbonY(326, scroll) - ribbonY(258, scroll), 68) * 0.72
        local riderScale = 1.52
        local rc = math.cos(slope) * riderScale
        local rs = math.sin(slope) * riderScale
        local pivotX = 84
        local pivotY = 128
        local baseX = 162
        local baseY = riderY
        local riderTx = baseX + pivotX * riderScale - (rc * pivotX - rs * pivotY)
        local riderTy = baseY + pivotY * riderScale - (rs * pivotX + rc * pivotY)
        renderer:transform(Mat2D.values(rc, rs, -rs, rc, riderTx, riderTy))
        self.riderInstance:draw(renderer)
        renderer:restore()
    end

    -- Pedaling churns the cloud ribbon into a physical wake. Puffs are tied
    -- to cumulative station rather than wall-clock randomness, so they trail
    -- backward with the same motion contract as the road and verge.
    self.wakePath:reset()
    if effort > 0.07 then
        local wakeCycle = 260
        for i = 0, 13 do
            local seed = hash(4100 + i * 19)
            local phase = (scroll * (1.08 + effort * 0.28) + i * (17 + seed * 9)) % wakeCycle
            local age = phase / wakeCycle
            local x = 264 - phase
            if x > -35 then
                local y = ribbonY(math.max(0, x), scroll) - 2 - age * (22 + seed * 14) + math.sin(self.time * 2.2 + i) * 1.6
                local puffScale = 0.075 + age * (0.16 + seed * 0.08) + effort * 0.035
                cloudBlob(self.wakePath, x + (seed - 0.5) * 12, y, puffScale, 4200 + i)
            end
        end
    end
    self.wakePaint.color = rgbaMix(157, 171, 218, 255, 237, 220, dawn, math.floor(clamp(effort * 58 + flow * 18, 0, 82)))
    renderer:drawPath(self.wakePath, self.wakePaint)

    -- Effort writes luminous wind strokes across the kingdom.
    if effort > 0.12 then
        self.windPath:reset()
        for i = 1, 3 do
            local seed = self.seeds[i * 7]
            local sx = ((seed * 733 + scroll * (0.7 + i * 0.08)) % (w + 170)) - 85
            local x = w - sx
            local y = 132 + ((seed * 431) % 165)
            windRibbon(self.windPath, x, y, 46 + effort * 44, 3 + effort * 5, self.time * 2 + i)
        end
        self.windPaint.color = Color.rgba(155, 232, 219, math.floor((14 + effort * 44) * self.streakIntensity))
        renderer:drawPath(self.windPath, self.windPaint)
    end

    -- Upcoming flow wisps. Stations remain shared with the game script.
    local nextWisp = math.floor(if self.nextWispProp then self.nextWispProp.value else 0)
    self.wispPath:reset()
    self.wispCorePath:reset()
    self.wispSparkPath:reset()
    self.skySparklePath:reset()
    for i = nextWisp, nextWisp + 5 do
        local station = 240 + i * 220
        local x = 290 + station - scroll
        if x > -40 and x < w + 50 then
            local y = 252 + math.sin(station * 0.071) * 24
            local r = 12 + math.sin(scroll * 0.08 + i) * 2
            disc(self.wispPath, x, y, r + 9)
            local crystalRot = math.sin(self.time * 1.8 + i * 0.7) * 0.24
            local cr = math.cos(crystalRot)
            local sr = math.sin(crystalRot)
            local crystalPts = {
                Vector.xy(0, -r * 1.34),
                Vector.xy(r * 0.76, 0),
                Vector.xy(0, r * 1.34),
                Vector.xy(-r * 0.76, 0),
            }
            for pi, pt in ipairs(crystalPts) do
                local px = x + pt.x * cr - pt.y * sr
                local py = y + pt.x * sr + pt.y * cr
                if pi == 1 then
                    self.wispCorePath:moveTo(Vector.xy(px, py))
                else
                    self.wispCorePath:lineTo(Vector.xy(px, py))
                end
            end
            self.wispCorePath:close()
            for k = 0, 2 do
                local a = scroll * 0.055 + i * 1.7 + k * math.pi * 2 / 3
                disc(self.wispSparkPath, x + math.cos(a) * (r + 8), y + math.sin(a) * (r + 6), 1.5 + flow * 0.9)
            end
        end
    end
    -- Tiny four-point sky sparkles: sparse magical detail inspired by the
    -- Cloud Kingdom cover art, kept separate from the larger gameplay wisps.
    for i = 0, 7 do
        local seed = hash(1200 + i * 17)
        local sx = ((seed * 997 + scroll * 0.035 + self.time * 0.35) % (w + 60)) - 30
        local xPos = w - sx
        local yPos = 42 + hash(1300 + i * 19) * 150
        local r = 1.4 + math.max(0, math.sin(self.time * 1.7 + i * 1.3)) * 1.2
        self.skySparklePath:moveTo(Vector.xy(xPos, yPos - r))
        self.skySparklePath:lineTo(Vector.xy(xPos + r, yPos))
        self.skySparklePath:lineTo(Vector.xy(xPos, yPos + r))
        self.skySparklePath:lineTo(Vector.xy(xPos - r, yPos))
        self.skySparklePath:close()
    end
    self.skySparklePaint.color = rgbaMix(190, 220, 255, 255, 237, 190, dawn, 24 + math.floor(42 * dawn))
    renderer:drawPath(self.skySparklePath, self.skySparklePaint)
    self.wispPaint.color = Color.rgba(255, 198, 82, 30 + math.floor(55 * flow))
    renderer:drawPath(self.wispPath, self.wispPaint)
    self.wispSparkPaint.color = Color.rgba(255, 238, 170, 95 + math.floor(95 * flow))
    renderer:drawPath(self.wispSparkPath, self.wispSparkPaint)
    self.wispCorePaint.color = Color.rgba(255, 224, 139, 135 + math.floor(90 * flow))
    renderer:drawPath(self.wispCorePath, self.wispCorePaint)

    -- Cadence gates become mint cloudway markers.
    local nextGate = math.floor(if self.nextGateProp then self.nextGateProp.value else 0)
    self.gatePath:reset()
    self.gateHotPath:reset()
    local targetLow = if self.targetLowProp then self.targetLowProp.value else 0.35
    local targetHigh = if self.targetHighProp then self.targetHighProp.value else 0.65
    local inTargetBand = effort >= targetLow and effort <= targetHigh
    for i = nextGate, nextGate + 2 do
        local station = 520 + i * 440
        local x = 290 + station - scroll
        if x > -55 and x < w + 55 then
            local proximity = 1 - clamp(math.abs(x - 290) / 230, 0, 1)
            local hot = inTargetBand and proximity > 0.18
            local path = if hot then self.gateHotPath else self.gatePath
            local half = 27 + proximity * 7 + math.sin(self.time * 5 + station) * proximity * 1.4
            local baseY = ribbonY(x, scroll) + 10
            local height = 96 + math.sin(station * 0.031) * 8 + proximity * 8
            local topY = baseY - height
            path:moveTo(Vector.xy(x - half, baseY))
            path:lineTo(Vector.xy(x - half, topY + 4))
            path:moveTo(Vector.xy(x + half, baseY))
            path:lineTo(Vector.xy(x + half, topY + 4))
            path:moveTo(Vector.xy(x - half - 5, topY + 4))
            for k = 1, 8 do
                local u = k / 8
                path:lineTo(Vector.xy(x - half - 5 + u * (half + 5) * 2, topY + 4 - math.sin(u * math.pi) * (10 + proximity * 4)))
            end
            if proximity > 0.22 then
                for chevron = 0, 1 do
                    local cy = topY + 22 + chevron * 16 + math.sin(self.time * 4 + station) * 2
                    path:moveTo(Vector.xy(x - 7, cy))
                    path:lineTo(Vector.xy(x, cy + 6))
                    path:lineTo(Vector.xy(x + 7, cy))
                end
            end
        end
    end
    self.gatePaint.color = rgbaMix(155, 232, 219, 35, 164, 190, dawn, 105 + math.floor(48 * flow))
    renderer:drawPath(self.gatePath, self.gatePaint)
    self.gateHotPaint.color = Color.rgba(255, 213, 112, 80 + math.floor(105 * flow))
    renderer:drawPath(self.gateHotPath, self.gateHotPaint)

    -- Cloud pollen/star seeds in two depth populations.
    self.particlePath:reset()
    self.particleFarPath:reset()
    local count = math.max(0, math.min(#self.seeds, math.floor(self.particleCount + 0.5)))
    for i = 1, count do
        local seed = self.seeds[i]
        local lane = seed % 1
        local depth = (seed * 11) % 1
        local isFar = depth < 0.55
        local speed = if isFar then 0.42 + lane * 0.58 else 0.95 + lane * 1.55
        local sx = ((seed * 997 + scroll * speed + self.time * (2 + lane * 3)) % (w + 90)) - 45
        local x = w - sx
        local y = if isFar then 64 + ((seed * 613) % 190) else 108 + ((seed * 613) % 220)
        y += math.sin(scroll * 0.025 + seed * 8 + self.time * 0.8) * (if isFar then 4 else 8)
        local size = if isFar then 0.42 + ((seed * 37) % 1) * 0.72 else 0.75 + ((seed * 37) % 1) * 1.18
        if i % 5 == 0 then
            size += flow * (if isFar then 0.55 else 1.15)
        end
        disc(if isFar then self.particleFarPath else self.particlePath, x, y, size)
    end
    self.particleFarPaint.color = rgbaMix(150, 183, 255, 255, 226, 190, dawn, 24 + math.floor(18 * flow) + math.floor(effort * 8))
    renderer:drawPath(self.particleFarPath, self.particleFarPaint)
    self.particlePaint.color = rgbaMix(162, 216, 255, 255, 238, 205, dawn, 40 + math.floor(30 * flow) + math.floor(effort * 18))
    renderer:drawPath(self.particlePath, self.particlePaint)

    -- Textured seed sprites add recognizable airborne matter impossible to
    -- read in simple vector dots. One instanced mesh draw keeps the cost flat.
    if self.seedImage and self.seedSampler and self.seedVertices and self.seedUVs and self.seedTriangles and self.seedInstances then
        local spriteCount = math.min(42, count)
        self.seedInstances:resize(spriteCount)
        for i = 1, spriteCount do
            local seed = self.seeds[(i * 5) % #self.seeds + 1]
            local lane = seed % 1
            local depth = (seed * 17) % 1
            local speed = 0.55 + lane * 1.8 + depth * 0.6
            local sx = ((seed * 1231 + scroll * speed + self.time * (3 + lane * 4)) % (w + 110)) - 55
            local x = w - sx
            local y = 72 + ((seed * 719) % 245) + math.sin(self.time * (0.8 + lane) + seed * 9) * (5 + depth * 7)
            local spriteScale = 0.28 + depth * 0.68 + flow * 0.10
            local opacity = clamp((0.18 + depth * 0.52) * (0.55 + effort * 0.45 + flow * 0.35), 0, 0.88)
            self.seedInstances:set(i - 1, Mat2D.withScaleAndTranslation(spriteScale, spriteScale, x, y), opacity, 0.32)
        end
        renderer:drawImageMeshInstanced(self.seedImage, self.seedSampler, self.seedVertices, self.seedUVs, self.seedTriangles, self.seedInstances)
    end

    -- Near mist races past the lower edge; this is the cloud-world replacement
    -- for roadside grass and gives speed a close foreground reference.
    self.mistPath:reset()
    cloudLayer(self.mistPath, self.mistPath, w, scroll * (self.vergeSpeed * 1.16) + self.time * 3.8, 372, 232, 4, 0.92, 1500)
    cloudLayer(self.mistPath, self.mistPath, w, scroll * self.vergeSpeed + self.time * 3.2, 410, 132, 7, 0.78, 900)
    cloudLayer(self.mistPath, self.mistPath, w, scroll * (self.vergeSpeed * 1.38) + self.time * 4.4, 438, 248, 4, 1.42, 1400)
    self.mistPaint.color = rgbaMix(83, 91, 132, 246, 235, 244, dawn, 58 + math.floor(30 * flow))
    renderer:drawPath(self.mistPath, self.mistPaint)

    -- Occasional fast near-cloud veils cross in front of the rider. They are
    -- small, translucent and sparse, but they make the depth ordering physical:
    -- the rider is inside the cloudway rather than pasted on its back wall.
    self.veilPath:reset()
    cloudLayer(self.veilPath, self.veilPath, w, scroll * (self.vergeSpeed * 1.54) + self.time * 5.4 + 37, 286, 356, 3, 0.38, 1700)
    cloudLayer(self.veilPath, self.veilPath, w, scroll * (self.vergeSpeed * 1.72) + self.time * 6.2 + 121, 326, 430, 2, 0.48, 1800)
    self.veilPaint.color = rgbaMix(164, 174, 217, 255, 241, 232, dawn, 18 + math.floor(12 * flow) + math.floor(8 * effort))
    renderer:drawPath(self.veilPath, self.veilPaint)

    -- Fine speed streaks remain, but are softer and less literal than rain lines.
    if effort > 0.28 and self.streakIntensity > 0.01 then
        self.streakPath:reset()
        for i = 1, 8 do
            local seed = self.seeds[(i * 3) % #self.seeds + 1]
            local lane = seed % 1
            local sx = ((seed * 761 + scroll * (2.0 + lane * 2.5)) % (w + 140)) - 70
            local x = w - sx
            local y = 150 + ((seed * 421) % 175)
            local len = (8 + lane * 18) * self.streakIntensity
            self.streakPath:moveTo(Vector.xy(x, y))
            self.streakPath:lineTo(Vector.xy(x - len, y + 1.5))
        end
        self.streakPaint.color = Color.rgba(218, 244, 255, math.floor((10 + effort * 28) * self.streakIntensity))
        renderer:drawPath(self.streakPath, self.streakPaint)
    end

    -- Fatigue mist: a subtle red edge when the rider is overcooking it.
    if fatigue > 0.45 then
        local alpha = math.floor((fatigue - 0.45) * 95)
        self.glowPaint.color = Color.rgba(255, 72, 64, alpha)
        self.fatiguePath:reset()
        rect(self.fatiguePath, 0, 0, 22, h)
        rect(self.fatiguePath, w - 22, 0, 22, h)
        renderer:drawPath(self.fatiguePath, self.glowPaint)
    end
    renderer:restore()

    if postprocess and self.sceneCanvas and self.emissionCanvas and self.bloomCanvas and self.postCanvas and self.bloomPipeline and self.postPipeline and self.bloomBindGroup and self.postBindGroup and self.postUniformBuffer and self.postUniformBytes and self.postSampler and self.postImageSampler then
        self.sceneCanvas:endFrame()

        -- Emission is authored as a separate raster channel rather than
        -- guessed from the whole scene. Existing vector light geometry is
        -- reused exactly, so wisps, gates, lanterns, beacon and sun bloom;
        -- the rider and road do not become accidental neon objects.
        local emissionRenderer = self.emissionCanvas:beginFrame({ clearColor = Color.rgba(0, 0, 0, 0) })
        emissionRenderer:save()
        local emissionCamX = focalX * (1 - zoom) + math.sin(crank) * effort * 0.75
        local emissionCamY = focalY * (1 - zoom) + math.sin(crank * 2) * effort * 1.15
        emissionRenderer:transform(Mat2D.values(zoom * textureScale, 0, 0, zoom * textureScale, emissionCamX * textureScale, emissionCamY * textureScale))
        emissionRenderer:drawPath(self.sunPath, self.sunPaint)
        emissionRenderer:drawPath(self.lanternPath, self.lanternPaint)
        emissionRenderer:drawPath(self.beaconGlowPath, self.beaconGlowPaint)
        emissionRenderer:drawPath(self.beaconLinePath, self.beaconLinePaint)
        emissionRenderer:drawPath(self.landmarkGlowPath, self.landmarkGlowPaint)
        emissionRenderer:drawPath(self.landmarkLinePath, self.landmarkStrokePaint)
        emissionRenderer:drawPath(self.wispPath, self.wispPaint)
        emissionRenderer:drawPath(self.wispCorePath, self.wispCorePaint)
        emissionRenderer:drawPath(self.wispSparkPath, self.wispSparkPaint)
        emissionRenderer:drawPath(self.gatePath, self.gatePaint)
        emissionRenderer:drawPath(self.gateHotPath, self.gateHotPaint)
        emissionRenderer:restore()
        self.emissionCanvas:endFrame()

        local bytes = self.postUniformBytes
        buffer.writef32(bytes, 0, self.time)
        buffer.writef32(bytes, 4, dawn)
        buffer.writef32(bytes, 8, flow)
        buffer.writef32(bytes, 12, effort)
        buffer.writef32(bytes, 16, scroll)
        buffer.writef32(bytes, 20, 640 / 400)
        buffer.writef32(bytes, 24, self.catalystPulse)
        buffer.writef32(bytes, 28, textureScale)
        self.postUniformBuffer:write(bytes, 0)

        local bloomPass = self.bloomCanvas:beginRenderPass({
            color = { { loadOp = 'clear', storeOp = 'store', clearColor = { 0, 0, 0, 1 } } },
        })
        bloomPass:setPipeline(self.bloomPipeline)
        local bloomBindGroup: GPUBindGroup? = self.bloomBindGroup
        if bloomBindGroup then
            bloomPass:setBindGroup(0, bloomBindGroup)
            bloomPass:draw(3)
        end
        bloomPass:finish()

        local postPass = self.postCanvas:beginRenderPass({
            color = { { loadOp = 'clear', storeOp = 'store', clearColor = { 0.04, 0.07, 0.16, 1 } } },
        })
        postPass:setPipeline(self.postPipeline)
        local postBindGroup: GPUBindGroup? = self.postBindGroup
        if postBindGroup then
            postPass:setBindGroup(0, postBindGroup)
            postPass:draw(3)
        end
        postPass:finish()

        finalRenderer:save()
        finalRenderer:transform(Mat2D.values(scale, 0, 0, scale, offsetX, offsetY))
        if self.sceneVertices and self.sceneUVs and self.sceneTriangles then
            -- Rider-locked speed lens. Effort/flow widen the world around the
            -- rider rather than merely moving it faster; pedal cadence adds a
            -- tiny breathing component. At rest the mesh is exactly rectangular.
            local cols = 12
            local rows = 8
            local lens = clamp(effort * 0.48 + flow * 0.28 + cameraPulse * 0.34, 0, 1)
            local cadenceBreath = (0.5 + math.sin(crank * 2) * 0.5) * effort * 0.018
            local curve = 0.105 * lens * lens + cadenceBreath
            local anchorX = 292
            local anchorY = 238
            self.sceneVertices:reset()
            for row = 0, rows do
                local v = row / rows
                for col = 0, cols do
                    local u = col / cols
                    local x = -24 + u * 688
                    local y = -16 + v * 432
                    local nx = (x - anchorX) / 344
                    local ny = (y - anchorY) / 236
                    local r2 = clamp(nx * nx + ny * ny, 0, 1)
                    local factor = 1 + curve * (1 - r2)
                    self.sceneVertices:add(Vector.xy(anchorX + (x - anchorX) * factor, anchorY + (y - anchorY) * factor))
                end
            end
            finalRenderer:drawImageMesh(self.sceneCanvas.image, self.postImageSampler, self.sceneVertices, self.sceneUVs, self.sceneTriangles, 'srcOver', 1)
        else
            finalRenderer:drawImage(self.sceneCanvas.image, self.postImageSampler, 'srcOver', 1)
        end
        finalRenderer:drawImage(self.postCanvas.image, self.postImageSampler, 'srcOver', 1)
        finalRenderer:restore()
    end
end

return function(context: Context): Layout<World>
    local seeds: { number } = {}
    for i = 1, 70 do
        seeds[i] = hash(i)
    end
    return {
        rider = late(),
        riderInstance = nil,
        size = Vector.xy(640, 400),
        particleCount = 70,
        dawnIntensity = 1,
        streakIntensity = 1,
        cloudDrift = 2.2,
        vergeSpeed = 0.86,
        time = 0,
        vm = nil,
        scrollProp = nil,
        crankProp = nil,
        flowProp = nil,
        effortProp = nil,
        targetLowProp = nil,
        targetHighProp = nil,
        fatigueProp = nil,
        dawnProp = nil,
        nextWispProp = nil,
        nextGateProp = nil,
        atmosphereCanvas = nil,
        atmospherePipeline = nil,
        atmosphereBindGroup = nil,
        atmosphereUniformBuffer = nil,
        atmosphereUniformBytes = nil,
        atmosphereSampler = nil,
        sceneCanvas = nil,
        emissionCanvas = nil,
        bloomCanvas = nil,
        postCanvas = nil,
        bloomPipeline = nil,
        postPipeline = nil,
        bloomBindGroup = nil,
        postBindGroup = nil,
        postUniformBuffer = nil,
        postUniformBytes = nil,
        postSampler = nil,
        postImageSampler = nil,
        sceneVertices = nil,
        sceneUVs = nil,
        sceneTriangles = nil,
        seedImage = nil,
        seedSampler = nil,
        seedVertices = nil,
        seedUVs = nil,
        seedTriangles = nil,
        seedInstances = nil,
        catalystPulse = 0,
        catalystAge = 99,
        prevDawn = 0,
        skyBasePaint = Paint.with({ color = Color.rgb(12, 22, 48) }),
        skyWarm = Paint.with({ color = Color.rgba(255, 142, 104, 0), blendMode = 'screen' }),
        hudShadePaint = Paint.with({ color = Color.rgba(10, 20, 44, 28), feather = 7 }),
        rainbowPaint = Paint.with({ style = 'stroke', thickness = 3.8, cap = 'round', color = Color.rgba(255, 159, 210, 0), feather = 2.2, blendMode = 'screen' }),
        cloudHighlightPaint = Paint.with({ color = Color.rgba(118, 133, 177, 24), blendMode = 'screen', feather = 2 }),
        horizonPaint = Paint.with({ color = Color.rgba(255, 210, 155, 45), blendMode = 'screen', feather = 18 }),
        sunPaint = Paint.with({ color = Color.rgba(255, 205, 134, 0), blendMode = 'additive', feather = 12 }),
        rayPaint = Paint.with({ color = Color.rgba(255, 220, 160, 0), blendMode = 'screen', feather = 10 }),
        cloudFarPaint = Paint.with({ color = Color.rgba(73, 86, 128, 168) }),
        cloudFarShadePaint = Paint.with({ color = Color.rgba(43, 51, 86, 135) }),
        cloudMidPaint = Paint.with({ color = Color.rgba(105, 116, 157, 145) }),
        cloudMidShadePaint = Paint.with({ color = Color.rgba(49, 56, 94, 112) }),
        cloudHighPaint = Paint.with({ color = Color.rgba(82, 96, 138, 62), blendMode = 'screen', feather = 3 }),
        islandPaint = Paint.with({ color = Color.rgba(91, 104, 148, 120) }),
        lanternPaint = Paint.with({ color = Color.rgba(255, 205, 112, 70), blendMode = 'additive', feather = 2.5 }),
        ribbonUnderPaint = Paint.with({ color = Color.rgba(61, 48, 96, 235) }),
        ribbonPaint = Paint.with({ color = Color.rgba(113, 102, 159, 245) }),
        pipingPaint = Paint.with({ style = 'stroke', thickness = 1.6, cap = 'round', color = Color.rgba(155, 232, 219, 110), blendMode = 'additive' }),
        dashPaint = Paint.with({ color = Color.rgba(255, 240, 204, 90), blendMode = 'screen' }),
        ribbonGlowPaint = Paint.with({ color = Color.rgba(255, 202, 124, 0), blendMode = 'additive', feather = 5 }),
        cloudShadowPaint = Paint.with({ color = Color.rgba(31, 35, 77, 24), feather = 7 }),
        contactShadowPaint = Paint.with({ color = Color.rgba(35, 35, 78, 42), feather = 4 }),
        windPaint = Paint.with({ style = 'stroke', thickness = 1.8, cap = 'round', color = Color.rgba(155, 232, 219, 50), blendMode = 'additive' }),
        mistPaint = Paint.with({ color = Color.rgba(83, 91, 132, 48), feather = 5 }),
        veilPaint = Paint.with({ color = Color.rgba(190, 199, 235, 0), feather = 2.8, blendMode = 'screen' }),
        wakePaint = Paint.with({ color = Color.rgba(196, 205, 242, 0), feather = 2.4, blendMode = 'screen' }),
        particlePaint = Paint.with({ color = Color.rgba(162, 216, 255, 75), blendMode = 'additive' }),
        particleFarPaint = Paint.with({ color = Color.rgba(150, 183, 255, 42), blendMode = 'additive' }),
        glowPaint = Paint.with({ color = Color.rgba(255, 72, 64, 0), blendMode = 'additive', feather = 6 }),
        wispPaint = Paint.with({ color = Color.rgba(255, 198, 82, 30), blendMode = 'additive', feather = 8 }),
        wispCorePaint = Paint.with({ color = Color.rgba(255, 211, 94, 185) }),
        wispSparkPaint = Paint.with({ color = Color.rgba(255, 238, 170, 95), blendMode = 'additive', feather = 1.5 }),
        skySparklePaint = Paint.with({ color = Color.rgba(190, 220, 255, 32), blendMode = 'additive', feather = 1.2 }),
        gatePaint = Paint.with({ style = 'stroke', thickness = 3, cap = 'round', color = Color.rgba(155, 232, 219, 145), blendMode = 'additive', feather = 1.1 }),
        gateHotPaint = Paint.with({ style = 'stroke', thickness = 3.4, cap = 'round', color = Color.rgba(255, 213, 112, 110), blendMode = 'additive', feather = 2.2 }),
        birdPaint = Paint.with({ style = 'stroke', thickness = 1.7, cap = 'round', color = Color.rgba(24, 38, 74, 70) }),
        whalePaint = Paint.with({ color = Color.rgba(52, 67, 111, 38), feather = 1.8 }),
        landmarkPaint = Paint.with({ color = Color.rgba(90, 104, 148, 100) }),
        beaconLinePaint = Paint.with({ style = 'stroke', thickness = 1.7, cap = 'round', color = Color.rgba(155, 232, 219, 45), blendMode = 'additive', feather = 1.1 }),
        beaconGlowPaint = Paint.with({ color = Color.rgba(255, 211, 126, 38), blendMode = 'additive', feather = 5 }),
        landmarkStrokePaint = Paint.with({ style = 'stroke', thickness = 2.6, cap = 'round', color = Color.rgba(155, 232, 219, 120), blendMode = 'additive', feather = 1.2 }),
        landmarkGlowPaint = Paint.with({ color = Color.rgba(255, 209, 120, 70), blendMode = 'additive', feather = 3.2 }),
        streakPaint = Paint.with({ style = 'stroke', thickness = 1.2, cap = 'round', color = Color.rgba(218, 244, 255, 30), blendMode = 'additive' }),
        skyRectPath = Path.new(),
        horizonPath = Path.new(),
        sunPath = Path.new(),
        rayPath = Path.new(),
        rainbowPath = Path.new(),
        cloudHighlightPath = Path.new(),
        cloudFarPath = Path.new(),
        cloudFarShadePath = Path.new(),
        cloudMidPath = Path.new(),
        cloudMidShadePath = Path.new(),
        cloudHighPath = Path.new(),
        islandPath = Path.new(),
        lanternPath = Path.new(),
        ribbonUnderPath = Path.new(),
        ribbonPath = Path.new(),
        pipingPath = Path.new(),
        dashPath = Path.new(),
        ribbonGlowPath = Path.new(),
        cloudShadowPath = Path.new(),
        contactShadowPath = Path.new(),
        windPath = Path.new(),
        mistPath = Path.new(),
        veilPath = Path.new(),
        wakePath = Path.new(),
        fatiguePath = Path.new(),
        particlePath = Path.new(),
        particleFarPath = Path.new(),
        wispPath = Path.new(),
        wispCorePath = Path.new(),
        wispSparkPath = Path.new(),
        skySparklePath = Path.new(),
        gatePath = Path.new(),
        gateHotPath = Path.new(),
        birdPath = Path.new(),
        whalePath = Path.new(),
        landmarkPath = Path.new(),
        beaconLinePath = Path.new(),
        beaconGlowPath = Path.new(),
        landmarkLinePath = Path.new(),
        landmarkGlowPath = Path.new(),
        streakPath = Path.new(),
        seeds = seeds,
        init = init,
        resize = resize,
        advance = advance,
        draw = draw,
    }
end
