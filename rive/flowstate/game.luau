-- Flowstate game loop: alternating pedals / circular dragging become cadence,
-- cadence becomes power, and staying in the requested band builds flow.

type Game = {
    size: Vector,
    pedalImpulse: Input<number>,
    repeatImpulse: Input<number>,
    driveDecay: Input<number>,
    fatigueRate: Input<number>,
    flowGainTime: Input<number>,
    scrollSpeed: Input<number>,
    terrainResistance: Input<number>,
    vm: ViewModel?,
    rider: ViewModel?,
    cadenceOut: Property<number>?,
    effortOut: Property<number>?,
    flowOut: Property<number>?,
    fatigueOut: Property<number>?,
    scoreOut: Property<number>?,
    scrollOut: Property<number>?,
    lowOut: Property<number>?,
    highOut: Property<number>?,
    phaseOut: Property<string>?,
    statusOut: Property<string>?,
    scoreLineOut: Property<string>?,
    startedOut: Property<boolean>?,
    finishedOut: Property<boolean>?,
    flowSecondsOut: Property<number>?,
    rideTimeOut: Property<number>?,
    crankAngleOut: Property<number>?,
    playfieldXOut: Property<number>?,
    playfieldYOut: Property<number>?,
    playfieldScaleOut: Property<number>?,
    nextWispOut: Property<number>?,
    wispHitsOut: Property<number>?,
    wispStreakOut: Property<number>?,
    phaseIndexOut: Property<number>?,
    dawnOut: Property<number>?,
    nextGateOut: Property<number>?,
    gateClearsOut: Property<number>?,
    medalTierOut: Property<number>?,
    rideTime: number,
    drive: number,
    cadence: number,
    flow: number,
    fatigue: number,
    score: number,
    scroll: number,
    flowSeconds: number,
    started: boolean,
    finished: boolean,
    crankAngle: number,
    lastKey: number,
    padLeftDown: boolean,
    padRightDown: boolean,
    dragging: boolean,
    dragMoved: boolean,
    lastAngle: number,
    lastX: number,
    lastY: number,
    rewardStep: number,
    nextWisp: number,
    wispHits: number,
    wispStreak: number,
    wispMessageT: number,
    lastWispHit: boolean,
    nextGate: number,
    gateClears: number,
    gateMessageT: number,
    lastGateClear: boolean,
    finishPulseDone: boolean,
    finishCooldown: number,
    sceneScale: number,
    sceneX: number,
    sceneY: number,
    flash: number,
    burstT: number,
    gateFlash: number,
    gateFlashGood: boolean,
    windSource: AudioSource?,
    dawnSource: AudioSource?,
    tickSource: AudioSource?,
    chimeSource: AudioSource?,
    warningSource: AudioSource?,
    shimmerSource: AudioSource?,
    windSound: AudioSound?,
    shimmerSound: AudioSound?,
    tickCooldown: number,
    wasInZone: boolean,
    lastPhaseIndex: number,
    fatigueWarned: boolean,
    panelPaint: Paint,
    ringPaint: Paint,
    crankPaint: Paint,
    pedalPaint: Paint,
    dimPaint: Paint,
    zonePaint: Paint,
    fillPaint: Paint,
    flowPaint: Paint,
    flashPaint: Paint,
    meterBasePath: Path,
    zonePath: Path,
    fillPath: Path,
    flowBarPath: Path,
    panelPath: Path,
    ringPath: Path,
    crankPath: Path,
    pedalsPath: Path,
    flashPath: Path,
    burstPath: Path,
    burstPaint: Paint,
    gateFlashPath: Path,
    gateFlashPaint: Paint,
}

local RIDE_LENGTH = 75.0

local function sceneMetrics(size: Vector): (number, number, number)
    local w = if size.x > 0 then size.x else 640
    local h = if size.y > 0 then size.y else 400
    local scale = math.max(0.05, math.min(w / 640, h / 400))
    return scale, (w - 640 * scale) * 0.5, (h - 400 * scale) * 0.5
end

local function designPoint(self: any, x: number, y: number): (number, number)
    return (x - self.sceneX) / self.sceneScale, (y - self.sceneY) / self.sceneScale
end

local function clamp(v: number, lo: number, hi: number): number
    return math.max(lo, math.min(hi, v))
end

