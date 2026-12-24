CurEntSlot = 1

--[[==========================================================================================
 	 HALF-LIFE STYLE ENTITY CODE
     This system allows you to 'easily' create scripted objects without needing an
     entire secondary script, allowing for easier communication with main weapon systems.

     USAGE:
     --- WORLD INTERACTIONS

     - TOUCH
     Entities call a 'touch' function when touching either a unique object (on real physics) or
     when hitting an object at an average speed (on fake physics). the touch function is set by
     doing self.touch = [FUNCTION NAME]. 
     You can get the last touch's data by using the function PHYS_GetLastTouchTrace.
     Giving you distance, shape hit, player hit and the surface normal.
     
     - SPAWN
     Entities call Spawn() when first initialized, helpful for declaring variables and
     intitalizing systems. However custom creation functions are usually used for the same
     purpose.
     
     - THINK
     Entities use a 'think' function for looping logic, this is set by
     doing self.think = [FUNCTION NAME] and then setting the next time it will be called using
     self.nextThink = GetTime() + [TIME]. nextThink must be set inside the think function for
     it to be called continuously.
     
     COMMON TROUBLESHOOTING:
     --- Client body transform is pointing to the origin
     When an entity is deleted, the server typically reaches the delete first. make sure
     to store and update the transform on the client in a way where it is kept after deletion.
     
     --- Server body doesn't exist on client for a short time after using MDL_SET_SV().
     The server body is found using a tag with the entity's slot, this means it may take
     some time to get the body on the client when latency is high.

     --- Velocity and body options
     Velocity, origin and angles are set using .velocity, .origin and .angles but only
     when using the fake physics. 
     
     For real physics, origin is only used to access the bodies origin.
     Use Set and Get BodyVelocity() and such for entities using real physics.

     --- Server can't access data on client bodies using real physics

     --- EntCall error
     This error happens when an entity tries to reach it's server/client side counterpart
     but cannot find it's counterpart due to the entity slot on that side being nil or skipped
     
     Nil typically happens when CurEntSlot is not properly incremented on each side when an
     entity is spawned or when one side is deleted before the call is received, try not to use
     calls during a subroutine that deletes an entity.
--==========================================================================================]]

baseEnt = {}

-- entity class constructor
-- run baseEnt:Create(CLASS, pos, ang, owner) to add a new entity
function baseEnt:Create(obj, pos, ang, owner)
    owner = owner or -1

    -- make new table
    local instance = {}
    if obj then
		-- copy values from used class
        for k, v in pairs(obj) do
            instance[k] = v
        end
    end

    setmetatable(instance, self)
    self.__index = self

    instance:createVariables()

    instance.owner = owner
    instance.origin = VecCopy(pos)
    instance.angles = VecCopy(ang)

    instance.slot = CurEntSlot

    GLOBAL_SPAWNED_ENTITIES[CurEntSlot] = instance
    CurEntSlot = CurEntSlot + 1

    instance:Spawn()

    return instance
end

-----------------------------------------------------------
-- Static values for this specific entity.
--
---These are shared for all instances of
-- the class and they don't need redefined
-- for a entity if using the default value.
--
-- Entities can define their own
-- custom static values if needed.
-----------------------------------------------------------
baseEnt.snds  = 0 -- Prechached SFX list, set on INIT

