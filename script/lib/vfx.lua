--============================================================================================
--[[ DYNAMIC LIGHTS
    Dynamic lights in PWB2 were made to recreate the Teardown weapon's shrinking light volumes.
    Dynamic lights can be attached to a weapons muzzle position if needed
]]
--============================================================================================

local dynLights = {}

---@param p number Who should this light follow
---@param intensity number Starting size of the light
---@param life number How long until the light is gone 
---@param color TVec Light color (Vec(r,g,b))
---@param pos TVec Where the light should stay (if no attachment is found)
---@param attachment string Where the light should attach to the player weapon
function client.VFX_DynLight(p, intensity, life, color, pos, attachment)
    if getSetting('dynlights') ~= 1.0 then return end

    attachment = attachment or false

	-- retreives the f value where Lerp(1-f^GLOBAL_DT) will reach 0.00001 after time t
	life = 0.00001 ^ (1.0 / life)

    table.insert(dynLights, {p, intensity, life, color, VecCopy(pos), attachment})
end

function client.VFX_DynLightDraw()
    for i, light in pairs(dynLights) do
        if light[6] ~= false then
            local toolTrans = GetToolLocationWorldTransform(light[6], light[1])
            if toolTrans then
                light[5] = toolTrans.pos
            else
				light[6] = false
            end
        end

		local usePos = VecAdd(light[5], VecScale(GetPlayerVelocity(light[1]), GLOBAL_DT))
		if light[6] == false then
			usePos = light[5]
		end

		PointLight(
			usePos,
			light[4][1],
			light[4][2],
			light[4][3],
			light[2]
		)

		light[2] = Lerp(light[2] - GLOBAL_DT, 0, 1 - light[3] ^ GLOBAL_DT)
		if light[2] <= 0 then
            table.remove(dynLights, i)
		end
    end
end

--============================================================================================
--[[ VIEWPUNCH
    PWB2's main viewpunch system from the Source engine, 
    uses a simulated spring for smooth movement.
]]
--============================================================================================

local vecPunchAngle    = Vec(0,0,0)
local vecPunchAngleVel = Vec(0,0,0)

function client.PUNCH_Apply()
	if VecLength(vecPunchAngle) <= 0.000001 and VecLength(vecPunchAngleVel) <= 0.000001 then
		vecPunchAngle 	 = Vec(0,0,0)
		vecPunchAngleVel = Vec(0,0,0)
		return
	end

	client.PUNCH_Decay()

	local t = Transform(Vec(), QuatEuler(vecPunchAngle[1], vecPunchAngle[2], vecPunchAngle[3]))
	SetPlayerCameraOffsetTransform(t, true)
end

function client.PUNCH_Decay()
	vecPunchAngle = VecAdd(vecPunchAngle, VecScale(vecPunchAngleVel, GLOBAL_DT))
	local damping = math.max(1 - (9 * GLOBAL_DT), 0)

	vecPunchAngleVel = VecScale(vecPunchAngleVel, damping)

	-- torsional spring
	local springForceMagnitude = math.min(65 * GLOBAL_DT, 2.0)
	vecPunchAngleVel = VecSub(vecPunchAngleVel, VecScale(vecPunchAngle, springForceMagnitude))

	-- don't wrap around
	vecPunchAngle[1] = clamp(vecPunchAngle[1], -89,  89 )
	vecPunchAngle[2] = clamp(vecPunchAngle[2], -179, 179)
	vecPunchAngle[3] = clamp(vecPunchAngle[3], -89,  89 )
end

function client.PUNCH_Axis(axis, punch, mult)
	mult = mult and mult or 20
	vecPunchAngleVel[axis] = vecPunchAngleVel[axis] + punch * mult
end

function client.PUNCH_Vec(punch, mult)
	mult = mult and mult or 20
	vecPunchAngleVel = VecAdd(vecPunchAngleVel, VecScale(punch, mult))
end

function client.PUNCH_VecSetAngle(punch)
	vecPunchAngle = punch
end

-- MODEL_PUNCHANGRESET: Resets screenpunch
-- Positive tolerance: Don't reset if screenpunch is above this length
-- Negative tolerance: Don't reset if screenpunch is below the absolute value of this length
function client.PUNCH_Reset(tolerance)
	tolerance = tolerance or 0
	if tolerance ~= 0 then
		tolerance = tolerance

		local check = VecLength(vecPunchAngleVel) + VecLength(vecPunchAngle)

		if tolerance > 0 and check > tolerance then
			return
		elseif tolerance < 0 and check < (tolerance*-1) then
			return
		end
	end

	vecPunchAngle 	 = Vec(0,0,0)
	vecPunchAngleVel = Vec(0,0,0)