local function rect(path: Path, x: number, y: number, w: number, h: number)
    path:moveTo(Vector.xy(x, y))
    path:lineTo(Vector.xy(x + w, y))
    path:lineTo(Vector.xy(x + w, y + h))
    path:lineTo(Vector.xy(x, y + h))
    path:close()
end

local function disc(path: Path, cx: number, cy: number, r: number)
    local n = 24
    for i = 0, n do
        local a = (math.pi * 2 * i) / n
        local x = cx + math.cos(a) * r
        local y = cy + math.sin(a) * r
        if i == 0 then
            path:moveTo(Vector.xy(x, y))
        else
            path:lineTo(Vector.xy(x, y))
        end
    end
    path:close()
end

local function pill(path: Path, x: number, y: number, w: number, h: number)
    local r = h * 0.5
    if w <= h then
        disc(path, x + r, y + r, r)
        return
    end
    rect(path, x + r, y, w - h, h)
    disc(path, x + r, y + r, r)
    disc(path, x + w - r, y + r, r)
end

local function angleOf(x: number, y: number, cx: number, cy: number): number
    return math.atan2(y - cy, x - cx)
end

local function wrappedDelta(a: number, b: number): number
    local d = a - b
    while d > math.pi do
        d -= math.pi * 2
    end
    while d < -math.pi do
        d += math.pi * 2
    end
    return d
end

local function bindVm(self: Game, vm: ViewModel)
    self.vm = vm
    self.cadenceOut = vm:getNumber('cadence')
    self.effortOut = vm:getNumber('effort')
    self.flowOut = vm:getNumber('flow')
    self.fatigueOut = vm:getNumber('fatigue')
    self.scoreOut = vm:getNumber('score')
    self.scrollOut = vm:getNumber('scroll')
    self.lowOut = vm:getNumber('targetLow')
    self.highOut = vm:getNumber('targetHigh')
    self.phaseOut = vm:getString('phaseLabel')
    self.statusOut = vm:getString('statusLine')
    self.scoreLineOut = vm:getString('scoreLine')
    self.startedOut = vm:getBoolean('started')
    self.finishedOut = vm:getBoolean('finished')
    self.flowSecondsOut = vm:getNumber('flowSeconds')
    self.rideTimeOut = vm:getNumber('rideTime')
    self.crankAngleOut = vm:getNumber('crankAngle')
    self.playfieldXOut = vm:getNumber('playfieldX')
    self.playfieldYOut = vm:getNumber('playfieldY')
    self.playfieldScaleOut = vm:getNumber('playfieldScale')
    self.nextWispOut = vm:getNumber('nextWisp')
    self.wispHitsOut = vm:getNumber('wispHits')
    self.wispStreakOut = vm:getNumber('wispStreak')
    self.phaseIndexOut = vm:getNumber('phaseIndex')
    self.dawnOut = vm:getNumber('dawn')
    self.nextGateOut = vm:getNumber('nextGate')
    self.gateClearsOut = vm:getNumber('gateClears')
    self.medalTierOut = vm:getNumber('medalTier')
    local riderProp = vm:getViewModel('rider')
    if riderProp ~= nil then
        self.rider = riderProp.value
    end
end

function init(self: Game, context: Context): boolean
    self.windSource = context:audio('wind')
    self.dawnSource = context:audio('dawn')
    self.tickSource = context:audio('tick')
    self.chimeSource = context:audio('chime')
    self.warningSource = context:audio('warning')
    self.shimmerSource = context:audio('shimmer')
    local vm = context:viewModel()
    if vm ~= nil then
        bindVm(self, vm)
    end
    return true
end

function resize(self: Game, size: Vector)
    self.size = size
    self.sceneScale, self.sceneX, self.sceneY = sceneMetrics(size)
end

local function resetRide(self: Game)
    self.rideTime = 0
    self.drive = 0
    self.cadence = 0
    self.flow = 0
    self.fatigue = 0
    self.score = 0
    self.scroll = 0
    self.flowSeconds = 0
    self.started = false
    self.finished = false
    self.crankAngle = 0
    self.rewardStep = 0
    self.nextWisp = 0
    self.wispHits = 0
    self.wispStreak = 0
    self.wispMessageT = 0
    self.nextGate = 0
    self.gateClears = 0
    self.gateMessageT = 0
    self.lastGateClear = false
    self.tickCooldown = 0
    self.wasInZone = false
    self.lastPhaseIndex = 0
    self.fatigueWarned = false
    self.finishPulseDone = false
    self.finishCooldown = 0
    self.flash = 0
    self.burstT = 0
    self.gateFlash = 0
    self.gateFlashGood = false
