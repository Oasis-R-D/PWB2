--=========================================================================
-- 	WEAPON MODEL ANIMATIONS (MDL_)
--  Contains recoil, sway and bob code
--=========================================================================

-----------------------------------------------------------
-- COMMON FUNCTIONS
-----------------------------------------------------------

-- client tick function only ran when weapon is equipped
function baseWeap:MDL_CustomAnimate() end

-- Override to modify inputs
function baseWeap:MDL_CallAnimator()
	tickToolAnimator(client.PWB_ANIMATOR[self.owner], nil, self.owner)
end

function baseWeap:MDL_DefineSprings()
	return {
--  	           offset	frequency dampening response
		{
			pos = {Vec(), 		0,        10,	   0},
		 	rot = {Quat(), 		0, 		  10,	   0}
		}
	}
end

-- MODEL_PUNCHPOS: Positional recoil of the weapon model
function baseWeap:MDL_PunchPos(punchPos)
	self.recoilPos = VecAdd(self.recoilPos, punchPos)
end

-- MODEL_PUNCHANG: Angular recoil of the weapon model
function baseWeap:MDL_PunchAng(punchAngles, mult)
	mult = mult and mult or 20
	self.recoilAngVel = VecAdd(self.recoilAngVel, VecScale(punchAngles, mult))
end

-- MODEL_PUNCHANGRESET: Resets positional recoil of the weapon model
-- Positive tolerance: Don't reset if total recoil is above this length
-- Negative tolerance: Don't reset if total recoil is below the this length * -1
function baseWeap:MDL_PunchPosReset(tolerance)
	if tolerance then
		local check = VecLength(self.recoilPos)

		if tolerance > 0 and check > tolerance then
			return
		elseif tolerance < 0 and check < (tolerance*-1) then
			return
		end
	end

	self.recoilPos = Vec()
end

-- MODEL_PUNCHANGRESET: Resets angular recoil of the weapon model
-- Positive tolerance: Don't reset if total recoil is above this length
-- Negative tolerance: Don't reset if total recoil is below this length * -1
function baseWeap:MDL_PunchAngReset(tolerance)
	if tolerance then
		local check = VecLength(self.recoilAngVel) + VecLength(self.recoilAng)

		if tolerance > 0 and check > tolerance then
			return
		elseif tolerance < 0 and check < (tolerance*-1) then
			return
		end
	end

	self.recoilAng 	  = Vec()
	self.recoilAngVel = Vec()
end

-----------------------------------------------------------
-- BACKEND FUNCTIONS
-----------------------------------------------------------

-- Applies model poses, recoil, idle and angular offsets
function baseWeap:MDL_Animate()
	if self.isLocal then
		self:MDL_ApplyPos()
		self:MDL_ApplyAng()

		self:KF_Animate()
	else
		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = self.recoilPos
	end

	self:MDL_DecayPunchPos()

	self:MDL_CustomAnimate()

	self:MDL_CallAnimator()
end

function baseWeap:MDL_DecayPunchPos()
	local len = VecLength(self.recoilPos)
	if len == 0 then
		return
	end

	len = len - ((2 + len * self.recoilPosDecay) * GLOBAL_DT)
	len = math.max(len, 0)
	self.recoilPos = VecScale(VecNormalize(self.recoilPos), len)
end

function baseWeap:MDL_DecayPunchAng()
	self.recoilAng = VecAdd(self.recoilAng, VecScale(self.recoilAngVel, GLOBAL_DT))
	local damping = math.max(1 - (self.recoilAngDamp * GLOBAL_DT), 0)

	self.recoilAngVel = VecScale(self.recoilAngVel, damping)

	-- torsional spring
	local springForceMagnitude = math.min(self.recoilAngSpring * GLOBAL_DT, 2.0)
	self.recoilAngVel = VecSub(self.recoilAngVel, VecScale(self.recoilAng, springForceMagnitude))
end

