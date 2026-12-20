--===============================================================================================
-- 	   weapon function defaults. Override functions here in child classes to make new guns!
-- 		   					    (see README.md for more info)
--
-- override the functions in this file instead of overwriting unless you know what you're doing!
--===============================================================================================

baseWeap = {}

--=========================================================================
-- Weapon SFX / VFX
-- Override these if you need to have custom VFX or SFX for a weapon
--=========================================================================

-- What sprite to use, override muzzleFlash (or make your own func) if you want totally custom effects
-- Use LoadSpriteExternal(self.modID, path) to load modded sprites
function baseWeap:GetMuzzleFlashSprite()
	baseWeap.flashSPR = LoadSprite("gfx/glare.png")
end

function baseWeap:muzzleFlash(transform, size, color)
	color = color or Vec(1, 1, 1)

	if self.isLocal then
		transform.pos = VecAdd(transform.pos, VecScale(GetPlayerVelocity(), GLOBAL_DT))
	end

	local forward = TransformToParentVec(transform, Vec(0, 0,-1))
	local t = Transform(transform.pos)

	t.rot = QuatRotateQuat(GetCameraTransform().rot, QuatEuler(0,0,GetRandomFloat(-15, 15)))

	DrawSprite(self.flashSPR, t, size, size, color[1], color[2], color[3], 1.0, true, true, true)

	-- Draw 2 smaller in front to make it appear 3D
	local multiplier = self.isLocal and 0.5 or 0.25
	for i = 1, 2 do
		size = size * 0.5
		t.pos = VecAdd(t.pos, VecScale(forward, size * multiplier))
		t.rot = QuatRotateQuat(t.rot, QuatEuler(0,0,GetRandomFloat(-60, 60)))
		DrawSprite(self.flashSPR, t, size, size, color[1], color[2], color[3], 1.0, true, true, true)
	end
end

-- defines sound data for the class
-- sfx parsed from PACK/snd except
-- - PWB2/snd/ if prefixed with 'PWB2/'
-- - teardown/data/snd/ if prefixed with 'base/'
-- bracketed inputs are optional and defaults to value shown
-- index defaults to table order (separate between SV/CL)
function baseWeap:Sounds()
	return {
--  	   SOUND	  load to	    [index]      [loop] [dist]
		{"SOUND.ogg", "sv/cl", "name/[num]/nil", false,   10}
	}
end