end

local function pedal(self: Game, amount: number)
    if self.finished then
        if self.finishCooldown <= 0 then
            resetRide(self)
        else
            return
        end
    end
    self.started = true
    self.drive = clamp(self.drive + amount, 0, 1.25)
    self.crankAngle += amount * 2.4
    self.flash = math.min(1, self.flash + amount * 0.45)
    if self.tickCooldown <= 0 and amount >= 0.1 and self.tickSource ~= nil then
        local tick = Audio.play(self.tickSource)
        if tick ~= nil then
            tick.volume = 0.14
        end
        self.tickCooldown = 0.075
    end
end

function keyboardEvent(self: Game, event: KeyboardEvent): boolean
    if event.phase == 'up' then
        return false
    end
    local key = event.key
    local isLeft = key == 65 or key == 97
    local isRight = key == 68 or key == 100
    if isLeft or isRight then
        local alternating = self.lastKey ~= key
        pedal(self, if alternating then self.pedalImpulse else self.repeatImpulse)
        self.lastKey = key
        return true
    end
    return false
end

function gamepadEvent(self: Game, event: GamepadEvent)
    -- Alternating triggers or d-pad directions are the same pedaling action as
    -- A/D. Edge detection keeps an analog trigger hold from pumping the crank.
    local leftDown = event.leftTriggerPressed or event.dpadLeft or event.leftTrigger > 0.45
    local rightDown = event.rightTriggerPressed or event.dpadRight or event.rightTrigger > 0.45
    if event.south and self.finished then
        resetRide(self)
    end
    if leftDown and not self.padLeftDown then
        local alternating = self.lastKey ~= 301
        pedal(self, if alternating then self.pedalImpulse else self.repeatImpulse)
        self.lastKey = 301
    end
    if rightDown and not self.padRightDown then
        local alternating = self.lastKey ~= 302
        pedal(self, if alternating then self.pedalImpulse else self.repeatImpulse)
        self.lastKey = 302
    end
    self.padLeftDown = leftDown
    self.padRightDown = rightDown
end

function pointerDown(self: Game, event: PointerEvent)
    event:hit()
    self.dragging = true
    self.dragMoved = false
    local dx, dy = designPoint(self, event.position.x, event.position.y)
    self.lastX = dx
    self.lastY = dy
    self.lastAngle = angleOf(dx, dy, 72, 323)
end

function pointerMove(self: Game, event: PointerEvent)
    if not self.dragging then
        return
    end
    event:hit()
    local dx, dy = designPoint(self, event.position.x, event.position.y)
    local a = angleOf(dx, dy, 72, 323)
    local d = wrappedDelta(a, self.lastAngle)
    self.lastAngle = a
    local linear = math.abs(dx - self.lastX) + math.abs(dy - self.lastY)
    if linear > 2 then
        self.dragMoved = true
    end
    -- Clockwise circular motion is the strong input; ordinary dragging still helps.
    if d > 0 then
        pedal(self, clamp(d / 4.2, 0, 0.12))
    elseif linear > 5 then
        pedal(self, 0.018)
    end
    self.lastX = dx
    self.lastY = dy
end

function pointerUp(self: Game, event: PointerEvent)
    event:hit()
    if self.dragging and not self.dragMoved then
        -- Touch fallback: tap left/right side like the two keyboard pedals.
        local dx = (event.position.x - self.sceneX) / self.sceneScale
        local key = if dx < 320 then 97 else 100
        local alternating = self.lastKey ~= key
        pedal(self, if alternating then self.pedalImpulse * 0.92 else self.repeatImpulse)
        self.lastKey = key
    end
    self.dragging = false
end

local function phaseFor(t: number): (string, number, number, string)
    if t < 20 then
        return 'warmup', 0.28, 0.78, 'find the rhythm'
    elseif t < 50 then
        return 'night climb', 0.45, 0.92, 'hold the gold band'
    elseif t < 65 then
        return 'breakthrough', 0.62, 1.01, 'push — dawn is close'
    end
    return 'crest', 0.20, 0.85, 'soft pedal to the light'