end

-- Uses elapsed firing time to increase recoil intensity over time
function client.PUNCH_MachineGunKick(maxVerticleKickAngle, fireDurationTime, slideLimitTime )
	local vecScratch = Vec()

	--Find how far into our accuracy degradation we are
	local duration = fireDurationTime > slideLimitTime and slideLimitTime or fireDurationTime
	local kickPerc = duration / slideLimitTime

	-- do this to get a hard discontinuity, clear out anything under 10 degrees punch
	client.PUNCH_Reset( 10 )

	--Apply this to the view angles as well
	vecScratch[1] =    0.2 + ( maxVerticleKickAngle * kickPerc )
	vecScratch[2] = -( 0.2 + ( maxVerticleKickAngle * kickPerc ) ) / 3
	vecScratch[3] =    0.1 + ( maxVerticleKickAngle * kickPerc )   / 8

	--Wibble left and right
	if math.random( -1, 1 ) >= 0 then
		vecScratch[2] = vecScratch[2] * -1
	end

	--Wobble up and down
	if math.random( -1, 1 ) >= 0 then
		vecScratch[3] = vecScratch[3] * -1
	end

	--Clip this to our desired min/max
	local final = VecAdd(vecScratch, vecPunchAngle)
	local clip = Vec(24, 3, 1)

	--Clip each component
	for i=1, 3 do
		final[i] = clamp(final[i], -clip[i], clip[i])

		--Return the result
		vecScratch[i] = final[i] - vecPunchAngle[i]
	end

	--Add it to the view punch
	-- NOTE: mult is tuned to match the old effect before the punch became simulated
	client.PUNCH_Vec(vecScratch, 10)
	return vecScratch
end

--============================================================================================
--[[ DYNAMIC FOV
    Mainly used for ADS, smoothly lerps between user FOV and a set FOV value
]]
--============================================================================================

local FOV_cur = nil
local FOV_mult = 1
local FOV_changeTime = 0.001 ^ (1.0 / 0.25 --[[TIME TO TRANSITION]])

function client.FOV_Apply()
	local baseFOV = GetFloat("options.gfx.fov")
	if not FOV_cur then FOV_cur = baseFOV end

	-- Compatibility with other mods
	if FOV_cur == baseFOV and FOV_mult == 1 then return end

	FOV_cur = Lerp(FOV_cur, baseFOV*FOV_mult, 1 - FOV_changeTime ^ GLOBAL_DT)
	FOV_cur = math.ceil(FOV_cur*100)/100

	SetCameraFov(FOV_cur)
end

-- Smoothly lerps the players FOV to (default setting * multiplier)
function client.FOV_set(multiplier)
	FOV_mult = multiplier
end

--============================================================================================
--[[ DYNAMIC FOV
	GoldSource styled "server sided" player aim recoil
	Separate from the weapon class to save on memory
	WARNING: Recoil will be higher in singleplayer, This is due to the game factoring
	the viewpunch into the aim vector when playing singleplayer!
]]
--============================================================================================

local playerRecoil = {}

function AIM_RecoilTick()
	for p in Players() do
		local len = VecLength(playerRecoil[p])
		if len > 0 then
			len = len - ((10.0 + len * 0.5) * GLOBAL_DT)
			len = math.max(len, 0.0)
			playerRecoil[p] = VecScale(VecNormalize(playerRecoil[p]), len)
		end
	end
end

-- AIM_RECOILGET: Gets the aim direction's rotational offset used in FireBulletsPlayer()
local function AIM_RecoilGet(p)
	local recoil = playerRecoil[p]
	return QuatEuler(recoil[1], recoil[2], recoil[3])
end

function AIM_RecoilGetVec(p)
	return playerRecoil[p]
end

-- AIM_RECOILADD: Increments the aim direction's rotational offset used in FireBulletsPlayer()
-- This MUST be ran on both the client and server or else desync will occur
function AIM_RecoilAdd(p, recoilPos)
	playerRecoil[p] = VecAdd(playerRecoil[p], recoilPos)
end

-- AIM_RECOILSET: Sets the aim direction's rotational offset used in FireBulletsPlayer()
-- This MUST be ran on both the client and server or else desync will occur
function AIM_RecoilSet(p, recoilPos)
	playerRecoil[p] = VecCopy(recoilPos)
end

-- AIM_RECOILADDMULT: Increments the aim direction's rotational offset used in FireBulletsPlayer() by a vector, while also making the old value lower
-- This MUST be ran on both the client and server or else desync will occur
function AIM_RecoilAddMult(p, recoilPos, multiplier)
	playerRecoil[p] = VecAdd(VecScale(playerRecoil[p], multiplier), recoilPos)
