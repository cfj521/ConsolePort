local _, env = ...;
local UIHandler = env.UIHandler;
local hooksecurefunc = hooksecurefunc;
local RegisterStateDriver = RegisterStateDriver;

---------------------------------------------------------------
-- ElvUI action bars
---------------------------------------------------------------
local ElvUIHooked;
local ElvUIFrames = {
	holders = {
		'ElvUI_ExtraActionBarHolder';
		'ElvUI_ZoneAbilityHolder';
	};
	functions = {
		ActionBars = {
			'PositionAndSizeBar';
			'PositionAndSizeBarPet';
			'PositionAndSizeBarShapeShift';
			'PositionAndSizeTotemBar';
			'UpdateMicroBarVisibility';
			'ExtraButtons_GlobalFade';
			'ExtraButtons_Reparent';
		};
		Bags = {
			'BagBar_UpdateVisibility';
			'SizeAndPositionBagBar';
			'LoadBagBar';
		};
	};
};

local function GetElvUIModules()
	local ElvUI = _G.ElvUI;
	local E = ElvUI and ElvUI[1];
	if not E or not E.GetModule then return end;
	return E, E:GetModule('ActionBars', true), E:GetModule('Bags', true);
end

local function HideHolder(name)
	local holder = _G[name];
	if holder then
		holder:Hide()
	end
end

local function ShowHolder(name)
	local holder = _G[name];
	if holder then
		holder:Show()
	end
end

local function HideAllNow()
	local _, AB, B = GetElvUIModules();
	if not AB then return end;

	if AB.handledBars then
		for _, bar in pairs(AB.handledBars) do
			RegisterStateDriver(bar, 'visibility', 'hide')
			bar:Hide()
		end
	end

	local petBar = _G.ElvUI_BarPet;
	if petBar then
		RegisterStateDriver(petBar, 'show', 'hide')
		petBar:Hide()
	end

	local stanceBar = _G.ElvUI_StanceBar;
	if stanceBar then
		RegisterStateDriver(stanceBar, 'visibility', 'hide')
		stanceBar:Hide()
	end

	local totemBar = _G.ElvUI_TotemBar;
	if totemBar then
		RegisterStateDriver(totemBar, 'visibility', 'hide')
		totemBar:Hide()
	end

	local microBar = _G.ElvUI_MicroBar;
	if microBar then
		local tracker = microBar.visibility;
		if tracker then
			RegisterStateDriver(tracker, 'visibility', 'hide')
			tracker:Hide()
		end
		microBar:Hide()
	end

	if B and B.BagBar then
		RegisterStateDriver(B.BagBar, 'visibility', 'hide')
		B.BagBar:Hide()
	end

	for _, name in ipairs(ElvUIFrames.holders) do
		HideHolder(name)
	end
end

local function RestoreAllNow()
	local _, AB, B = GetElvUIModules();
	if not AB or not AB.Initialized then return end;

	if AB.handledBars then
		local barNames = {};
		for barName in pairs(AB.handledBars) do
			barNames[#barNames + 1] = barName;
		end
		for _, barName in ipairs(barNames) do
			AB:PositionAndSizeBar(barName)
		end
	end

	if type(AB.PositionAndSizeBarPet) == 'function' then
		AB:PositionAndSizeBarPet()
	end
	if type(AB.PositionAndSizeBarShapeShift) == 'function' then
		AB:PositionAndSizeBarShapeShift()
	end
	if _G.ElvUI_TotemBar and type(AB.PositionAndSizeTotemBar) == 'function' then
		AB:PositionAndSizeTotemBar()
	end

	local microBar = _G.ElvUI_MicroBar;
	if microBar and microBar.visibility and type(AB.UpdateMicroBarVisibility) == 'function' then
		AB:UpdateMicroBarVisibility()
	end

	if B and B.BagBar and type(B.BagBar_UpdateVisibility) == 'function' then
		B:BagBar_UpdateVisibility()
	end

	for _, name in ipairs(ElvUIFrames.holders) do
		ShowHolder(name)
	end
end

local function HideElvUIBarsNow()
	env.db:RunSafe(HideAllNow)
end

local function OnElvUIChanged()
	if env('hideElvUIBars') then
		HideElvUIBarsNow()
	end
end

local function HookElvUI()
	if ElvUIHooked then return end;
	local _, AB, B = GetElvUIModules();
	if not (AB or B) then return end;
	ElvUIHooked = true;

	local modules = {
		ActionBars = AB;
		Bags       = B;
	};
	for moduleName, functionNames in pairs(ElvUIFrames.functions) do
		local module = modules[moduleName];
		if module then
			for _, name in ipairs(functionNames) do
				if type(module[name]) == 'function' then
					hooksecurefunc(module, name, OnElvUIChanged)
				end
			end
		end
	end
end

function UIHandler:HideElvUIBars()
	HookElvUI()
	if env('hideElvUIBars') then
		HideElvUIBarsNow()
	end
end

function UIHandler:OnHideElvUISettingChanged(hidden)
	HookElvUI()
	if hidden then
		HideElvUIBarsNow()
	else
		env.db:RunSafe(RestoreAllNow)
	end
end

env:RegisterSafeCallback('Settings/hideElvUIBars', UIHandler.OnHideElvUISettingChanged, UIHandler)
env.db:RegisterSafeCallback('Settings/hideElvUIBars', UIHandler.OnHideElvUISettingChanged, UIHandler)

EventUtil.ContinueOnAddOnLoaded('ElvUI', function()
	HookElvUI()
	UIHandler:HideElvUIBars()
end)