-- Uses sound loops to have a sound that follows the player
-- length should be the duration of the sound
-- (feel free to clip off some decimals so it won't overshoot)
function baseWeap:PlaySound_Following(loop, length)
	SetSoundLoopProgress(loop, 0)
	self.followingSNDS[#self.followingSNDS + 1] = {loop, (GetTime() + length)}
end

function baseWeap:DryFire()
	if self.playEmptySound then
		-- TO-DO: make sound modifiable
		if not baseWeap.emptySND then baseWeap.emptySND = LoadSound("MOD/snd/base/empty.ogg") end
		PlaySound(baseWeap.emptySND, GetPlayerTransform(self.owner).pos, 0.5)
		self.playEmptySound = false

		self:MDL_PunchPos(Vec(0, GetRandomFloat(0, 0.01), GetRandomFloat(0.06, 0.07)))
		if self.isLocal then
			ShakeCamera(0.35)

			self:MDL_PunchAng(Vec(1.5, 0, GetRandomFloat(-2, 2)))
		end
	end
end

--=========================================================================
--  HUD DRAWING
--=========================================================================

-- Draw the weapon's ammo hud
-- Override this by calling the original after your added code (unless yours replaces it entirely)
function baseWeap:Draw()
	if hasFlag(self.flags, FWPN_NOHUD) then return end

	if self.ammoLoadedMax ~= WEAPON_NOCLIP then -- has clips
		UiPush()
			UiFont("bold.ttf", 32)
			UiAlign("center middle")
			UiTranslate(UiCenter(), UiMiddle() + UiMiddle() * 0.833)
			if self.inReload then
				UiText("RELOADING | " .. string.format("%.2f", self.nextFire - GetTime()))
			else
				UiText(self.ammoLoaded .. " | " .. self.ammoLoadedMax)
			end
		UiPop()
	end

	if self.ammoAltLoadedMax > 0 and self.inReload == false then -- has altfire
		UiPush()
			UiFont("bold.ttf", 32)
			UiAlign("center middle")
			UiTranslate(UiCenter(), UiMiddle() + UiMiddle() * 0.766)
			if self.ammoAltLoadedMax ~= WEAPON_NOCLIP then
				UiText(self.ammoAltTotal .. " | " .. self.ammoAltLoadedMax)
			else
				UiText(self.ammoAltTotal)
			end
		UiPop()
	end
end

--=========================================================================
--	NETWORKING
--	Used to servercall to a player's weapon
--=========================================================================

if client then
	function baseWeap:CL_SetPrimaryFiring(state)
		if self.inPrimary == state then return end
		if hasFlag(self.flags, FWPN_SV_CALLONCE_PRIM) then return end

		self.inPrimary = state

		if not self.isLocal then return end

		if state then
			self:ServerWpnCall("SV_StartFire")
		else
			self:ServerWpnCall("SV_StopFire")
		end
	end

	function baseWeap:CL_SetSecondaryFiring(state)
		if self.inSecondary == state then return end
		if hasFlag(self.flags, FWPN_SV_CALLONCE_SEC) then return end

		self.inSecondary = state

		if not self.isLocal then return end

		if state then
			self:ServerWpnCall("SV_StartAltFire")
		else
			self:ServerWpnCall("SV_StopAltFire")
		end
	end

	function baseWeap:ServerWpnCall(func, ...)
		ServerCall("ReceiveCall", func, self.owner, self.weaponSlot, ...)
	end
end

if server then
	function baseWeap:SV_StartFire() self.inPrimary = true end
	function baseWeap:SV_StopFire() self.inPrimary = false end
	function baseWeap:SV_StartAltFire() self.inSecondary = true end
	function baseWeap:SV_StopAltFire() self.inSecondary = false end

	function baseWeap:ClientWpnCall(receivers, func, ...)
		ClientCall(receivers, "ReceiveCall", func, self.owner, self.weaponSlot, ...)
	end
end

-- this works on both client and the server (as long as you call it with the proper args)
function ReceiveCall(func, owner, slot, ...)
	local wpn = GLOBAL_PLYR_WEAPONS[owner][slot]

	if not wpn then return end

	wpn[func](wpn, ...)
end

--=========================================================================
--	UTIL FUNCS
--=========================================================================

local function matPenetratable(mat)
	return mat == "glass" or mat == "plastic" or mat == "plaster"
end

function baseWeap:RecursiveBulletPenetration(shootPos, hitPos, dir, alottedDist, maxDist, iterations)
	iterations = iterations + 1

	QueryRequire("large physical")
	local bHit, pdist, pShape, playerhit = QueryShot(hitPos, dir, clamp(maxDist-alottedDist, 0.5, 999), 0, self.owner)
	alottedDist = alottedDist + pdist

	local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))
	local hitLocation = VecAdd(hitPos, VecScale(dir, pdist))
	if playerhit == 0 and hitAnimator == 0 then
		if bHit and iterations < 5 then
			if alottedDist >= maxDist then
				Shoot(shootPos, dir, "bullet", 0.0, maxDist, self.owner)
				if PWB_SETTING.debug then DebugPrint("Hit at max dist, iterations: " .. iterations) end
			elseif not matPenetratable(GetShapeMaterialAtPos(pShape, hitLocation)) or HasTag(GetShapeBody(pShape), "unbreakable") then
				Shoot(shootPos, dir, "bullet", self.dmg_world, alottedDist+1, self.owner)
				if PWB_SETTING.debug then DebugPrint("Hit too hard obj, iterations: " .. iterations) end
			else
				local damage = self.dmg_world > 0.4 and self.dmg_world or 0.4
				MakeHole(hitLocation, damage, 0, 0)

				-- TO-DO: this is incredibly hacky
				QueryRequire("small")
				QueryRejectShape(pShape)
				local _, _, _, hitshape = QueryClosestPoint(hitLocation, damage)
				Delete(hitshape)

				local scndLocation = VecAdd(hitLocation, VecScale(dir, damage))
				MakeHole(scndLocation, damage, 0, 0)

				-- TO-DO: this is incredibly hacky
				QueryRequire("small")
				QueryRejectShape(pShape)
				_, _, _, hitshape = QueryClosestPoint(scndLocation, damage)
				Delete(hitshape)

				self:RecursiveBulletPenetration(shootPos, hitLocation, dir, alottedDist, maxDist, iterations)
			end
		elseif maxDist-alottedDist > 0.25 and iterations < 16 then
			self:RecursiveBulletPenetration(shootPos, hitLocation, dir, alottedDist, maxDist, iterations)
		else
			Shoot(shootPos, dir, "bullet", 0.0, maxDist, self.owner)
			if PWB_SETTING.debug then DebugPrint("Hit nothing, iterations: " .. iterations) end
		end
	elseif self.dmg_plyr then
		-- play player impact SFX
		if not baseWeap.hitSND then baseWeap.hitSND = LoadSound("MOD/snd/base/bullet_hit0.ogg") end
		PlaySound(baseWeap.hitSND, hitLocation, 2)

		-- don't actually hit the player so we can do our own damage and vfx
		local newrange = alottedDist - 0.5
		if newrange > 0 then Shoot(shootPos, dir, "bullet", 0.0, newrange, self.owner) end

		if playerhit ~= 0 then
			-- apply hitgroups
			QueryRequire("player")
			QueryInclude("player")
			QueryRejectPlayer(self.owner)
			local _, _, _, bodyPart = QueryRaycast(hitPos, dir, pdist + 0.25)

			-- Apply per bodypart damagage multiplier
			local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

			-- Deal damage
			ApplyPlayerDamage(playerhit, dmg, self.toolName, self.owner)
		end

		if PWB_SETTING.debug then DebugPrint("Hit flesh, iterations: " .. iterations) end

		server.BloodDecal(hitLocation, dir, self.dmg_plyr, hitAnimator)
	end