end

function AIM_RecoilApply(p, pos, dir)
	local len = VecLength(playerRecoil[p])
	if len == 0 then return dir end

	local firingTrans = Transform(pos, QuatLookAt(pos, VecAdd(pos, dir)))
	local localVec = TransformToLocalVec(firingTrans, dir)
	localVec = QuatRotateVec(AIM_RecoilGet(p), localVec)
	return TransformToParentVec(firingTrans, localVec)
end

--============================================================================================
--[[ VISUAL EFFECTS
    Contains global visual effects such as blood
]]
--============================================================================================

function client.BloodParticles(pos, dir, damage, playerhit)
	local impactsize = damage
	if impactsize > 0.4 then
		impactsize = 0.4
	end

	local size = impactsize/5
	size = clamp(size, 0.02, 0.035)

	local playervel = GetPlayerVelocity(playerhit)

	local blooddir = VecScale(dir, -1)

	local dropsize = damage/3
	if dropsize > 0.4 then dropsize = 0.4 end

	ParticleReset()
	ParticleRadius(dropsize)
	ParticleAlpha(5, 0, "easein")
	ParticleTile(5)
	ParticleStretch(10)
	ParticleColor(0.33, 0.01, 0)
	ParticleCollide(0)
	for i=0, 4 do
		ParticleGravity(GetRandomFloat(-5, -10))
		local direct = VecAdd(blooddir, GetRandomDirection(0.25))
		SpawnParticle(pos, VecAdd(VecScale(direct, GetRandomFloat(0.8, 3.0)), playervel), 0.75)
	end

	ParticleReset()
	ParticleAlpha(1.0, 0, "linear", 0, 0.5)
	ParticleColor(0.33, 0.01, 0)
	ParticleDrag(0.0)
	ParticleRadius(0.05)
	ParticleTile(1)
	ParticleStretch(1)
	ParticleSticky(0.1)
	local rand = math.random -- precache it for that sweet succulent 0.0001 ms saved
	for i=1, 100 do
		local offset = Vec(-1.0 + 2.0 * rand(), -1.0 + 2.0 * rand(), -1.0 + 2.0 * rand())
		offset = VecNormalize(offset)
		offset = VecScale(offset, 0.1)

		ParticleGravity(-5.0 + rand() * -5.0)
		SpawnParticle(VecAdd(pos, offset), VecScale(offset, 15.0), 1 + rand()^2 * 1.55)
	end
end

function server.BloodDecal(pos, dir, damage, ignore)
	local count = 1
	local noise = 0.1
	if damage < 0.1 then
		noise = 0.3
		count = 2
	elseif damage < 0.25 then
		noise = 0.35
		count = 5
	elseif damage > 0.8 then
		noise = 0.6
		count = 13
	else
		noise = 0.45
		count = 8
	end

	-- Impact for animators
	PaintRGBA(pos, GetRandomFloat(0.166, 0.3), GetRandomFloat(0.2, 0.3), 0.0, 0.0, 1.0, 0.9)

	for i=0, count do
		local newdir = VecNormalize(VecAdd(VecAdd(dir, GetRandomDirection(noise)), VecScale(GetGravity(), 0.025)))

		if ignore ~= nil then QueryRejectAnimator(ignore) end
		local bloodhit, blooddist = QueryRaycast(pos, newdir, 5.5)

		if bloodhit ~= 0 and blooddist > 0.33 then
			local splatDist = blooddist
			if splatDist > 1 then splatDist = 1 end
			local chance = GetRandomFloat(0.75, 1.0) * 1/splatDist * splatDist / 2
			PaintRGBA(VecAdd(pos, VecScale(newdir, blooddist)), GetRandomFloat(0.166, 0.3), GetRandomFloat(0.166, 0.2), 0.0, 0.0, 1.0, chance)
		end
	end

	local newestdir = VecNormalize(VecAdd(dir, VecScale(GetGravity(), 0.025)))
	if ignore ~= nil then QueryRejectAnimator(ignore) end
	local bigbloodhit, bigblooddist = QueryRaycast(pos, newestdir, 4)

	if bigbloodhit ~= 0 then
		local splatDist = bigblooddist
		if splatDist > 1 then splatDist = 1 end
		local chance = splatDist/1
		PaintRGBA(VecAdd(pos, VecScale(dir, bigblooddist)), 0.5, GetRandomFloat(0.166, 0.2), 0.0, 0.0, 1.0, chance)
	end
end