end

local function writeRider(self: Game, effort: number)
    local rider = self.rider
    if rider == nil then
        return
    end
    local isRiding = rider:getBoolean('isRiding')
    local cadence = rider:getNumber('cadence')
    local effortProp = rider:getNumber('effort')
    local sprint = rider:getBoolean('isSprint')
    local recovery = rider:getBoolean('isRecovery')
    local ready = rider:getBoolean('isReady')
    local tired = rider:getBoolean('isFatigued')
    if isRiding then isRiding.value = self.cadence > 8 end
    if cadence then cadence.value = self.cadence end
    if effortProp then effortProp.value = effort end
    if sprint then sprint.value = effort > 0.76 and self.fatigue < 0.72 end
    if recovery then recovery.value = self.started and effort < 0.32 end
    if ready then ready.value = not self.started end
    if tired then tired.value = self.fatigue > 0.62 end
    local scarf = rider:getNumber('scarfWave')
    if scarf then
        scarf.value = math.sin(self.rideTime * 5.4 + self.crankAngle * 0.22) * (0.045 + effort * 0.105) - 0.025
    end

    local step = math.floor(self.flow * 4)
    if step > self.rewardStep then
        self.rewardStep = step
        local reward = rider:getTrigger('rewardPulse')
        if reward then reward:fire() end
    end
    if self.finished and not self.finishPulseDone then
        self.finishPulseDone = true
        local finish = rider:getTrigger('finishPulse')
        if finish then finish:fire() end
    end
end