-----------------------------------------------------------
-- Values that ALL weapons share/use
-- override createVariables() to add variables
-- add 'baseEnt.createVariables(self, owner)'
-- at the beginning if overriding vars
-- at the end otherwise if preferred
-----------------------------------------------------------
function baseEnt:createVariables()
    -- which player owns this instance
	self.owner	     = -1

    -- Next time to run self:think() (GetTime() + X)
    self.nextThink   = 0

    -- Called when GetTime() reaches self.nextThink
    self.think       = function() end -- pointer to think func

    -- Called when ent impacts a new object
    self.touch       = function() end -- pointer to touch func

    self.origin      = Vec()

    self.flags       = self:SpawnFlags()

    -- FAKE PHYSICS VARS
        self.active        = true -- hasn't hit the ground?
        self.bounceFactor  = 1.0

        --self.prevOrigin    = Vec()
        self.angles        = Vec()
        self.angleVel      = Vec()
        self.velocity      = Vec()
        self.gravityMult   = 1
        self.collideRadius = 0.05 -- keep decently high to prevent clipping

    -- Physical representation (both can be present!)
    self.body            = false -- 3D body     (if applicable)
    self.cl_ent          = false -- true if the body is a client entity
    if client then
        self.sprite      = false -- Sprite body (if applicable)
        self.spriteScale = 1
    end
end

-- defines sound data per entity class
-- sounds are automatically parsed from the snd folder
-- dist and loop are optional and default to values shown in table
-- index is optional and defaults to order loaded (shown below)
-- x sv (index 1 on sv)
-- y cl (index 1 on cl)
-- z cl (index 2 on cl)
-- NOTE: if you really want to save space, 
-- you can access sounds from other entity classes instead of duplicating them
function baseEnt:Sounds()
	return {
--  	   SOUND	  load to	  [index]      [loop]  [dist]
		{"SOUND.ogg", "sv|cl", "name/num/nil", false,	10}
	}
end

-- Override for more flags
function baseEnt:SpawnFlags()
    return addFlags(FENT_NONE, 0)
end

--=========================================================================
--  GENERAL
--  General fucntions used for certain important things
--=========================================================================

function baseEnt:SetOrigin(origin)
    self.origin = VecCopy(origin)
    self.prevOrigin = VecCopy(origin)

    -- check if the body is on client or server

    if not self.cl_ent then
        if server then
            SetBodyTransform(self.body, Transform(origin, GetBodyTransform(self.body).rot))
        end
    elseif client then
        SetBodyTransform(self.body, Transform(origin, GetBodyTransform(self.body).rot))
    end
end

function baseEnt:DeleteThis()
    if (client and self.cl_ent) or server then Delete(self.body) end
    GLOBAL_SPAWNED_ENTITIES[self.slot] = nil
    self = nil
end

--=========================================================================
--  MODEL
--  Sets the entities physical 
--=========================================================================

-- Creates the entities body (model) entity at XML[index] on the server.
-- MUST BE CALLED ON CLIENT AS WELL
function baseEnt:MDL_SET_SV(XML, index, allowStatic, jointExisting, overrideTransform)
    Delete(self.body)
    self.body = nil
    self.cl_ent = false

    if client then
        self.body = -2
        return
    end

    if XML ~= 0 and XML then
        local TDent = Spawn(XML, overrideTransform and overrideTransform or Transform(self.origin), allowStatic, jointExisting)
        self.body = TDent[index]

        SetTag(self.body, "entIndex" .. CurEntSlot)
    end
end

-- Creates the entities body (model) entity at XML[index]
function baseEnt:MDL_SET(XML, index, allowStatic, jointExisting, overrideTransform)
    Delete(self.body)
    self.body = nil
    self.cl_ent = true

    if server then
        if PWB_SETTING.debug then error("MDL_SET() on server! intentional?", 2) end
        return
    end

    if XML ~= 0 and XML then
        local TDent = Spawn(XML, overrideTransform and overrideTransform or Transform(self.origin), allowStatic, jointExisting)
        self.body = TDent[index]
    end
end

-- Sets the entities image sprite, doesn't override actual model
function baseEnt:MDL_SET_SPRITE(Sprite, external)
    if not client then
        if PWB_SETTING.debug then error("MDL_SET_SPRITE() on server! intentional?", 2) end
        return
    end

    if not external then
        self.sprite = Sprite
        self.drawnSPR = nil
    else
        self.drawnSPR = Sprite
        self.sprite = true
    end
end

--=========================================================================
--	NETWORKING
--	Used to communicate between a entities server and client representation
--=========================================================================

