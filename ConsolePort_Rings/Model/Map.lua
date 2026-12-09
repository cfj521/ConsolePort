local env, db = CPAPI.GetEnv(...)
---------------------------------------------------------------
---@see GetCursorInfo Secure handler map for ring actions/LAB
---------------------------------------------------------------
env.SecureHandlerMap = CreateFromMixins(db.ActionMap, {
	-- Custom types -----------------------------------------------
	ring = function(setID) return {
		type = 'custom';
		ring = setID;
		link = env.Frame:GetRingLink(setID);
	} end;
	---------------------------------------------------------------
	binding = function(bindingID) return {
		type    = 'custom';
		binding = bindingID;
	} end;
	---------------------------------------------------------------
	house = function(command) return {
		type  = 'custom';
		house = command;
	} end;
	---------------------------------------------------------------
	camp = function(command) return {
		type = 'custom';
		camp = command;
	} end;
	---------------------------------------------------------------
	page = function(page) return {
		type = 'custom';
		page = page;
	} end;
});

---------------------------------------------------------------
-- Camp actions
---------------------------------------------------------------
local CAMPFIRE_NEARBY    = 1283391;
local WELCOMING_CAMPFIRE = 1229739;
local COZY_SLEEPING_BAG  = 211527;

env.CampSpells = {
	sit         = CAMPFIRE_NEARBY;
	professions = WELCOMING_CAMPFIRE;
};

env.CampItems = {
	[COZY_SLEEPING_BAG] = CAMPFIRE_NEARBY;
};

local CampActions = {
	sit = {
		text      = env.L'Sit';
		macrotext = '/sit';
	};
	professions = {
		text      = TRADE_SKILLS;
		texture   = [[Interface\Icons\INV_Misc_Wrench_01]];
		macrotext = '/click ProfessionMicroButton';
	};
};

---------------------------------------------------------------
-- Mapping from type to usable LAB attributes
---------------------------------------------------------------
-- @brief Mount summons, resolved through the mount journal
-- A mount is summoned by its name, so the name is what an action stores and
-- what the secure slot casts. The name is not a spell identifier the spell
-- API resolves everywhere, though, and the button asks for such an ID for its
-- icon, its cooldown and its usability checks. The journal knows both halves,
-- so the name is mapped to its summoning spell's ID for display, and an
-- action mistakenly saved by ID is mapped back to its castable name.
local MountSpellIDByName, MountSpellNameByID, IsMountJournalScanned;

local function ScanMountJournal()
	MountSpellIDByName, MountSpellNameByID = {}, {};
	if not ( C_MountJournal and C_MountJournal.GetMountIDs ) then return end
	local numFound = 0;
	for _, mountID in ipairs(C_MountJournal.GetMountIDs()) do
		local spellID = select(2, C_MountJournal.GetMountInfoByID(mountID));
		local spellName = spellID and CPAPI.GetSpellInfo(spellID).name;
		if ( spellName and not MountSpellIDByName[spellName] ) then
			MountSpellIDByName[spellName] = spellID;
			MountSpellNameByID[spellID]   = spellName;
			numFound = numFound + 1;
		end
	end
	-- NOTE: an empty journal means it has not loaded yet, not that no mount is
	-- a spell. Leaving the flag unset lets a later lookup scan again.
	IsMountJournalScanned = numFound > 0 or nil;
end

local function ScanMountJournalOnce()
	if not IsMountJournalScanned then
		ScanMountJournal()
	end
end

local function GetMountSpellIDByName(name)
	if type(name) ~= 'string' then return end
	-- the journal resolves the summoning spell's own name directly, which
	-- covers a name the spell API does not know
	if ( C_MountJournal and C_MountJournal.GetMountFromSpell ) then
		local mountID = C_MountJournal.GetMountFromSpell(name);
		local spellID = mountID and select(2, C_MountJournal.GetMountInfoByID(mountID));
		if spellID then
			return spellID;
		end
	end
	ScanMountJournalOnce()
	return MountSpellIDByName[name];
end

local function GetMountSpellNameByID(spellID)
	if type(spellID) ~= 'number' then return end
	ScanMountJournalOnce()
	return MountSpellNameByID[spellID];
end

local function GetUsableSpellID(data)
	local spell = data.spell;
	-- NOTE: a spell can be stored by name, by ID, or with a link only. The
	-- action button needs a numeric ID for its icon, cooldown and usability
	-- checks, so every form is resolved to one here. The cast does not read
	-- this - the secure slot casts the stored action - which is why a mount
	-- keeps its name (see ActionMap.mountSpell).
	return tonumber(data.spellID)
		or tonumber(data.link and data.link:match('spell:(%d+)'))
		or tonumber(spell)
		or ( spell and CPAPI.GetSpellInfo(spell).spellID )
		or GetMountSpellIDByName(spell)
		or spell;