function advance(self: Game, seconds: number): boolean
    if self.vm == nil then
        return true
    end
    local dt = math.min(seconds, 0.25)
    self.drive *= math.exp(-self.driveDecay * dt)
    local phaseResistance = if self.rideTime < 20 then 0 elseif self.rideTime < 50 then 0.10 elseif self.rideTime < 65 then 0.17 else -0.04
    local targetCadence = clamp(self.drive, 0, 1) * 118 * (1 - phaseResistance * self.terrainResistance)
    self.cadence += (targetCadence - self.cadence) * (1 - math.exp(-4.5 * dt))
    self.crankAngle += self.cadence * dt * 0.105

    local rawPower = clamp(self.cadence / 112, 0, 1)
    if rawPower > 0.86 then
        self.fatigue = clamp(self.fatigue + dt * self.fatigueRate, 0, 1)
    else
        self.fatigue = clamp(self.fatigue - dt * (0.055 + (0.86 - rawPower) * 0.05), 0, 1)
    end
    local effort = clamp(rawPower * (1 - self.fatigue * 0.46), 0, 1)

    if self.started and not self.finished then
        self.rideTime += dt
        self.scroll += effort * dt * self.scrollSpeed + self.cadence * dt * 0.12
        self.score += effort * dt * 14
    end

    local phase, low, high, hint = phaseFor(self.rideTime)
    local inZone = self.started and effort >= low and effort <= high and self.fatigue < 0.86
    if inZone and not self.wasInZone and self.chimeSource ~= nil then
        local chime = Audio.play(self.chimeSource)
        if chime ~= nil then
            chime.volume = 0.22
        end
    end
    self.wasInZone = inZone
    if inZone then
        self.flow = clamp(self.flow + dt / self.flowGainTime, 0, 1)
        self.flowSeconds += dt
        self.score += dt * 8
    else
        self.flow = clamp(self.flow - dt / 11, 0, 1)
    end

    -- Flow wisps are timing/resonance pickups: the rider does not steer
    -- vertically, so the skill is crossing each wisp while holding the gold band.
    while self.started and not self.finished and self.scroll >= 240 + self.nextWisp * 220 do
        if inZone then
            self.wispHits += 1
            self.wispStreak += 1
            self.flow = clamp(self.flow + 0.09 + math.min(self.wispStreak, 4) * 0.015, 0, 1)
            self.score += 45 + self.wispStreak * 10
            self.flash = 1
            self.burstT = 0.58
            self.lastWispHit = true
            if self.chimeSource ~= nil then
                local chime = Audio.play(self.chimeSource)
                if chime ~= nil then
                    chime.volume = 0.38
                end
            end
        else
            self.wispStreak = 0
            self.flow = clamp(self.flow - 0.055, 0, 1)
            self.lastWispHit = false
        end
        self.wispMessageT = 1.4
        self.nextWisp += 1
    end

    -- Cadence gates are the risk object: crossing one off-band does not end
    -- the ride, but it costs momentum and adds fatigue. Clean gates pay a
    -- smaller reward than wisps and make the target band legible as timing.
    while self.started and not self.finished and self.scroll >= 520 + self.nextGate * 440 do
        if inZone then
            self.gateClears += 1
            self.score += 25
            self.flow = clamp(self.flow + 0.025, 0, 1)
            self.lastGateClear = true
            self.gateFlash = 0.55
            self.gateFlashGood = true
        else
            self.drive *= 0.82
            self.fatigue = clamp(self.fatigue + 0.075, 0, 1)
            self.flow = clamp(self.flow - 0.03, 0, 1)
            self.lastGateClear = false
            self.gateFlash = 0.55
            self.gateFlashGood = false
        end
        self.gateMessageT = 1.4
        self.nextGate += 1
    end

    if self.started and not self.finished and self.rideTime >= RIDE_LENGTH then
        self.finished = true
        self.finishCooldown = 1.2
    end

    self.flash *= math.exp(-5 * dt)
    self.burstT = math.max(0, self.burstT - dt)
    self.gateFlash = math.max(0, self.gateFlash - dt)
    self.wispMessageT = math.max(0, self.wispMessageT - dt)
    self.gateMessageT = math.max(0, self.gateMessageT - dt)
    self.tickCooldown = math.max(0, self.tickCooldown - dt)
    self.finishCooldown = math.max(0, self.finishCooldown - dt)

    -- Continuous wind/road bed. It is restarted when the seamless loop asset
    -- completes; its volume follows effort, fatigue and flow rather than being
    -- a static background loop.
    if self.started and not self.finished and self.windSource ~= nil then
        if self.windSound == nil or self.windSound:completed() then
            self.windSound = Audio.play(self.windSource)
        end
        if self.windSound ~= nil then
            self.windSound.volume = clamp(0.10 + effort * 0.34 + self.flow * 0.15 - self.fatigue * 0.06, 0.04, 0.55)
        end
    elseif self.windSound ~= nil then
        self.windSound.volume = clamp(self.windSound.volume - dt * 0.5, 0, 1)
    end

    -- Flow shimmer: a quiet harmonic layer that fades in with sustained flow.
    -- It gives the dawn transformation an audible atmosphere distinct from
    -- the mechanical wind/pedal bed without adding another one-shot effect.
    if self.started and not self.finished and self.shimmerSource ~= nil then
        if self.flow > 0.04 then
            if self.shimmerSound == nil or self.shimmerSound:completed() then
                self.shimmerSound = Audio.play(self.shimmerSource)
            end
            if self.shimmerSound ~= nil then
                self.shimmerSound.volume = clamp(self.flow * 0.16 + clamp(self.flowSeconds / 50, 0, 1) * 0.07 - self.fatigue * 0.025, 0, 0.24)
            end
        elseif self.shimmerSound ~= nil then
            self.shimmerSound.volume = clamp(self.shimmerSound.volume - dt * 0.35, 0, 1)
        end
    elseif self.shimmerSound ~= nil then
        self.shimmerSound.volume = clamp(self.shimmerSound.volume - dt * 0.5, 0, 1)
    end

    if self.fatigue > 0.72 and not self.fatigueWarned and self.warningSource ~= nil then
        self.fatigueWarned = true
        local warning = Audio.play(self.warningSource)
        if warning ~= nil then
            warning.volume = 0.32
        end
    elseif self.fatigue < 0.5 then
        self.fatigueWarned = false
    end

    if self.cadenceOut then self.cadenceOut.value = self.cadence end
    if self.effortOut then self.effortOut.value = effort end
    if self.flowOut then self.flowOut.value = self.flow end
    if self.fatigueOut then self.fatigueOut.value = self.fatigue end
    if self.scoreOut then self.scoreOut.value = self.score end
    if self.scrollOut then self.scrollOut.value = self.scroll end
    if self.lowOut then self.lowOut.value = low end
    if self.highOut then self.highOut.value = high end
    if self.phaseOut then self.phaseOut.value = phase end
    if self.statusOut then
        if self.finished then
            self.statusOut.value = 'ride complete'
        elseif not self.started then
            self.statusOut.value = 'pedal to wake the road'
        elseif self.gateMessageT > 0 and self.lastGateClear then
            self.statusOut.value = 'clean cadence gate'
        elseif self.gateMessageT > 0 then
            self.statusOut.value = 'gate drag — smooth it out'
        elseif self.wispMessageT > 0 and self.lastWispHit then
            self.statusOut.value = 'flow wisp caught'
        elseif self.wispMessageT > 0 then
            self.statusOut.value = 'wisp missed — hold the band'
        elseif self.fatigue > 0.72 then
            self.statusOut.value = 'ease off — legs burning'
        elseif inZone then
            self.statusOut.value = 'flow building'
        else
            self.statusOut.value = hint
        end
    end
    if self.scoreLineOut then
        self.scoreLineOut.value = string.format('%d flow sec  ·  %d/%d gates  ·  %d pts', math.floor(self.flowSeconds + 0.5), self.gateClears, self.nextGate, math.floor(self.score + 0.5))
    end
    if self.startedOut then self.startedOut.value = self.started end
    if self.finishedOut then self.finishedOut.value = self.finished end
    if self.flowSecondsOut then self.flowSecondsOut.value = self.flowSeconds end
    if self.rideTimeOut then self.rideTimeOut.value = self.rideTime end
    if self.crankAngleOut then self.crankAngleOut.value = self.crankAngle end
    if self.playfieldXOut then self.playfieldXOut.value = self.sceneX end
    if self.playfieldYOut then self.playfieldYOut.value = self.sceneY end
    if self.playfieldScaleOut then self.playfieldScaleOut.value = self.sceneScale end
    if self.nextWispOut then self.nextWispOut.value = self.nextWisp end
    if self.wispHitsOut then self.wispHitsOut.value = self.wispHits end
    if self.wispStreakOut then self.wispStreakOut.value = self.wispStreak end
    if self.nextGateOut then self.nextGateOut.value = self.nextGate end
    if self.gateClearsOut then self.gateClearsOut.value = self.gateClears end
    if self.medalTierOut then
        local perfect = self.nextWisp > 0 and self.wispHits == self.nextWisp and self.nextGate > 0 and self.gateClears == self.nextGate
        self.medalTierOut.value = if perfect and self.flowSeconds >= 45 then 3 elseif self.flowSeconds >= 40 then 2 elseif self.flowSeconds >= 25 then 1 else 0
    end
    local cumulativeDawn = clamp(self.flowSeconds / 50, 0, 1)
    local visualDawn = clamp(math.pow(cumulativeDawn, 1.2) + self.flow * 0.06, 0, 1)
    if self.dawnOut then
        self.dawnOut.value = visualDawn
    end
    local phaseIndex = if self.rideTime < 20 then 0 elseif self.rideTime < 50 then 1 elseif self.rideTime < 65 then 2 else 3
    if phaseIndex == 2 and self.lastPhaseIndex < 2 then
        self.flash = 1
        self.burstT = 0.58
        if self.rider ~= nil then
            local reward = self.rider:getTrigger('rewardPulse')
            if reward then reward:fire() end
        end
        if self.dawnSource ~= nil then
            local dawn = Audio.play(self.dawnSource)
            if dawn ~= nil then
                dawn.volume = 0.36
            end
        end
    end
    self.lastPhaseIndex = phaseIndex
    if self.phaseIndexOut then
        self.phaseIndexOut.value = phaseIndex
    end
    writeRider(self, effort)
    return true