function ReceiveEntCall(func, slot, ...)
	local ent = GLOBAL_SPAWNED_ENTITIES[slot]
    if not ent then error("EntCalled nil ent: " .. slot .. ", See if you incremented CurEntSlot on both SV|CL or didn't create one of them") return end

	ent[func](ent, ...)
end

function baseEnt:ServerEntCall(func, ...)
	ServerCall("ReceiveEntCall", func, self.slot, ...)
end

function baseEnt:ClientEntCall(receivers, func, ...)
	ClientCall(receivers, "ReceiveEntCall", func, self.slot, ...)
end

--=========================================================================
--  PHYSICS
--  Runs GoldSource styled (or real) physics and calls self.touch()
--=========================================================================

-- Collision uses QueryShot, includes players by default
-- will not hit owner
function baseEnt:PHYS_QuerySettings()
    QueryRequire('visible physical')
    QueryRejectBody(self.body)
end

-- Gets the returned values of the raytrace that last called Touch()
function baseEnt:PHYS_GetLastTouchTrace()
    --    dist shape plyrHit surfNormal
    return 0,   -1,    -1,     Vec()
end

function baseEnt:PHYS_RunReal()
    if IsHandleValid(self.body) then -- fix client having no origin when server is deleted
        self.origin = GetBodyTransform(self.body).pos
    else return end

    if not self:hasFunc("touch") then return end

    local vel = GetBodyVelocity(self.body)

    self:PHYS_QuerySettings()
    local didHit, dist, shape, playerId, _, normal = QueryShot(self.origin, VecNormalize(vel), VecLength(vel) * GLOBAL_DT + self.collideRadius, self.collideRadius, self.owner)
    if not didHit or shape == select(2, self:PHYS_GetLastTouchTrace()) or playerId == select(3, self:PHYS_GetLastTouchTrace()) then
        return
    end

    self.PHYS_GetLastTouchTrace = function()
        return dist, shape > 0 and shape or -1, playerId > 0 and playerId or -1, normal
    end

    self:touch()
end

function baseEnt:PHYS_RunFake()
    self.prevOrigin = VecCopy(self.origin)

    -- apply velocity
    for j = 1, 3 do
        self.origin[j] = self.origin[j] + (self.velocity[j] * GLOBAL_DT)
    end

    if self.active then
        -- Ang vel ----------------------------------------------------
        for j = 1, 3 do
            self.angles[j] = self.angles[j] + self.angleVel[j] * GLOBAL_DT
        end

        -- Collision ----------------------------------------------------
        local betweenDir = VecNormalize(self.velocity)
        local betweenLen = VecLength(self.velocity) * GLOBAL_DT
        local gravity = GLOBAL_DT * GetGravity()[2] * self.gravityMult

        self:PHYS_QuerySettings()
        local hit, dist, shape, playerId, _, traceNormal = QueryShot(self.prevOrigin, betweenDir, betweenLen, self.collideRadius, self.owner)

        if hit == true then
            local proj, damp

            -- Place at contact point
            self.origin = VecAdd(self.prevOrigin, VecScale(betweenDir, dist))

            -- Pull out
            self.origin = VecAdd(self.origin, VecScale(traceNormal, self.collideRadius))

            local shouldBounce = not hasFlag(self.flags, FENT_DONTBOUNCE)

            -- Damp velocity
            damp = self.bounceFactor
            damp = damp * 0.5
            if shouldBounce and traceNormal[2] > 0.9 then -- Hit floor?
                -- TO-DO: only works with normal gravity!!
                -- Also the range needs tweaked per collideRadius. Fix?
                if self.velocity[2] <= 0 and self.velocity[2] > -2 then
                    damp = 0 -- Stop
                    self.active = false
                    self.nextActiveCheck = GetTime() + 0.1
                    self.angles[1] = 0
                    self.velocity = Vec()
                end
            end

            if betweenLen / GLOBAL_DT > 1 then
                if self:hasFunc("touch") then
                    self.PHYS_GetLastTouchTrace = function()
                        return dist, shape > 0 and shape or -1, playerId > 0 and playerId or -1, traceNormal
                    end

                    self:touch()
                end
            end

            -- Reflect velocity
            if shouldBounce and damp ~= 0 then
                proj = VecDot(self.velocity, traceNormal)
                self.velocity = VecAdd(self.velocity, VecScale(traceNormal, -proj * 2))

                -- Reflect rotation (fake)
                self.angles[2] = -self.angles[2]
            end

            if damp ~= 1 then
                self.velocity = VecScale(self.velocity, damp)
                self.angleVel = VecScale(self.angleVel, 0.9)
            end
        end

        -- Gravity ----------------------------------------------------
        if self.active and gravity ~= 0 then
            if IsPointInWater(self.origin) == false then
                self.velocity[2] = self.velocity[2] + gravity
            else
                self.velocity = VecScale(self.velocity, 0.98)
                self.angles = VecScale(self.angles, 0.98)

                if self.velocity[2] < 0 then
                    self.velocity[2] = self.velocity[2] * 0.95 * self.gravityMult
                end

                self.velocity[2] = self.velocity[2] + ((math.sin(3 * GetTime()) * 0.00127) + 0.0127) * self.gravityMult
            end
        end
    elseif self.nextActiveCheck <= GetTime() then
        self:PHYS_QuerySettings()
        local hit = QueryShot(self.origin, VecNormalize(GetGravity()), self.collideRadius*1.25, self.collideRadius, self.owner)
        if not hit then
            self.active = true
        end

        self.nextActiveCheck = GetTime() + 0.33
    end