end

local function GetCustomAction(data)
	if data.ring then
		local _, _, name, texture = env:GetDescriptionFromRingLink(data.link)
		local secureEnvData = {
			type = env.Attributes.NestedRing;
			ring = tostring(data.ring);
		};
		return { -- LAB data
			func = CPAPI.Static(secureEnvData);
			text = name;
			texture = texture;
			tooltip = name;
		}, secureEnvData;
	end
	if data.binding then
		local desc, _, name, texture = db.Bindings:GetDescriptionForBinding(data.binding)
		local secureEnvData = {
			type = 'macro';
			macro = false;
			macrotext = data.binding:gsub('CLICK', '/click'):gsub(':', ' ')
		};
		return { -- LAB data
			func = CPAPI.Static(secureEnvData);
			text = name;
			texture = texture;
			tooltip = name;
		}, secureEnvData;
	end
	if data.house then
		local secureEnvData = {
			type = env.Attributes.Function;
			func = data.house;
		}
		return {
			func = function(_, context)
				if context == 'toggle' then
					return HousingFramesUtil.ToggleHouseEditor();
				end
			end;
			text = BINDING_NAME_HOUSING_TOGGLEEDITOR;
			tooltip = HOUSING_CONTROLS_EDITOR_BUTTON_ENTER;
			texture = function(self)
				self:SetAtlas('decor-controls-decoratemode-pressed', false)
				return function()
					self:SetTexCoord(0, 1, 0, 1)
				end
			end;
		}, secureEnvData;
	end
	if data.page then
		local name, texture, macrotext = db.Actionbar:GetPageAction(data.page)
		local secureEnvData = {
			type      = 'macro';
			macro     = false;
			macrotext = macrotext;
		};
		return { -- LAB data
			func    = CPAPI.Static(secureEnvData);
			text    = name;
			texture = texture;
			tooltip = name;
		}, secureEnvData;
	end
	if data.camp then
		local action = CampActions[data.camp];
		if not action then return end;
		local secureEnvData = {
			type      = 'macro';
			macro     = false;
			macrotext = action.macrotext;
		};
		return { -- LAB data
			func    = CPAPI.Static(secureEnvData);
			text    = action.text;
			texture = action.texture or C_Spell.GetSpellTexture(env.CampSpells[data.camp]);
			tooltip = action.text;
		}, secureEnvData;
	end
end

env.KindAndActionMap = {
	custom       = function(data) return GetCustomAction(data) end;
	spell        = function(data) return GetUsableSpellID(data) end;
	action       = function(data) return data.action end;
	item         = function(data) return data.item end;
	pet          = function(data) return data.action end;
	macro        = function(data) return data.macro end;
	equipmentset = function(data) return data.equipmentset end;
}

function env:GetKindAndAction(info)
	return info.type, self.KindAndActionMap[info.type](info);
end

---------------------------------------------------------------
---@see GetActionInfo Action info link map
---------------------------------------------------------------
env.LinkMap = {
	spell = function(spell, ...)
		local args = select('#', ...)
		if (args > 1) then
			local bookType = ...;
			return CPAPI.GetSpellBookItemLink(spell, bookType)
		end
		return C_Spell.GetSpellLink(spell)
	end;
	item = function(...)
		return select(2, ...)
	end;
}

function env:GetLinkFromActionInfo(type, ...)
	local func = self.LinkMap[type];
	if func then
		return func(...)
	end
end

