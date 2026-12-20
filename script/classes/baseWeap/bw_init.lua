function baseWeap:SV_init(wpnSlot)
	PrecacheSFX(self)

	self.weaponSlot	= wpnSlot

	-- Delete the raw sounds now that they are uneeded
	FREE(self.SV_init)
	FREE(self.Sounds)
	FREE(self.tickPlayer_cl)
end

function baseWeap:CL_init(wpnSlot)
	PrecacheSFX(self)

	self.weaponSlot	= wpnSlot

	-- Delete the raw sounds now that they are uneeded
	FREE(self.CL_init)
	FREE(self.Sounds)
	FREE(self.tickPlayer_sv)

	if self.GetMuzzleFlashSprite then
		self.GetMuzzleFlashSprite(self) -- Load this classes sprite
	elseif not self.flashSPR then
		baseWeap:GetMuzzleFlashSprite() -- Load the default one
	end
end

-- weapon class constructor
-- for new weapons do WPNPTR = baseWeap:new(CHILD, owner) where CHILD is {}
function baseWeap:new(obj, owner)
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

	instance.owner = owner
    instance:createVariables()

    return instance
end