end

function draw(self: Game, renderer: Renderer)
    renderer:save()
    renderer:transform(Mat2D.values(self.sceneScale, 0, 0, self.sceneScale, self.sceneX, self.sceneY))
    -- Power meter and gold target band.
    local x = 390
    local y = 350
    local bw = 190
    local effort = if self.effortOut then self.effortOut.value else 0
    local flow = if self.flowOut then self.flowOut.value else 0
    local low = if self.lowOut then self.lowOut.value else 0.35
    local high = if self.highOut then self.highOut.value else 0.65

    self.meterBasePath:reset()
    pill(self.meterBasePath, x - 8, y - 7, bw + 16, 33)
    self.dimPaint.color = Color.rgba(8, 21, 43, 122)
    renderer:drawPath(self.meterBasePath, self.dimPaint)

    self.zonePath:reset()
    rect(self.zonePath, x + low * bw, y, (high - low) * bw, 8)
    self.zonePaint.color = Color.rgba(255, 201, 105, 62)
    renderer:drawPath(self.zonePath, self.zonePaint)

    self.fillPath:reset()
    if effort * bw > 5 then
        pill(self.fillPath, x, y, effort * bw, 8)
    end
    self.fillPaint.color = Color.rgba(116, 211, 255, 176)
    renderer:drawPath(self.fillPath, self.fillPaint)

    if flow > 0.02 then
        self.flowBarPath:reset()
        if flow * bw > 4 then
            pill(self.flowBarPath, x, y + 14, flow * bw, 4)
        end
        renderer:drawPath(self.flowBarPath, self.flowPaint)
    end

    -- Compact pedal input medallion. It is explicit at rest, then recedes
    -- once the rider has learned the gesture.
    local cx = 72
    local cy = 323
    local controlAlpha = if self.started then 0.62 else 1
    if self.finished then controlAlpha = 0.34 end
    self.panelPath:reset()
    disc(self.panelPath, cx, cy, 32)
    self.panelPaint.color = Color.rgba(8, 21, 43, math.floor(116 * controlAlpha))
    renderer:drawPath(self.panelPath, self.panelPaint)
    self.ringPath:reset()
    disc(self.ringPath, cx, cy, 26)
    self.ringPaint.color = Color.rgba(155, 232, 219, math.floor(122 * controlAlpha))
    renderer:drawPath(self.ringPath, self.ringPaint)

    local a = self.crankAngle
    local ax = cx + math.cos(a) * 16
    local ay = cy + math.sin(a) * 16
    local bx = cx - math.cos(a) * 16
    local by = cy - math.sin(a) * 16
    self.crankPath:reset()
    self.crankPath:moveTo(Vector.xy(ax, ay))
    self.crankPath:lineTo(Vector.xy(cx, cy))
    self.crankPath:lineTo(Vector.xy(bx, by))
    self.crankPaint.color = Color.rgba(232, 242, 248, math.floor(220 * controlAlpha))
    renderer:drawPath(self.crankPath, self.crankPaint)
    self.pedalPaint.color = Color.rgba(255, 201, 105, math.floor(235 * controlAlpha))
    self.pedalsPath:reset()
    disc(self.pedalsPath, ax, ay, 4.5)
    disc(self.pedalsPath, bx, by, 4.5)
    renderer:drawPath(self.pedalsPath, self.pedalPaint)

    if self.flash > 0.02 then
        self.flashPaint.color = Color.rgba(255, 207, 105, math.floor(150 * self.flash))
        self.flashPath:reset()
        disc(self.flashPath, cx, cy, 34 + self.flash * 7)
        renderer:drawPath(self.flashPath, self.flashPaint)
    end

    -- Gate consequence pulse: cool gold for a clean gate, hot red for drag.
    if self.gateFlash > 0 then
        local u = clamp(1 - self.gateFlash / 0.55, 0, 1)
        local alpha = math.floor(170 * (1 - u))
        if self.gateFlashGood then
            self.gateFlashPaint.color = Color.rgba(255, 214, 110, alpha)
        else
            self.gateFlashPaint.color = Color.rgba(255, 82, 72, alpha)
        end
        self.gateFlashPath:reset()
        disc(self.gateFlashPath, 292, 218, 40 + u * 26)
        renderer:drawPath(self.gateFlashPath, self.gateFlashPaint)
    end

    -- Wisp collection burst: radial sparks at the rider, expanding and fading
    -- over roughly half a second so collection feels physical rather than binary.
    if self.burstT > 0 then
        local u = 1 - self.burstT / 0.58
        local alpha = math.floor(135 * (1 - u))
        self.burstPaint.color = Color.rgba(255, 226, 138, alpha)
        self.burstPath:reset()
        local burstX = 292
        local burstY = 218
        for i = 0, 7 do
            local burstA = i * math.pi / 4 + u * 0.8
            local r0 = 8 + u * 14
            local r1 = 18 + u * 34
            self.burstPath:moveTo(Vector.xy(burstX + math.cos(burstA) * r0, burstY + math.sin(burstA) * r0))
            self.burstPath:lineTo(Vector.xy(burstX + math.cos(burstA) * r1, burstY + math.sin(burstA) * r1))
        end
        renderer:drawPath(self.burstPath, self.burstPaint)
    end
    renderer:restore()