-- Supposedly Quakeworld bob code
function baseWeap:MDL_CalculateBob(freqmod, bobtime, bob )
	--[[
	if GetPlayerGroundContact(self.owner) == false or GetTime() == lasttime then
		-- just use old value
		return bob, bobtime, lasttime
	end
	]]

	local bobAmount = 0.5
	local bobAmount2 = 0.01
	local bobCycle = 0.8

	bobtime = bobtime + GLOBAL_DT * freqmod
	local cycle = bobtime - math.floor( bobtime / bobCycle ) * bobCycle
	cycle = cycle / bobCycle

	if cycle < bobAmount then
		cycle = math.pi * cycle / bobAmount
	else
		cycle = math.pi + math.pi * ( cycle - bobAmount ) / ( 1.0 - bobAmount )
	end

	-- bob is proportional to simulated velocity in the xy plane
	-- (don't count Z, or jumping messes it up)
	-- TO-DO: Scale properly for TD movement speed (compared to Post-Human)
	local vel = VecScale(GetPlayerVelocity(self.owner), 39.37)
	vel[2] = 0

	bob = math.sqrt( vel[1] * vel[1] + vel[3] * vel[3]) * bobAmount2

	-- apply cycle
	bob = bob * 0.3 + bob * 0.7 * math.sin( cycle )
	clamp(bob, -7, 4)

	return bob / 39.37, bobtime
end

local bobtimes = {0,0,0}
local bobs = {0,0,0}
function baseWeap:MDL_ApplyBob()
	local bobRight,   bt1 = self:MDL_CalculateBob(0.75, bobtimes[1], bobs[1])
	local bobUp, 	  bt2 = self:MDL_CalculateBob(1.50, bobtimes[2], bobs[2])
	local bobForward, bt3 = self:MDL_CalculateBob(1.00, bobtimes[3], bobs[3])
	bobtimes = {bt1, bt2, bt3}
	bobs = {bobRight, bobUp, bobForward}

	local cam = self.eyeTrans

	local right   = TransformToParentVec(cam, Vec(1, 0, 0))
	local up 	  = TransformToParentVec(cam, Vec(0, 1, 0))
	local forward = TransformToParentVec(cam, Vec(0, 0,-1))

	local org = Vec()
	for i=1, 3 do
		org[i] = org[i] + bobRight	 * 0.33 * right[i]
		org[i] = org[i] + bobUp		 * 0.17 * up[i]
		org[i] = org[i] - bobForward * 0.17 * forward[i]
	end

	org[3] = org[3] + bobRight

	return VecScale(org, math.min(self.idleCycleScale*3,1))
end

-- MODEL_APPLYPOS: Applies positional recoil, idle cycle and the Y offset
function baseWeap:MDL_ApplyPos()
	if not GetBool("game.thirdperson") then
		-- add a nice shifting effect
		local shiftedPos = TransformToLocalVec(
			GetBodyTransform(GetToolBody(self.owner)),
			Vec(0, -0.03 * self.idleCycleScale, 0)
		)

		-- Add bob
		shiftedPos = VecSub(shiftedPos, self:MDL_ApplyBob())

		local idlePos = Vec(
			math.sin(self.idleCycleTime*0.5) + math.cos(self.idleCycleTime*0.25),
			-math.sin(self.idleCycleTime*0.5) + math.cos(self.idleCycleTime*0.25),
			0
		)

		idlePos = VecScale(VecSub(VecScale(idlePos, 0.02), Vec(0.02, 0.02, 0)), self.idleCycleScale)

		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = VecSub(VecAdd(self.recoilPos, idlePos), shiftedPos)
	else
		client.PWB_ANIMATOR[self.owner].offsetTransform.pos = self.recoilPos
	end

	self.idleCycleTime = self.idleCycleTime + GLOBAL_DT

	if self.timeWeaponIdle > GetTime() then
		self.idleCycleScale = Lerp(self.idleCycleScale, 0.0, GLOBAL_DT)
	else
		self.idleCycleScale = Lerp(self.idleCycleScale, 1.0, GLOBAL_DT)
	end
end

function baseWeap:MDL_CalcRoll()
	local rollangle = 100
	local rollspeed = 700

	local right = TransformToParentVec(GetPlayerEyeTransform(self.owner), Vec(1,0,0))

	local side = VecDot(GetPlayerVelocity(self.owner), right)

	local sign = side < 0 and -1 or 1
	side = math.abs(side)

	local value = rollangle

	if side < rollspeed then
		side = side * value / rollspeed
	else
		side = value
	end

	return side * sign * self.idleCycleScale * 5 -- 5 is the actual max angle
end

function baseWeap:MDL_ApplyAng()
	if VecLength(self.recoilAng) <= 0.000001 and VecLength(self.recoilAngVel) <= 0.000001 then
		self.recoilAng 	  = Vec()
		self.recoilAngVel = Vec()
	else
		self:MDL_DecayPunchAng()
	end

	-- Apply bob and roll
	local angles = VecCopy(self.recoilAng)
	angles[2] = angles[2] - bobs[1] * 0.3
	angles[1] = angles[1] - bobs[2] * 0.5
	angles[3] = angles[3] - bobs[3] * 0.3 - self:MDL_CalcRoll()

	client.PWB_ANIMATOR[self.owner].offsetTransform.rot = QuatEuler(angles[1], angles[2], angles[3])
end