---------------------------------------------------------------
-- Action data validation
---------------------------------------------------------------
env.ActionValidationMap = {
	macro = function(data)
		local macroID = data.macro;
		local info = CPAPI.GetMacroInfo(macroID)
		data.macrotext = false;
		if not data.body and info then
			return CreateFromMixins(data, info)
		elseif ( not info or ( data.body ~= info.body) ) then
			local bestMatchID, bestMatchScore = nil, math.huge;
			local test = { body = data.body, name = data.name, icon = data.icon }

			for id, other in pairs(CPAPI.GetAllMacroInfo()) do
				local score = 0;
				if other.body and test.body then
					score = score + CPAPI.MinEditDistance(other.body, test.body)
				end
				if other.name and test.name then
					score = score + CPAPI.MinEditDistance(other.name, test.name)
				end
				if other.icon == test.icon then
					score = score - 1 -- Matching icon reduces the score
				end
				if score < bestMatchScore then
					bestMatchScore, bestMatchID = score, id;
				end
			end

			if bestMatchID then
				return CreateFromMixins(data, CPAPI.GetMacroInfo(bestMatchID), {
					macro = bestMatchID;
				})
			end
		end
		return data;
	end;
	item = function(data, setID, idx)
		local item = data.item;
		local link = data.link;
		if not item and not link then
			return CPAPI.Log('Invalid item removed from %s in slot %d.',
				db.Bindings:ConvertRingSetIDToDisplayName(setID),
				idx
			);
		end
		if ( type(item) == 'number' ) then
			item = CPAPI.GetItemInfo(item).itemLink;
			link = item;
		end
		if not item then
			item = link;
		end
		item = tostring(item);
		---@see LibActionButton: Generic:SetStateFromHandlerInsecure/Item.GetCooldown
		if not tonumber(item) and not item:match('^|c[^|]+|H(item[%d:]+)|h%[') then
			return CPAPI.Log('Invalid item removed from %s:\nID: %s\nLink: %s',
				db.Bindings:ConvertRingSetIDToDisplayName(setID),
				item,
				tostring(link)
			);
		end
		return CreateFromMixins(data, { item = item, link = link });
	end;
	spell = function(data, setID, idx)
		if not env.IsSpellValidationReady then
			return data;
		end
		local spell = data.spell;
		local link  = data.link;
		if not spell and not link then
			return CPAPI.Log('Invalid spell removed from %s in slot %d.',
				db.Bindings:ConvertRingSetIDToDisplayName(setID),
				idx
			);
		end
		-- NOTE: A spell can be saved by name, by ID, or with a link only.
		-- Only a numeric ID can actually be checked: the spell API does not
		-- resolve every name, and mounts in particular are summoned by their
		-- spell name, which does not have to resolve back into a spell.
		local spellID = tonumber(spell)
			or ( spell and tonumber(spell:match('spell:(%d+)')) )
			or ( link and tonumber(link:match('spell:(%d+)')) );

		-- NOTE: a mount is summoned by its spell NAME, so an entry saved with
		-- the summoning spell's ID - which a previous build wrote - is put
		-- back on its name before anything tries to resolve that ID. Without
		-- the name the secure slot has nothing it can cast.
		if type(spell) == 'number' then
			local mountName = GetMountSpellNameByID(spell);
			if mountName then
				data.spell = mountName;
				return data;
			end
		end

		if spellID and not CPAPI.GetSpellInfo(spellID).spellID and not C_Spell.GetSpellLink(spellID) then
			-- NOTE: if the spellID is not found, the spell is invalid,
			-- at least for the current character.
			return CPAPI.Log('Invalid spell removed from %s:\nID: %s\nLink: %s',
				db.Bindings:ConvertRingSetIDToDisplayName(setID),
				tostring(spell),
				tostring(link)
			);
		end
		-- NOTE: No inline replacement is safe here, since some spells are not
		-- usable by their IDs. Ideally we'd replace all strings with spellIDs here,
		-- but e.g. mounts (which are mapped as spells) do not work unless invoked
		-- by their spell name.
		return data;
	end;
	custom = function(data, setID)
		if data.ring then
			if not env:GetSet(data.ring, true) then
				return CPAPI.Log('Expired ring %s removed from %s.',
					data.link, db.Bindings:ConvertRingSetIDToDisplayName(setID)
				);
			end
		end
		return data;
	end;
};

function env:ValidateAction(action, setID, idx)
	if not action then return end;
	local validator = self.ActionValidationMap[action.type];
	if validator then
		return validator(action, setID, idx);
	end
	return action;
end

---------------------------------------------------------------
-- Meta data validation
---------------------------------------------------------------
env.MetaValidationMap = {
	sticky = function(set, value)
		return Clamp(value, 1, #set);
	end;
};

function env:ValidateMeta(set, meta)
	local validMeta = {};
	for key, value in pairs(meta) do
		local validator = self.MetaValidationMap[key];
		if validator then
			value = validator(set, value);
		end
		validMeta[key] = value;
	end
	return validMeta;
end

---------------------------------------------------------------
-- Validator
---------------------------------------------------------------
function env:ValidateSet(setID, set)
	local validSet = {};
	local meta = set[env.Attributes.MetadataIndex] or {};
	for i = 1, #set do
		local validAction = self:ValidateAction(set[i], setID, i);
		if validAction then
			tinsert(validSet, validAction)
		end
	end
	wipe(set)
	tAppendAll(set, validSet)
	set[env.Attributes.MetadataIndex] = self:ValidateMeta(set, meta)
	return set;
end

function env:ValidateData(data)
	for setID, set in pairs(data) do
		self:ValidateSet(setID, set);
	end
	return data;
end