end

function baseWeap:FireBulletsPlayer(shots, pos, spreadRad, range, impulseMult, radius)
	radius = radius or 0

	for i=1, shots do
		local posUse, dir = AIM_GetSpreadedAim(pos, spreadRad, range, self.owner, i)

		-- Apply aim recoil
		if spreadRad ~= -1 then dir = AIM_RecoilApply(self.owner, posUse, dir) end

		-- figure out whether we need to run player or world hit code
		local bHit, pdist, pShape, playerhit = QueryShot(posUse, dir, range, 0, self.owner)

		if radius > 0 and playerhit == 0 then
			QueryRequire("player")
			local _, HULLpdist, _, HULLplayerhit, _, normal = QueryShot(posUse, dir, range, radius, self.owner)

			if HULLplayerhit ~= 0 then
				local hitPoint = VecAdd(posUse, VecAdd(VecScale(dir, HULLpdist), VecScale(normal, -radius)))
				pdist = HULLpdist
				dir = VecNormalize(VecSub(hitPoint, posUse))
				playerhit = HULLplayerhit
				bHit = true
			end
		end

		local hitLocation = VecAdd(posUse, VecScale(dir, pdist))

		if server then
			QueryShootRope(posUse, dir, range)

			-- knock back objects some more
			if bHit and impulseMult then
				ApplyBodyImpulse(GetShapeBody(pShape), VecAdd(posUse, VecScale(dir, pdist)), VecScale(dir, impulseMult))
			end

			local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))

			if playerhit == 0 and hitAnimator == 0 then
				-- use normal shooting for world
				if PWB_SETTING.penetration then
					self:RecursiveBulletPenetration(posUse, hitLocation, dir, pdist, range, 0)
				else
					Shoot(posUse, dir, "bullet", self.dmg_world, range, self.owner)
				end
			elseif self.dmg_plyr then
				-- play player impact SFX
				if not baseWeap.hitSND then baseWeap.hitSND = LoadSound("MOD/snd/base/bullet_hit0.ogg") end
				PlaySound(baseWeap.hitSND, hitLocation, 2)

				-- don't actually hit the player so we can do our own damage and vfx
				local newrange = pdist - 0.5
				if newrange > 0 then Shoot(posUse, dir, "bullet", 0.0, newrange, self.owner) end

				if playerhit ~= 0 then
					-- apply hitgroups
					QueryRequire("player")
					QueryInclude("player")
					QueryRejectPlayer(self.owner)
					local _, _, _, bodyPart = QueryRaycast(posUse, dir, pdist + 0.25)

					-- Apply per bodypart damagage multiplier
					local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

					-- Deal damage
					ApplyPlayerDamage(playerhit, dmg, self.toolName, self.owner)
				end

				server.BloodDecal(hitLocation, dir, self.dmg_plyr, hitAnimator)
			end
		else -- client
			if bHit and self.dmg_plyr then
				local hitAnimator = GetBodyAnimator(GetShapeBody(pShape))

				if playerhit ~= 0 then
					-- apply hitgroups
					QueryRequire("player")
					QueryInclude("player")
					QueryRejectPlayer(self.owner)
					local _, _, _, bodyPart = QueryRaycast(posUse, dir, pdist + 0.25)

					-- Apply per bodypart damagage multiplier
					local dmg = self:DamageMultiplier(bodyPart, self.dmg_plyr)

					client.BloodParticles(hitLocation, dir, dmg, playerhit)
				elseif hitAnimator ~= 0 then
					client.BloodParticles(hitLocation, dir, self.dmg_plyr, playerhit)
				end
			end
		end

		PostEvent("pwb_shot", posUse, hitLocation, pShape, playerhit, self.dmg_world, self.dmg_plyr)
	end

	-- Reset seed AFTER using it on both server and client
	-- Can be unreliable at high latency
	if server then shared.seed = GetRandomInt(0,10000) end