end

function baseEnt:hasFunc(function_name)
    return self[function_name] ~= baseEnt[function_name]
end

--=========================================================================
-- Main entity ticking
--=========================================================================

-- Move body
function baseEnt:postUpdate()
    if not hasFlag(self.flags, FENT_FAKEPHYSICS) then return end
    if not self.body then return end

    -- check if the body is on client or server
    if not self.cl_ent then
        if server then
            SetBodyTransform(self.body, Transform(self.origin, QuatEuler(self.angles[1], self.angles[2], self.angles[3])))
        end
    elseif client then
        SetBodyTransform(self.body, Transform(self.origin, QuatEuler(self.angles[1], self.angles[2], self.angles[3])))
    end
end

function baseEnt:Tick()
    -- Receive body from server
    if self.body == -2 then
        local body = FindBody("entIndex" .. CurEntSlot, true)
        if body ~= 0 then
            self.body = body
        end
    end

    if hasFlag(self.flags, FENT_FAKEPHYSICS) then
        self:PHYS_RunFake() -- works with bodies and sprites
    else
        self:PHYS_RunReal() -- only works with a body
    end

    -- sprites are only simulated on clients
    if self.sprite then
	    local spriteTrans = Transform(
            self.origin,
            GetPlayerCameraTransform().rot
        )

        -- Create the drawnSPR variable to hold the sprite
        if not self.drawnSPR then
            self.drawnSPR = LoadSprite(self.sprite)
            self.sprite = true -- dummy value to keep drawing running
        end

        DrawSprite(self.drawnSPR, spriteTrans, self.spriteScale, self.spriteScale, 1.0, 1.0, 1.0, 1.0, true, true, true)
    end

    if self.nextThink <= GetTime() then
        self.nextThink = math.huge
        self:think()
    end
end

-- If case this is ever needed
function baseEnt:Draw()
end

--=========================================================================
-- Init funcs
--=========================================================================

function baseEnt:SV_init()
    PrecacheSFX(self)

    -- Delete the raw sounds now that they are uneeded
	FREE(self.SV_init)
	FREE(self.Sounds)
end

function baseEnt:CL_init()
	PrecacheSFX(self)

    -- Delete the raw sounds now that they are uneeded
    FREE(self.CL_init)
	FREE(self.Sounds)
end