local _, db = ...;
---------------------------------------------------------------
-- Secure handler map for cursor info types
---------------------------------------------------------------
-- Maps an action info type to the attribute table a secure action
-- button needs. Read at runtime by the rings, and by the loadout
-- editor in the config module.
---------------------------------------------------------------
-- NOTE: the local has to be declared before the table is built. A local is
-- not in scope inside its own initializer, so with a single assignment the
-- self-calls below would look up a global `ActionMap` and index nil.
local ActionMap;
ActionMap = db:Register('ActionMap', {
	-- Simple types -------------------------------------------
	action = function(action) return {
		type   = 'action';
		action = action;
	} end;
	-----------------------------------------------------------
	item = function(itemID, itemLink) return {
		type = 'item';
		item = itemLink or itemID;
		link = itemLink;
	} end;
	-----------------------------------------------------------
	macro = function(index) return CreateFromMixins(CPAPI.GetMacroInfo(index), {
		type  = 'macro';
		macro = index;
		macrotext = false;
	}) end;
	-----------------------------------------------------------
	equipmentset = function(name) return {
		type         = 'equipmentset';
		equipmentset = name;
	} end;
	-- Spell conversion ---------------------------------------
	spell = function(spellIndex, bookType, spellID)
		return ActionMap.spellID(spellID)
	end;
	-----------------------------------------------------------
	-- @brief Map a mount to an action
	-- @param mountID: mount journal ID
	mount = function(mountID)
		local spellID = select(2, C_MountJournal.GetMountInfoByID(mountID));
		if spellID then
			return ActionMap.mountSpell(spellID)
		end
	end;
	-----------------------------------------------------------
	-- @brief Map a mount's summoning spell to an action
	-- @param spellID: spell ID of the summoning spell
	-- A mount is summoned by its spell NAME, so the name is what the action
	-- keeps: the ring copies the saved action onto its secure `spell`
	-- attribute and the client casts that value by name. The same name goes
	-- to the button, which is why the link comes along - it carries the ID
	-- the button needs for the icon, the cooldown and the usability checks,
	-- and the name alone does not resolve through the spell API everywhere.
	mountSpell = function(spellID)
		local spellName = CPAPI.GetSpellInfo(spellID).name;
		if spellName then
			return {
				type  = 'spell';
				spell = spellName;
				link  = C_Spell.GetSpellLink(spellID) or C_Spell.GetSpellLink(spellName);
			}
		end
	end;
	-----------------------------------------------------------
	petaction = function(spellID, index)
		if index then
			return ActionMap.spellID(spellID)
		end
	end;
	---------------------------------------------------------------
	companion = function(companionID, companionType)
		if ( companionType == 'MOUNT' and C_MountJournal.GetMountInfoByID(companionID) ) then
			return ActionMap.mount(companionID)
		end
		local _, spellName = GetCompanionInfo(companionType, companionID)
		if spellName then
			return ActionMap.spellID(spellName)
		end
	end;
	---------------------------------------------------------------
	spellID = function(spellID) return {
		type  = 'spell';
		spell = spellID;
		link  = C_Spell.GetSpellLink(spellID)
	} end;
});