end

-- Apply per bodypart damagage multiplier
function baseWeap:DamageMultiplier(bodyPart, dmg)
	local hitPart = GetTagValue(GetShapeBody(bodyPart), "bone")
	if hitPart == "head" or hitPart == "neck" then
		dmg = self.dmg_plyr * GLOBAL_HEADSHOTMULT
	end

	return dmg
end

function baseWeap:DepleteAmmo(ammoReduced, clipReduced)
	if server then
		local ammo = self.ammoTotal
		if ammo < 9999 then
			ammoReduced = ammoReduced or 1
			SetToolAmmo(self.toolID, ammo-ammoReduced, self.owner)
		end
	elseif clipReduced then
		self.ammoLoaded = self.ammoLoaded - clipReduced
	end
end

function baseWeap:CanFire(attack_time, curtime)
	return attack_time <= curtime and GetPlayerCanUseTool(self.owner)
end

-- Accurate way of getting the next primary fire time.
function baseWeap:GetNextFireDelay(delay)
    local curTime = GetTime()

	if self.lastShotInHoldTime == 0.0 or self.prevPrimFireDelay == -1 then
		-- At this point, we are assuming that the client has stopped firing
		-- and we are going to reset our book keeping variables.
		self.prevPrimFireDelay = delay
    end

	self.lastShotInHoldTime = curTime

	-- calculate the time between this shot and the previous
	local flTimeBetweenFires = curTime - self.lastShotInHoldTime
	local flCreep = 0.0
	if flTimeBetweenFires > 0 then
		flCreep = flTimeBetweenFires - self.prevPrimFireDelay -- postive or negative
    end

	local flNextFire = curTime + delay - flCreep

	-- we need to remember what the self.prevPrimFireDelay time is set to for each shot,
	-- store it as self.prevPrimFireDelay.
	self.prevPrimFireDelay = flNextFire - curTime
	return flNextFire
end

-- determines whether or not a weapon
-- is useable by the player in its current state.
function baseWeap:IsUseable()
	if self.ammoLoaded > 0 then
		return true
	end

	--Player has unlimited ammo for this weapon or does not use magazines
	if self.ammoLoadedMax == WEAPON_NOCLIP then
		return true
	end

	if self.ammoTotal > 0 then
		return true
	end

	if self.ammoAltLoadedMax ~= 0 then
		--Player has unlimited ammo for this weapon or does not use magazines
		if self.ammoAltLoadedMax == WEAPON_NOCLIP then
			return true
		end

		if self.ammoAltTotal > 0 then
			return true
		end
	end

	-- clip is empty (or nonexistant) and the player has no more ammo of this type.
	return false
end

--=========================================================================
--	BACKEND FUNCS
--  These are used by the weapon code for very specific purposes 
--  and shouldn't (under normal circumstances) be overriden.
--=========================================================================

function baseWeap:hasFunc(function_name)
    return self[function_name] ~= baseWeap[function_name]
end

--=========================================================================
--	DEBUG FUNCS
--=========================================================================

function baseWeap:Debug()
	self:DumpGlobals()
	self:DebugCustom()
	if self.debugpoint then
		DebugCross(self.debugpoint)
	end
end

-- override for weapon
function baseWeap:DebugCustom() end

function baseWeap:DumpGlobals()
	if client and not self.isLocal then return end
	if server and IsMultiplayer() then return end
	local prefix = "SV "
	if client then
		prefix = "CL "

		DebugWatch(prefix .. "inReload", 			self.inReload)

		DebugWatch(prefix .. "ammoLoaded", 			self.ammoLoaded)
		DebugWatch(prefix .. "ammoAltTotal",		self.ammoAltTotal)
	end

	DebugWatch(prefix .. "inPrimary", 			self.inPrimary)
	DebugWatch(prefix .. "inSecondary", 		self.inSecondary)

	DebugWatch(prefix .. "spreadSeed", 			shared.seed)

	DebugWatch(prefix .. "nextFire",			string.format("%.5f", math.max(0, self.nextFire - GetTime())))
	DebugWatch(prefix .. "nextAltFire", 		string.format("%.5f", math.max(0, self.nextAltFire - GetTime())))

	DebugWatch(prefix .. "holstered", 			self.holstered)

	if false then
		DebugWatch(prefix .. "prevPrimFireDelay", 	self.prevPrimFireDelay)
		DebugWatch(prefix .. "lastShotInHoldTime", 	self.lastShotInHoldTime)

		DebugWatch(prefix .. "timeWeaponIdle", 		self.timeWeaponIdle)
	end

	DebugWatch(prefix .. "recoil", 				AIM_RecoilGetVec(self.owner))
end