end

return function(context: Context): Layout<Game>
    return {
        size = Vector.xy(640, 400),
        pedalImpulse = 0.24,
        repeatImpulse = 0.07,
        driveDecay = 1.55,
        fatigueRate = 0.105,
        flowGainTime = 8.5,
        scrollSpeed = 88,
        terrainResistance = 1,
        vm = nil,
        rider = nil,
        cadenceOut = nil,
        effortOut = nil,
        flowOut = nil,
        fatigueOut = nil,
        scoreOut = nil,
        scrollOut = nil,
        lowOut = nil,
        highOut = nil,
        phaseOut = nil,
        statusOut = nil,
        scoreLineOut = nil,
        startedOut = nil,
        finishedOut = nil,
        flowSecondsOut = nil,
        rideTimeOut = nil,
        crankAngleOut = nil,
        playfieldXOut = nil,
        playfieldYOut = nil,
        playfieldScaleOut = nil,
        rideTime = 0,
        drive = 0,
        cadence = 0,
        flow = 0,
        fatigue = 0,
        score = 0,
        scroll = 0,
        flowSeconds = 0,
        started = false,
        finished = false,
        crankAngle = 0,
        lastKey = 0,
        padLeftDown = false,
        padRightDown = false,
        dragging = false,
        dragMoved = false,
        lastAngle = 0,
        lastX = 0,
        lastY = 0,
        rewardStep = 0,
        nextWisp = 0,
        wispHits = 0,
        wispStreak = 0,
        wispMessageT = 0,
        lastWispHit = false,
        nextGate = 0,
        gateClears = 0,
        gateMessageT = 0,
        lastGateClear = false,
        finishPulseDone = false,
        finishCooldown = 0,
        sceneScale = 1,
        sceneX = 0,
        sceneY = 0,
        flash = 0,
        burstT = 0,
        gateFlash = 0,
        gateFlashGood = false,
        windSource = nil,
        dawnSource = nil,
        tickSource = nil,
        chimeSource = nil,
        warningSource = nil,
        windSound = nil,
        shimmerSound = nil,
        tickCooldown = 0,
        wasInZone = false,
        lastPhaseIndex = 0,
        fatigueWarned = false,
        panelPaint = Paint.with({ color = Color.rgba(6, 18, 28, 170) }),
        ringPaint = Paint.with({ style = 'stroke', thickness = 2, color = Color.rgba(125, 190, 220, 120) }),
        crankPaint = Paint.with({ style = 'stroke', thickness = 3.2, cap = 'round', color = Color.rgb(224, 238, 244) }),
        pedalPaint = Paint.with({ color = Color.rgb(255, 201, 105) }),
        dimPaint = Paint.with({ color = Color.rgba(4, 14, 22, 165) }),
        zonePaint = Paint.with({ color = Color.rgba(255, 201, 105, 54) }),
        fillPaint = Paint.with({ color = Color.rgba(116, 211, 255, 175) }),
        flowPaint = Paint.with({ color = Color.rgba(255, 208, 96, 225), blendMode = 'additive' }),
        flashPaint = Paint.with({ style = 'stroke', thickness = 2, color = Color.rgba(255, 207, 105, 0), blendMode = 'additive' }),
        meterBasePath = Path.new(),
        zonePath = Path.new(),
        fillPath = Path.new(),
        flowBarPath = Path.new(),
        panelPath = Path.new(),
        ringPath = Path.new(),
        crankPath = Path.new(),
        pedalsPath = Path.new(),
        flashPath = Path.new(),
        burstPath = Path.new(),
        burstPaint = Paint.with({ style = 'stroke', thickness = 2, cap = 'round', color = Color.rgba(255, 226, 138, 0), blendMode = 'screen' }),
        gateFlashPath = Path.new(),
        gateFlashPaint = Paint.with({ style = 'stroke', thickness = 3.2, cap = 'round', color = Color.rgba(255, 214, 110, 0), blendMode = 'additive', feather = 2 }),
        init = init,
        resize = resize,
        keyboardEvent = keyboardEvent,
        gamepadEvent = gamepadEvent,
        pointerDown = pointerDown,
        pointerMove = pointerMove,
        pointerUp = pointerUp,
        advance = advance,
        draw = draw,
    }
end
