local cloneref = cloneref or function(c) return c end
local InputService: UserInputService = cloneref(game:GetService('UserInputService'));
local TextService: TextService = cloneref(game:GetService('TextService'));
local CoreGui: CoreGui = cloneref(game:GetService('CoreGui'));
local Teams: Teams = cloneref(game:GetService('Teams'));
local Players: Players = cloneref(game:GetService('Players'));
local RunService: RunService = cloneref(game:GetService('RunService'));
local TweenService: TweenService = cloneref(game:GetService('TweenService'));
local GuiService: GuiService = cloneref(game:GetService('GuiService'));
local HttpService: HttpService = cloneref(game:GetService('HttpService'));
local RenderStepped = RunService.RenderStepped;
local LocalPlayer = Players.LocalPlayer;
while not LocalPlayer do
	Players:GetPropertyChangedSignal('LocalPlayer'):Wait();
	LocalPlayer = Players.LocalPlayer;
end;
local Mouse = LocalPlayer:GetMouse();

local ProtectGui = protectgui or (function() end);
local GetHUI = gethui or (function() return CoreGui end);

local function Elevate()
	if setthreadidentity then
		pcall(setthreadidentity, 8);
	end;
end;

local OldLibrary = getgenv().Library;
if type(OldLibrary) == 'table' and type(OldLibrary.Unload) == 'function' and not OldLibrary.Unloaded then
	pcall(OldLibrary.Unload, OldLibrary);
end;

Elevate();

local ScreenGui = Instance.new('ScreenGui');
ProtectGui(ScreenGui);

ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global;
ScreenGui.ResetOnSpawn = false;
ScreenGui.AutoLocalize = false;
ScreenGui.Parent = GetHUI();

local Toggles = {};
local Options = {};

getgenv().Linoria = { 
	Toggles = Toggles,
	Options = Options
}

getgenv().Toggles = Toggles; 
getgenv().Options = Options;

local LibraryMainOuterFrame = nil;
local Library = {
	Registry = {};
	RegistryMap = {};

	HudRegistry = {};

	FontColor = Color3.fromRGB(255, 255, 255);
	MainColor = Color3.fromRGB(28, 28, 28);
	BackgroundColor = Color3.fromRGB(20, 20, 20);
	AccentColor = Color3.fromRGB(0, 85, 255);
	OutlineColor = Color3.fromRGB(50, 50, 50);
	RiskColor = Color3.fromRGB(255, 50, 50),

	Black = Color3.new(0, 0, 0);
	Font = Enum.Font.Code,

	OpenedFrames = {};
	DependencyBoxes = {};
	PopupClosers = {};

	Signals = {};
	ScreenGui = ScreenGui;

	ActiveTab = nil;
	Toggled = false;

	MinSize = Vector2.new(550, 300);
	IsMobile = false;
	DevicePlatform = Enum.Platform.None;
	CanDrag = true;
	CantDragForced = false;
	ShowCustomCursor = false; 
	TotalTabs = 0;
};

pcall(function() Library.DevicePlatform = InputService:GetPlatform(); end); 
Library.IsMobile = (Library.DevicePlatform == Enum.Platform.Android or Library.DevicePlatform == Enum.Platform.IOS);
Library.ElementHeight = Library.IsMobile and 26 or 20;
Library.ToggleSize = Library.IsMobile and 17 or 13;

if Library.IsMobile then
	Library.MinSize = Vector2.new(550, 200); 
end

local RainbowStep = 0
local Hue = 0

table.insert(Library.Signals, RenderStepped:Connect(function(Delta)
	RainbowStep = RainbowStep + Delta

	if RainbowStep >= (1 / 60) then
		Hue = (Hue + RainbowStep * 0.15) % 1;
		RainbowStep = 0;

		Library.CurrentRainbowHue = Hue;
		Library.CurrentRainbowColor = Color3.fromHSV(Hue, 0.8, 1);
	end;
end));

local function GetPlayersString(Exclude)
	local PlayerList = {};

	for _, Player in ipairs(Players:GetPlayers()) do
		if Player ~= Exclude then
			table.insert(PlayerList, Player.Name);
		end;
	end;

	table.sort(PlayerList, function(str1, str2) return str1 < str2 end);

	return PlayerList;
end;

local function GetTeamsString(Exclude)
	local TeamList = {};

	for _, Team in ipairs(Teams:GetTeams()) do
		if Team ~= Exclude then
			table.insert(TeamList, Team.Name);
		end;
	end;

	table.sort(TeamList, function(str1, str2) return str1 < str2 end);

	return TeamList;
end;

local function IsPointerHeld(Input)
	if Input.UserInputType == Enum.UserInputType.Touch then
		return Input.UserInputState ~= Enum.UserInputState.End and Input.UserInputState ~= Enum.UserInputState.Cancel;
	end;

	return InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1);
end;

local function GetPointerPosition(Input)
	if Input and Input.UserInputType == Enum.UserInputType.Touch then
		return Input.Position.X, Input.Position.Y;
	end;

	return Mouse.X, Mouse.Y;
end;

local function HidePlayer(Text)
	Text = tostring(Text);

	local Names = {};

	pcall(function()
		table.insert(Names, LocalPlayer.Name);
		table.insert(Names, LocalPlayer.DisplayName);
	end);

	for _, Name in ipairs(Names) do
		if type(Name) == 'string' and #Name >= 3 then
			Text = Text:gsub(Name:gsub('%p', '%%%0'), 'LocalPlayer');
		end;
	end;

	pcall(function()
		local UserId = LocalPlayer.UserId;

		if type(UserId) == 'number' and UserId > 0 then
			Text = Text:gsub(string.format('%d', UserId), 'UserId');
		end;
	end);

	return Text;
end;

function Library:HidePlayerName(Text)
	return HidePlayer(Text);
end;

local function AddListener(Object, Field, Func)
	assert(type(Func) == 'function', 'OnChanged: expected a function');

	local ListField = '_' .. Field .. 'Listeners';
	local List = rawget(Object, ListField);
	if not List then
		List = {};
		rawset(Object, ListField, List);

		local Version = 0;

		rawset(Object, Field, function(...)
			Version = Version + 1;

			local Mine = Version;

			for _, Listener in ipairs(table.clone(List)) do
				if Field == 'Changed' and Mine ~= Version then
					break;
				end;

				if Library.NotifyOnError then
					Library:SafeCallback(Listener, ...);
				else
					Elevate();
					local Success, Error = pcall(Listener, ...);
					if not Success then
						Library:LogError(Error);
						task.spawn(error, HidePlayer(Error), 0);
					end;
				end;
			end;
		end);
	end;

	table.insert(List, Func);

	local Connection = { Connected = true };
	function Connection:Disconnect()
		if not self.Connected then
			return;
		end;
		self.Connected = false;
		local Index = table.find(List, Func);
		if Index then
			table.remove(List, Index);
		end;
	end;
	Connection.Destroy = Connection.Disconnect;

	return Connection;
end;

Library.ErrorLog = {};

function Library:LogError(Message)
	local Stamp = '';

	pcall(function()
		Stamp = os.date('%H:%M:%S');
	end);

	table.insert(Library.ErrorLog, { Time = Stamp; Text = HidePlayer(Message) });

	while #Library.ErrorLog > 10 do
		table.remove(Library.ErrorLog, 1);
	end;
end;

function Library:SafeCallback(f, ...)
	if (not f) then
		return;
	end;

	Elevate();

	if not Library.NotifyOnError then
		local Results = table.pack(pcall(f, ...));
		Elevate();

		if not Results[1] then
			Library:LogError(Results[2]);
			task.spawn(error, HidePlayer(Results[2]), 0);
			return;
		end;

		return table.unpack(Results, 2, Results.n);
	end;

	local success, event = pcall(f, ...);
	Elevate();

	if not success then
		event = HidePlayer(event);
		Library:LogError(event);
		local _, i = event:find(":%d+: ");

		if not i then
			return Library:Notify(event, nil, nil, 'error');
		end;

		return Library:Notify(event:sub(i + 1), 3, nil, 'error');
	end;
end;

function Library:AttemptSave()
	local Manager = Library.SaveManager;

	if type(Manager) == 'table' and type(Manager.QueueAutoSave) == 'function' then
		Manager:QueueAutoSave();
	end;
end;

function Library:Create(Class, Properties)
	local _Instance = Class;

	if type(Class) == 'string' then
		_Instance = Instance.new(Class);
	end;

	for Property, Value in next, Properties do
		_Instance[Property] = Value;
	end;

	return _Instance;
end;

function Library:ApplyTextStroke(Inst)
	Inst.TextStrokeTransparency = 1;

	Library:Create('UIStroke', {
		Color = Color3.new(0, 0, 0);
		Thickness = 1;
		LineJoinMode = Enum.LineJoinMode.Miter;
		Parent = Inst;
	});
end;

function Library:CreateLabel(Properties, IsHud)
	local _Instance = Library:Create('TextLabel', {
		BackgroundTransparency = 1;
		Font = Library.Font;
		TextColor3 = Library.FontColor;
		TextSize = 16;
		TextStrokeTransparency = 0;
	});

	Library:ApplyTextStroke(_Instance);

	Library:AddToRegistry(_Instance, {
		TextColor3 = 'FontColor';
	}, IsHud);

	return Library:Create(_Instance, Properties);
end;

function Library:MakeDraggable(Instance, Cutoff)
	Instance.Active = true;

	Instance.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 then
			local ObjPos = Vector2.new(
				Mouse.X - Instance.AbsolutePosition.X,
				Mouse.Y - Instance.AbsolutePosition.Y
			);

			if ObjPos.Y > (Cutoff or 40) then
				return;
			end;

			while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
				Instance.Position = UDim2.new(
					0,
					Mouse.X - ObjPos.X + (Instance.Size.X.Offset * Instance.AnchorPoint.X),
					0,
					Mouse.Y - ObjPos.Y + (Instance.Size.Y.Offset * Instance.AnchorPoint.Y)
				);

				RenderStepped:Wait();
			end;
		end;
	end);

	if Library.IsMobile then
		local Dragging, DraggingInput, DraggingStart, StartPosition;

		local function IsMenuVisible()
			local Window = Library.Window;
			return Window ~= nil and Window.Holder ~= nil and Window.Holder.Visible == true;
		end;

		Library:GiveSignal(InputService.TouchStarted:Connect(function(Input)
			if Library.CantDragForced == true then
				Dragging = false
				return;
			end
			if not Dragging and Instance.Visible and IsMenuVisible() and not Library.PickerOpen and Library:MouseIsOverFrame(Instance, Input) and not Library:MouseIsOverOpenedFrame(Input) then
				if Input.Position.Y - Instance.AbsolutePosition.Y > (Cutoff or 40) + 10 then
					return;
				end;

				DraggingInput = Input;
				DraggingStart = Input.Position;
				StartPosition = Instance.Position;
				Dragging = true;
			end;
		end));
		Library:GiveSignal(InputService.TouchMoved:Connect(function(Input)
			if Library.CantDragForced == true then
				Dragging = false;
				return;
			end
			if Input == DraggingInput and Dragging and Library.CanDrag == true and IsMenuVisible() then
				local OffsetPos = Input.Position - DraggingStart;

				Instance.Position = UDim2.new(
					StartPosition.X.Scale,
					StartPosition.X.Offset + OffsetPos.X,
					StartPosition.Y.Scale,
					StartPosition.Y.Offset + OffsetPos.Y
				);
			end;
		end));
		Library:GiveSignal(InputService.TouchEnded:Connect(function(Input)
			if Input == DraggingInput then
				Dragging = false;
			end;
		end));
	end;
end;

function Library:MakeResizable(Instance, MinSize)
	if Library.IsMobile then
		return;
	end;

	Instance.Active = true;

	local ResizerImage_Size = 25;
	local ResizerImage_HoverTransparency = 0.5;

	local Resizer = Library:Create('Frame', {
		SizeConstraint = Enum.SizeConstraint.RelativeXX;
		BackgroundColor3 = Color3.new(0, 0, 0);
		BackgroundTransparency = 1;
		BorderSizePixel = 0;
		Size = UDim2.new(0, 30, 0, 30);
		Position = UDim2.new(1, -30, 1, -30);
		Visible = true;
		ClipsDescendants = true;
		ZIndex = 1;
		Parent = Instance;
	});

	local ResizerImage = Library:Create('ImageButton', {
		BackgroundColor3 = Library.AccentColor;
		BackgroundTransparency = 1;
		BorderSizePixel = 0;
		Size = UDim2.new(2, 0, 2, 0);
		Position = UDim2.new(1, -30, 1, -30);
		ZIndex = 2;
		Parent = Resizer;
	});

	local ResizerImageUICorner = Library:Create('UICorner', {
		CornerRadius = UDim.new(0.5, 0);
		Parent = ResizerImage;
	});

	Library:AddToRegistry(ResizerImage, { BackgroundColor3 = 'AccentColor'; });

	Resizer.Size = UDim2.fromOffset(ResizerImage_Size, ResizerImage_Size);
	Resizer.Position = UDim2.new(1, -ResizerImage_Size, 1, -ResizerImage_Size);
	MinSize = MinSize or Library.MinSize;

	local OffsetPos;
	Resizer.Parent = Instance;

	local function FinishResize(Transparency)
		ResizerImage.Position = UDim2.new();
		ResizerImage.Size = UDim2.new(2, 0, 2, 0);
		ResizerImage.Parent = Resizer;
		ResizerImage.BackgroundTransparency = Transparency;
		ResizerImageUICorner.Parent = ResizerImage;
		OffsetPos = nil;
	end;

	ResizerImage.MouseButton1Down:Connect(function()
		if not OffsetPos then
			OffsetPos = Vector2.new(Mouse.X - (Instance.AbsolutePosition.X + Instance.AbsoluteSize.X), Mouse.Y - (Instance.AbsolutePosition.Y + Instance.AbsoluteSize.Y));

			ResizerImage.BackgroundTransparency = 1
			ResizerImage.Size = UDim2.fromOffset(Library.ScreenGui.AbsoluteSize.X, Library.ScreenGui.AbsoluteSize.Y);
			ResizerImage.Position = UDim2.new();
			ResizerImageUICorner.Parent = nil;
			ResizerImage.Parent = Library.ScreenGui;
		end;
	end);

	ResizerImage.MouseMoved:Connect(function()
		if OffsetPos then		
			local MousePos = Vector2.new(Mouse.X - OffsetPos.X, Mouse.Y - OffsetPos.Y);
			local FinalSize = Vector2.new(math.clamp(MousePos.X - Instance.AbsolutePosition.X, MinSize.X, math.huge), math.clamp(MousePos.Y - Instance.AbsolutePosition.Y, MinSize.Y, math.huge));
			Instance.Size = UDim2.fromOffset(FinalSize.X, FinalSize.Y);
		end;
	end);

	ResizerImage.MouseEnter:Connect(function()
		FinishResize(ResizerImage_HoverTransparency);		
	end);

	ResizerImage.MouseLeave:Connect(function() 
		FinishResize(1);
	end);

	ResizerImage.MouseButton1Up:Connect(function()
		FinishResize(ResizerImage_HoverTransparency);
	end);
end;

local SharedTooltip = nil;

local function GetSharedTooltip()
	if SharedTooltip then
		return SharedTooltip;
	end;

	local Frame = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor,
		BorderColor3 = Library.OutlineColor,

		Size = UDim2.fromOffset(0, 0),
		ZIndex = 100,
		Parent = Library.ScreenGui,

		Visible = false,
	});

	local Label = Library:CreateLabel({
		Position = UDim2.fromOffset(3, 1),
		Size = UDim2.fromOffset(0, 0);
		TextSize = 14;
		Text = '',
		TextColor3 = Library.FontColor,
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 101,

		Parent = Frame;
	});

	Library:AddToRegistry(Frame, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'OutlineColor';
	});

	SharedTooltip = { Frame = Frame; Label = Label; Owner = nil };

	return SharedTooltip;
end;

function Library:HideToolTip()
	if SharedTooltip then
		SharedTooltip.Owner = nil;
		SharedTooltip.Frame.Visible = false;
	end;
end;

function Library:AddToolTip(InfoStr, HoverInstance)
	local Shared = GetSharedTooltip();
	local Tooltip, Label = Shared.Frame, Shared.Label;
	local Token = {};

	local IsHovering = false
	local TouchShown = false

	local function Claim()
		local Screen = Library.ScreenGui.AbsoluteSize;
		local MaxWidth = Screen.X > 0 and math.max(120, Screen.X - 16) or 1920;
		local Wrapped = Library:GetTextBounds(InfoStr, Label.Font, 14, Vector2.new(10000, 2000)) > MaxWidth;
		local FitX, FitY = Library:GetTextBounds(InfoStr, Label.Font, 14, Vector2.new(MaxWidth, 2000));

		Shared.Owner = Token;
		Label.TextWrapped = Wrapped;
		Label.Text = InfoStr;
		if Wrapped then
			FitX = FitX + 2;
		end;

		Tooltip.Size = UDim2.fromOffset(FitX + 5, FitY + 4);
		Label.Size = UDim2.fromOffset(FitX, FitY);

		return FitX + 5, FitY + 4;
	end;

	local function Release()
		if Shared.Owner == Token then
			Shared.Owner = nil;
			Tooltip.Visible = false;
		end;
	end;

	local function IsTouchShown()
		if TouchShown and Shared.Owner ~= Token then
			TouchShown = false
		end

		return TouchShown
	end

	HoverInstance.MouseEnter:Connect(function()
		if IsTouchShown() or Library.PickerOpen or Library:MouseIsOverOpenedFrame() then
			return
		end

		if InputService:GetLastInputType() == Enum.UserInputType.Touch then
			return
		end

		IsHovering = true

		local Width, Height = Claim();

		local function Follow()
			local Screen = Library.ScreenGui.AbsoluteSize
			local X, Y = Mouse.X + 15, Mouse.Y + 12

			if Screen.X > 0 and Screen.Y > 0 then
				X = math.clamp(X, 0, math.max(0, Screen.X - Width - 2))

				if Y + Height > Screen.Y then
					Y = math.max(0, Mouse.Y - Height - 4)
				end
			end

			Tooltip.Position = UDim2.fromOffset(X, Y)
		end

		Follow()
		Tooltip.Visible = true

		while IsHovering and Shared.Owner == Token and not Library.Unloaded do
			RunService.Heartbeat:Wait()
			if not IsHovering or Shared.Owner ~= Token then
				break
			end
			if Library.PickerOpen then
				Release()
				break
			end
			if not HoverInstance:IsDescendantOf(Library.ScreenGui) then
				Release()
				break
			end
			Follow()
		end

		IsHovering = false
	end)

	HoverInstance.MouseLeave:Connect(function()
		IsHovering = false
		if not IsTouchShown() then
			Release()
		end
	end)

	local function HideTouchTooltip()
		if TouchShown then
			TouchShown = false
			Release()
		end
	end

	local function ShowTouchTooltip()
		local Width, Height = Claim();
		local Screen = Library.ScreenGui.AbsoluteSize
		local Position, Size = HoverInstance.AbsolutePosition, HoverInstance.AbsoluteSize

		local X = math.clamp(Position.X, 4, math.max(4, Screen.X - Width - 4))
		local Y = Position.Y - Height - 8
		if Y < 4 then
			Y = Position.Y + Size.Y + 8
		end

		IsHovering = false
		TouchShown = true
		Tooltip.Position = UDim2.fromOffset(X, Y)
		Tooltip.Visible = true

		local Connection
		Connection = InputService.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.Touch or Input.UserInputType == Enum.UserInputType.MouseButton1 then
				Connection:Disconnect()
				HideTouchTooltip()
			end
		end)

	end

	HoverInstance.InputBegan:Connect(function(Input)
		if Input.UserInputType ~= Enum.UserInputType.Touch or Library.PickerOpen or Library:MouseIsOverOpenedFrame(Input) then
			return
		end

		local Start = Input.Position

		task.delay(0.45, function()
			if Library.Unloaded then
				return
			end

			if Input.UserInputState == Enum.UserInputState.End or Input.UserInputState == Enum.UserInputState.Cancel then
				return
			end

			if (Input.Position - Start).Magnitude > 10 or Library.PickerOpen then
				return
			end

			if not HoverInstance:IsDescendantOf(Library.ScreenGui) then
				return
			end

			Library.LongPressInput = Input

			if Library.CancelPendingTap then
				Library.CancelPendingTap()
			end

			ShowTouchTooltip()
		end)
	end)
end

function Library:OnHighlight(HighlightInstance, Instance, Properties, PropertiesDefault, condition)
	local function undoHighlight()
		local Reg = Library.RegistryMap[Instance];

		for Property, ColorIdx in next, PropertiesDefault do
			Instance[Property] = Library[ColorIdx] or ColorIdx;

			if Reg and Reg.Properties[Property] then
				Reg.Properties[Property] = ColorIdx;
			end;
		end;
	end
	local function IsCovered()
		if Library.PickerOpen then
			return true;
		end;

		for Frame in next, Library.OpenedFrames do
			if Frame.Visible and not HighlightInstance:IsDescendantOf(Frame) and Library:MouseIsOverFrame(Frame) then
				return true;
			end;
		end;

		return false;
	end

	local function doHighlight()
		if IsCovered() or (condition and not condition()) then undoHighlight() return end
		local Reg = Library.RegistryMap[Instance];

		for Property, ColorIdx in next, Properties do
			Instance[Property] = Library[ColorIdx] or ColorIdx;

			if Reg and Reg.Properties[Property] then
				Reg.Properties[Property] = ColorIdx;
			end;
		end;
	end

	HighlightInstance.MouseEnter:Connect(function()
		doHighlight()
	end)
	HighlightInstance.MouseMoved:Connect(function()
		doHighlight()
	end)
	HighlightInstance.MouseLeave:Connect(function()
		undoHighlight()
	end)
end;

function Library:MouseIsOverOpenedFrame(Input)
	local Pos = Mouse;
	if Library.IsMobile and Input then 
		Pos = Input.Position;
	end;
	for Frame, _ in next, Library.OpenedFrames do
		local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize;

		if Pos.X >= AbsPos.X and Pos.X <= AbsPos.X + AbsSize.X
			and Pos.Y >= AbsPos.Y and Pos.Y <= AbsPos.Y + AbsSize.Y then

			return true;
		end;
	end;
end;

function Library:MouseIsOverFrame(Frame, Input)
	local Pos = Mouse;
	if Library.IsMobile and Input then 
		Pos = Input.Position;
	end;
	local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize;

	if Pos.X >= AbsPos.X and Pos.X <= AbsPos.X + AbsSize.X
		and Pos.Y >= AbsPos.Y and Pos.Y <= AbsPos.Y + AbsSize.Y then

		return true;
	end;
end;

local DependencyUpdateQueued = false;

local function RunDependencyUpdates()
	DependencyUpdateQueued = false;

	if Library.Unloaded then
		return;
	end;

	Elevate();
	for _, Depbox in next, Library.DependencyBoxes do
		Depbox:Update();
	end;
end;

function Library:UpdateDependencyBoxes(Now)
	if Now == true then
		RunDependencyUpdates();
		return;
	end;

	if DependencyUpdateQueued then
		return;
	end;

	DependencyUpdateQueued = true;
	task.defer(RunDependencyUpdates);
end;

function Library:MapValue(Value, MinA, MaxA, MinB, MaxB)
	return (1 - ((Value - MinA) / (MaxA - MinA))) * MinB + ((Value - MinA) / (MaxA - MinA)) * MaxB;
end;

function Library:GetTextBounds(Text, Font, Size, Resolution)
	local Bounds = TextService:GetTextSize(Text, Size, Font, Resolution or Vector2.new(1920, 1080))
	return Bounds.X, Bounds.Y
end;

function Library:GetDarkerColor(Color)
	local H, S, V = Color3.toHSV(Color);
	return Color3.fromHSV(H, S, V / 1.5);
end;
Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor);

function Library:AddToRegistry(Instance, Properties, IsHud)
	local Existing = Library.RegistryMap[Instance];

	if Existing then
		for Property, ColorIdx in next, Properties do
			Existing.Properties[Property] = ColorIdx;
		end;

		if IsHud and not table.find(Library.HudRegistry, Existing) then
			table.insert(Library.HudRegistry, Existing);
		end;

		return;
	end;

	local Idx = #Library.Registry + 1;
	local Data = {
		Instance = Instance;
		Properties = Properties;
		Idx = Idx;
	};

	table.insert(Library.Registry, Data);
	Library.RegistryMap[Instance] = Data;

	if IsHud then
		table.insert(Library.HudRegistry, Data);
	end;
end;

function Library:RemoveFromRegistry(Instance)
	local Data = Library.RegistryMap[Instance];

	if Data then
		for Idx = #Library.Registry, 1, -1 do
			if Library.Registry[Idx] == Data then
				table.remove(Library.Registry, Idx);
				break;
			end;
		end;

		for Idx = #Library.HudRegistry, 1, -1 do
			if Library.HudRegistry[Idx] == Data then
				table.remove(Library.HudRegistry, Idx);
				break;
			end;
		end;

		Library.RegistryMap[Instance] = nil;
	end;
end;

function Library:UpdateColorsUsingRegistry(Fields)
	if type(Fields) ~= 'table' then
		Fields = nil;
	end;

	for Idx, Object in next, Library.Registry do
		for Property, ColorIdx in next, Object.Properties do
			if type(ColorIdx) == 'string' then
				if not Fields or Fields[ColorIdx] then
					Object.Instance[Property] = Library[ColorIdx];
				end;
			elseif type(ColorIdx) == 'function' and (not Fields or Fields.MainColor) then
				Object.Instance[Property] = ColorIdx()
			end
		end;
	end;
end;

function Library:GiveSignal(Signal)
	if Library.Unloaded then
		Signal:Disconnect();
		return;
	end;

	table.insert(Library.Signals, Signal)
end

function Library:Unload()
	if Library.Unloaded then
		return
	end
	Library.Unloaded = true

	for _, Callback in ipairs(Library.UnloadCallbacks) do
		local Success, Error = pcall(Callback)
		if not Success then
			warn(HidePlayer(Error))
		end
	end
	table.clear(Library.UnloadCallbacks)

	for Idx = #Library.Signals, 1, -1 do
		local Connection = table.remove(Library.Signals, Idx)
		pcall(Connection.Disconnect, Connection)
	end

	local Current = coroutine.running()
	for _, Thread in ipairs(Library.Threads) do
		if Thread ~= Current then
			pcall(task.cancel, Thread)
		end
	end
	table.clear(Library.Threads)

	Elevate();
	ScreenGui:Destroy()

	if getgenv().Library == Library then
		getgenv().Library = nil
	end
end

Library.UnloadCallbacks = {}
Library.Threads = {}

function Library:Connect(Signal, Callback)
	local Connection = Signal:Connect(Callback)
	if Library.Unloaded then
		Connection:Disconnect()
		return Connection
	end
	table.insert(Library.Signals, Connection)
	return Connection
end

function Library:Spawn(Callback, ...)
	local Thread = task.spawn(Callback, ...)
	if Library.Unloaded then
		pcall(task.cancel, Thread)
		return Thread
	end
	for Idx = #Library.Threads, 1, -1 do
		if coroutine.status(Library.Threads[Idx]) == 'dead' then
			table.remove(Library.Threads, Idx)
		end
	end
	table.insert(Library.Threads, Thread)
	return Thread
end

function Library:Loop(Interval, Callback)
	return Library:Spawn(function()
		while not Library.Unloaded do
			Elevate()
			local Success, Error = pcall(Callback)
			if not Success then
				warn(HidePlayer(Error))
			end
			task.wait(Interval)
		end
	end)
end

function Library:OnUnload(Callback)
	table.insert(Library.UnloadCallbacks, Callback)
end

local function CleanTask(Task)
	local Kind = typeof(Task)
	if Kind == 'RBXScriptConnection' then
		Task:Disconnect()
	elseif Kind == 'function' then
		Task()
	elseif Kind == 'thread' then
		local Cancelled = false
		if coroutine.running() ~= Task then
			Cancelled = pcall(task.cancel, Task)
		end
		if not Cancelled then
			task.defer(function()
				pcall(task.cancel, Task)
			end)
		end
	elseif Kind == 'Instance' then
		Task:Destroy()
	elseif type(Task) == 'table' then
		if type(Task.Destroy) == 'function' then
			Task:Destroy()
		elseif type(Task.Disconnect) == 'function' then
			Task:Disconnect()
		end
	end
end

local function SafeCleanTask(Task)
	local Success, Error = pcall(CleanTask, Task)
	if not Success then
		warn('[Maid] Cleanup error: ' .. HidePlayer(Error))
	end
end

local function IsValidTask(Task)
	local Kind = typeof(Task)
	return Kind == 'function' or Kind == 'thread' or Kind == 'RBXScriptConnection' or Kind == 'Instance'
		or (Kind == 'table' and (type(Task.Destroy) == 'function' or type(Task.Disconnect) == 'function'))
end

local ActiveMaids = {}
local MaidTasks = setmetatable({}, { __mode = 'k' })

local Maid = {}
Maid.ClassName = 'Maid'

function Maid.new()
	local self = setmetatable({}, Maid)
	MaidTasks[self] = {}
	return self
end

function Maid.isMaid(Value)
	return type(Value) == 'table' and getmetatable(Value) == Maid
end

function Maid.__index(self, Key)
	if Maid[Key] ~= nil then
		return Maid[Key]
	end
	return MaidTasks[self][Key]
end

function Maid.__newindex(self, Key, NewTask)
	if Maid[Key] ~= nil then
		error(string.format("Cannot use '%s' as a Maid key", tostring(Key)), 2)
	end

	local Tasks = MaidTasks[self]
	local Old = Tasks[Key]
	if Old == NewTask then
		return
	end

	if NewTask ~= nil and Library.Unloaded then
		Tasks[Key] = nil
		SafeCleanTask(NewTask)
	else
		Tasks[Key] = NewTask
		if NewTask ~= nil then
			ActiveMaids[self] = true
		elseif next(Tasks) == nil then
			ActiveMaids[self] = nil
		end
	end

	if Old ~= nil then
		SafeCleanTask(Old)
	end
end

function Maid:GiveTask(Task)
	if not Task then
		error('Task cannot be false or nil', 2)
	end
	if not IsValidTask(Task) then
		warn('[Maid.GiveTask] Task of type ' .. typeof(Task) .. ' has no Destroy or Disconnect and will be ignored on cleanup\n' .. debug.traceback())
	end

	local Index = #MaidTasks[self] + 1
	self[Index] = Task
	return Index
end

function Maid:Add(Task)
	self:GiveTask(Task)
	return Task
end

function Maid:DoCleaning()
	local Tasks = MaidTasks[self]

	for Key, Task in pairs(Tasks) do
		if typeof(Task) == 'RBXScriptConnection' then
			Tasks[Key] = nil
			Task:Disconnect()
		end
	end

	local Key, Task = next(Tasks)
	while Task ~= nil do
		Tasks[Key] = nil
		SafeCleanTask(Task)
		Key, Task = next(Tasks)
	end

	ActiveMaids[self] = nil
end

Maid.Destroy = Maid.DoCleaning

Library.Maid = setmetatable({
	new = Maid.new,
	isMaid = Maid.isMaid,
	ClassName = 'Maid',
}, {
	__call = function()
		return Maid.new()
	end,
})

function Library:OnCharacter(Callback)
	assert(type(Callback) == 'function', 'OnCharacter: expected a function');

	local Watcher = Library.Maid.new();
	local CurrentCharacter = nil;

	local function Setup(Character)
		CurrentCharacter = Character;
		local CharacterMaid = Library.Maid.new();
		Watcher.Character = CharacterMaid;

		CharacterMaid:GiveTask(task.spawn(function()
			local Humanoid = Character:WaitForChild('Humanoid', 10);
			Callback(Character, CharacterMaid, Humanoid);
		end));
	end;

	Watcher:GiveTask(LocalPlayer.CharacterAdded:Connect(Setup));
	Watcher:GiveTask(LocalPlayer.CharacterRemoving:Connect(function(Character)
		if Character == CurrentCharacter then
			CurrentCharacter = nil;
			Watcher.Character = nil;
		end;
	end));

	if LocalPlayer.Character then
		Setup(LocalPlayer.Character);
	end;

	return Watcher;
end;

function Library:Throttle(Interval, Callback, Config)
	assert(type(Interval) == 'number', 'Throttle: expected a number interval');
	assert(type(Callback) == 'function', 'Throttle: expected a function');

	Config = Config or {};
	local Leading = Config.Leading ~= false;
	local Trailing = Config.Trailing ~= false;

	local NextAllowed = 0;
	local PendingArgs = nil;
	local Scheduled = false;

	local function Run(...)
		if Library.Unloaded then
			return;
		end;
		NextAllowed = os.clock() + Interval;
		Callback(...);
	end;

	local function ScheduleTrailing(Delay)
		if Scheduled then
			return;
		end;
		Scheduled = true;
		Library:Spawn(function()
			task.wait(Delay);
			Scheduled = false;
			if PendingArgs then
				local Args = PendingArgs;
				PendingArgs = nil;
				Run(table.unpack(Args, 1, Args.n));
			end;
		end);
	end;

	return function(...)
		local Now = os.clock();
		if Now >= NextAllowed and not Scheduled then
			if Leading then
				Run(...);
			elseif Trailing then
				PendingArgs = table.pack(...);
				NextAllowed = Now + Interval;
				ScheduleTrailing(Interval);
			end;
			return;
		end;

		if Trailing then
			PendingArgs = table.pack(...);
			ScheduleTrailing(math.max(0, NextAllowed - Now));
		end;
	end;
end;

function Library:Debounce(Delay, Callback)
	assert(type(Delay) == 'number', 'Debounce: expected a number delay');
	assert(type(Callback) == 'function', 'Debounce: expected a function');

	local Version = 0;

	return function(...)
		Version = Version + 1;
		local MyVersion = Version;
		local Args = table.pack(...);

		Library:Spawn(function()
			task.wait(Delay);
			if MyVersion == Version and not Library.Unloaded then
				Callback(table.unpack(Args, 1, Args.n));
			end;
		end);
	end;
end;

local EveryTimestamps = {};

function Library:Every(Key, Interval)
	local Now = os.clock();
	if Now - (EveryTimestamps[Key] or -math.huge) >= Interval then
		EveryTimestamps[Key] = Now;
		return true;
	end;
	return false;
end;

--[[
	Fuzzy matching below is adapted from fzy-lua (https://github.com/swarn/fzy-lua),
	as included in NevermoreEngine (https://github.com/Quenty/NevermoreEngine).

	The MIT License (MIT)

	Copyright (c) 2020 Seth Warn

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in
	all copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
	THE SOFTWARE.
]]

local FUZZY_GAP_LEADING = -0.005;
local FUZZY_GAP_TRAILING = -0.005;
local FUZZY_GAP_INNER = -0.01;
local FUZZY_CONSECUTIVE = 1.0;
local FUZZY_SLASH = 0.9;
local FUZZY_WORD = 0.8;
local FUZZY_CAPITAL = 0.7;
local FUZZY_DOT = 0.6;
local FUZZY_MAX_LENGTH = 1024;

local function FuzzyBonuses(Haystack)
	local Bonuses = {};
	local Last = '/';
	for Index = 1, #Haystack do
		local Char = Haystack:sub(Index, Index);
		if Last == '/' or Last == '\\' then
			Bonuses[Index] = FUZZY_SLASH;
		elseif Last == '-' or Last == '_' or Last == ' ' then
			Bonuses[Index] = FUZZY_WORD;
		elseif Last == '.' then
			Bonuses[Index] = FUZZY_DOT;
		elseif Last:match('%l') and Char:match('%u') then
			Bonuses[Index] = FUZZY_CAPITAL;
		else
			Bonuses[Index] = 0;
		end;
		Last = Char;
	end;
	return Bonuses;
end;

function Library:FuzzyScore(Needle, Haystack)
	Needle, Haystack = tostring(Needle), tostring(Haystack);
	local NeedleLength, HaystackLength = #Needle, #Haystack;
	if NeedleLength == 0 or NeedleLength > HaystackLength or HaystackLength > FUZZY_MAX_LENGTH then
		return nil;
	end;

	local LowerNeedle, LowerHaystack = Needle:lower(), Haystack:lower();
	if LowerNeedle == LowerHaystack then
		return math.huge;
	end;

	local SearchFrom = 1;
	for Index = 1, NeedleLength do
		SearchFrom = LowerHaystack:find(LowerNeedle:sub(Index, Index), SearchFrom, true);
		if not SearchFrom then
			return nil;
		end;
		SearchFrom = SearchFrom + 1;
	end;

	local Bonuses = FuzzyBonuses(Haystack);
	local HaystackChars = {};
	for Index = 1, HaystackLength do
		HaystackChars[Index] = LowerHaystack:sub(Index, Index);
	end;

	local PreviousD, PreviousM = nil, nil;
	for Row = 1, NeedleLength do
		local D, M = {}, {};
		local Best = -math.huge;
		local Gap = Row == NeedleLength and FUZZY_GAP_TRAILING or FUZZY_GAP_INNER;
		local NeedleChar = LowerNeedle:sub(Row, Row);

		for Column = 1, HaystackLength do
			if NeedleChar == HaystackChars[Column] then
				local Score = -math.huge;
				if Row == 1 then
					Score = (Column - 1) * FUZZY_GAP_LEADING + Bonuses[Column];
				elseif Column > 1 then
					Score = math.max(PreviousM[Column - 1] + Bonuses[Column], PreviousD[Column - 1] + FUZZY_CONSECUTIVE);
				end;
				D[Column] = Score;
				Best = math.max(Score, Best + Gap);
			else
				D[Column] = -math.huge;
				Best = Best + Gap;
			end;
			M[Column] = Best;
		end;

		PreviousD, PreviousM = D, M;
	end;

	return PreviousM[HaystackLength];
end;

function Library:FuzzyFilter(Needle, Values)
	local Results = {};
	for Index, Value in ipairs(Values) do
		local Score = Library:FuzzyScore(Needle, Value);
		if Score then
			table.insert(Results, { Value = Value, Score = Score, Index = Index });
		end;
	end;

	table.sort(Results, function(A, B)
		if A.Score ~= B.Score then
			return A.Score > B.Score;
		end;
		return A.Index < B.Index;
	end);

	local Sorted = {};
	for Index, Result in ipairs(Results) do
		Sorted[Index] = Result.Value;
	end;
	return Sorted;
end;

Library:OnUnload(function()
	local Key = next(ActiveMaids)
	while Key ~= nil do
		ActiveMaids[Key] = nil
		local Success, Error = pcall(Maid.DoCleaning, Key)
		if not Success then
			warn('[Maid] Cleanup error: ' .. HidePlayer(Error))
		end
		Key = next(ActiveMaids)
	end
end)

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(Instance)
	if Library.RegistryMap[Instance] == nil then
		return;
	end;

	task.defer(function()
		if Library.Unloaded or Instance:IsDescendantOf(ScreenGui) then
			return;
		end;

		if Library.RegistryMap[Instance] then
			Library:RemoveFromRegistry(Instance);
		end;
	end);
end))

local KeybindResizeQueued = false;

function Library:ResizeKeybindFrame()
	if KeybindResizeQueued then
		return;
	end;

	KeybindResizeQueued = true;

	task.defer(function()
		KeybindResizeQueued = false;

		if Library.Unloaded or not Library.KeybindContainer then
			return;
		end;

		Elevate();

		local YSize = 0
		local XSize = 0

		for _, Label in next, Library.KeybindContainer:GetChildren() do
			if Label:IsA('TextLabel') and Label.Visible then
				YSize = YSize + 18;
				if (Label.TextBounds.X > XSize) then
					XSize = Label.TextBounds.X
				end
			end;
		end;

		Library.KeybindFrame.Size = UDim2.new(0, math.max(XSize + 10, 210), 0, YSize + 23)
	end);
end;

local TapTracker = nil;

function Library.CancelPendingTap()
	TapTracker = nil;
end;

local function TrackTap(Input, Scroller, Callback)
	TapTracker = {
		Input = Input;
		Start = Input.Position;
		Scroller = Scroller;
		Canvas = Scroller and Scroller.CanvasPosition;
		Callback = Callback;
	};
end;

Library:GiveSignal(InputService.InputEnded:Connect(function(Input)
	if not TapTracker or TapTracker.Input ~= Input then
		return;
	end;

	local Tap = TapTracker;
	TapTracker = nil;

	if (Input.Position - Tap.Start).Magnitude > 10 then
		return;
	end;

	if Tap.Scroller and (Tap.Scroller.CanvasPosition - Tap.Canvas).Magnitude > 2 then
		return;
	end;

	Tap.Callback();
end));

local BaseAddons = {};

do
	local Funcs = {};

	function Funcs:AddColorPicker(Idx, Info)
		local ParentObj = self
		local ToggleLabel = self.TextLabel;

		assert(Info.Default, 'AddColorPicker: Missing default value.');

		local ColorPicker = {
			Value = Info.Default;
			Transparency = Info.Transparency or 0;
			Type = 'ColorPicker';
			Title = type(Info.Title) == 'string' and Info.Title or 'Color picker',
			Callback = Info.Callback or function(Color) end;
		};

		function ColorPicker:SetHSVFromRGB(Color)
			local H, S, V = Color3.toHSV(Color);

			ColorPicker.Hue = H;
			ColorPicker.Sat = S;
			ColorPicker.Vib = V;
		end;

		ColorPicker:SetHSVFromRGB(ColorPicker.Value);

		local DisplayFrame = Library:Create('Frame', {
			BackgroundColor3 = ColorPicker.Value;
			BorderColor3 = Library:GetDarkerColor(ColorPicker.Value);
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(0, 28, 0, 14);
			ZIndex = 6;
			Parent = ToggleLabel;
		});

		local CheckerFrame = Library:Create('ImageLabel', {
			BorderSizePixel = 0;
			Size = UDim2.new(0, 27, 0, 13);
			ZIndex = 5;
			Image = 'http://www.roblox.com/asset/?id=12977615774';
			Visible = not not Info.Transparency;
			Parent = DisplayFrame;
		});

		local PickerFrameOuter = Library:Create('Frame', {
			Name = 'Color';
			BackgroundColor3 = Color3.new(1, 1, 1);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.fromOffset(230, Info.Transparency and 271 or 253);
			Active = true;
			Visible = false;
			ZIndex = 15;
			Parent = ScreenGui,
		});

		local function UpdatePickerPosition()
			local Screen, Size = ScreenGui.AbsoluteSize, PickerFrameOuter.Size;

			PickerFrameOuter.Position = UDim2.fromOffset(
				math.clamp(DisplayFrame.AbsolutePosition.X, 0, math.max(0, Screen.X - Size.X.Offset)),
				math.clamp(DisplayFrame.AbsolutePosition.Y + 18, 0, math.max(0, Screen.Y - Size.Y.Offset))
			);
		end;

		DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(UpdatePickerPosition);

		local PickerFrameInner = Library:Create('Frame', {
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 16;
			Parent = PickerFrameOuter;
		});

		local Highlight = Library:Create('Frame', {
			BackgroundColor3 = Library.AccentColor;
			BorderSizePixel = 0;
			Size = UDim2.new(1, 0, 0, 2);
			ZIndex = 17;
			Parent = PickerFrameInner;
		});

		local SatVibMapOuter = Library:Create('Frame', {
			BorderColor3 = Color3.new(0, 0, 0);
			Position = UDim2.new(0, 4, 0, 25);
			Size = UDim2.new(0, 200, 0, 200);
			ZIndex = 17;
			Parent = PickerFrameInner;
		});

		local SatVibMapInner = Library:Create('Frame', {
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 18;
			Parent = SatVibMapOuter;
		});

		local SatVibMap = Library:Create('ImageLabel', {
			BorderSizePixel = 0;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 18;
			Image = 'rbxassetid://4155801252';
			Parent = SatVibMapInner;
		});

		local CursorOuter = Library:Create('ImageLabel', {
			AnchorPoint = Vector2.new(0.5, 0.5);
			Size = UDim2.new(0, 6, 0, 6);
			BackgroundTransparency = 1;
			Image = 'http://www.roblox.com/asset/?id=9619665977';
			ImageColor3 = Color3.new(0, 0, 0);
			ZIndex = 19;
			Parent = SatVibMap;
		});

		local CursorInner = Library:Create('ImageLabel', {
			Size = UDim2.new(0, CursorOuter.Size.X.Offset - 2, 0, CursorOuter.Size.Y.Offset - 2);
			Position = UDim2.new(0, 1, 0, 1);
			BackgroundTransparency = 1;
			Image = 'http://www.roblox.com/asset/?id=9619665977';
			ZIndex = 20;
			Parent = CursorOuter;
		})

		local HueSelectorOuter = Library:Create('Frame', {
			BorderColor3 = Color3.new(0, 0, 0);
			Position = UDim2.new(0, 208, 0, 25);
			Size = UDim2.new(0, 15, 0, 200);
			ZIndex = 17;
			Parent = PickerFrameInner;
		});

		local HueSelectorInner = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(1, 1, 1);
			BorderSizePixel = 0;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 18;
			Parent = HueSelectorOuter;
		});

		local HueCursor = Library:Create('Frame', { 
			BackgroundColor3 = Color3.new(1, 1, 1);
			AnchorPoint = Vector2.new(0, 0.5);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, 0, 0, 1);
			ZIndex = 18;
			Parent = HueSelectorInner;
		});

		local HueBoxOuter = Library:Create('Frame', {
			BorderColor3 = Color3.new(0, 0, 0);
			Position = UDim2.fromOffset(4, 228),
			Size = UDim2.new(0.5, -6, 0, 20),
			ZIndex = 18,
			Parent = PickerFrameInner;
		});

		local HueBoxInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 18,
			Parent = HueBoxOuter;
		});

		Library:Create('UIGradient', {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
			});
			Rotation = 90;
			Parent = HueBoxInner;
		});

		local HueBox = Library:Create('TextBox', {
			BackgroundTransparency = 1;
			Position = UDim2.new(0, 5, 0, 0);
			Size = UDim2.new(1, -5, 1, 0);
			Font = Library.Font;
			PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
			PlaceholderText = 'Hex color',
			Text = '#FFFFFF',
			TextColor3 = Library.FontColor;
			TextSize = 14;
			TextStrokeTransparency = 0;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 20,
			Parent = HueBoxInner;
		});

		Library:ApplyTextStroke(HueBox);

		local RgbBoxBase = Library:Create(HueBoxOuter:Clone(), {
			Position = UDim2.new(0.5, 2, 0, 228),
			Size = UDim2.new(0.5, -6, 0, 20),
			Parent = PickerFrameInner
		});

		local RgbBox = Library:Create(RgbBoxBase.Frame:FindFirstChild('TextBox'), {
			Text = '255, 255, 255',
			PlaceholderText = 'RGB color',
			TextColor3 = Library.FontColor
		});

		local TransparencyBoxOuter, TransparencyBoxInner, TransparencyCursor;

		if Info.Transparency then 
			TransparencyBoxOuter = Library:Create('Frame', {
				BorderColor3 = Color3.new(0, 0, 0);
				Position = UDim2.fromOffset(4, 251);
				Size = UDim2.new(1, -8, 0, 15);
				ZIndex = 19;
				Parent = PickerFrameInner;
			});

			TransparencyBoxInner = Library:Create('Frame', {
				BackgroundColor3 = ColorPicker.Value;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 1, 0);
				ZIndex = 19;
				Parent = TransparencyBoxOuter;
			});

			Library:AddToRegistry(TransparencyBoxInner, { BorderColor3 = 'OutlineColor' });

			Library:Create('ImageLabel', {
				BackgroundTransparency = 1;
				Size = UDim2.new(1, 0, 1, 0);
				Image = 'http://www.roblox.com/asset/?id=12978095818';
				ZIndex = 20;
				Parent = TransparencyBoxInner;
			});

			TransparencyCursor = Library:Create('Frame', { 
				BackgroundColor3 = Color3.new(1, 1, 1);
				AnchorPoint = Vector2.new(0.5, 0);
				BorderColor3 = Color3.new(0, 0, 0);
				Size = UDim2.new(0, 1, 1, 0);
				ZIndex = 21;
				Parent = TransparencyBoxInner;
			});
		end;

		local DisplayLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 0, 14);
			Position = UDim2.fromOffset(5, 5);
			TextXAlignment = Enum.TextXAlignment.Left;
			TextSize = 14;
			Text = ColorPicker.Title,
			TextWrapped = false;
			ZIndex = 16;
			Parent = PickerFrameInner;
		});

		local ContextMenu = {}
		do
			ContextMenu.Options = {}
			ContextMenu.Container = Library:Create('Frame', {
				BorderColor3 = Color3.new(),
				Active = true,
				ZIndex = 14,

				Visible = false,
				Parent = ScreenGui
			})

			ContextMenu.Inner = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.fromScale(1, 1);
				ZIndex = 15;
				Parent = ContextMenu.Container;
			});

			Library:Create('UIListLayout', {
				Name = 'Layout',
				FillDirection = Enum.FillDirection.Vertical;
				SortOrder = Enum.SortOrder.LayoutOrder;
				Parent = ContextMenu.Inner;
			});

			Library:Create('UIPadding', {
				Name = 'Padding',
				PaddingLeft = UDim.new(0, 4),
				Parent = ContextMenu.Inner,
			});

			local function updateMenuPosition()
				ContextMenu.Container.Position = UDim2.fromOffset(
					(DisplayFrame.AbsolutePosition.X + DisplayFrame.AbsoluteSize.X) + 4,
					DisplayFrame.AbsolutePosition.Y + 1
				)
			end

			local function updateMenuSize()
				local menuWidth = 60
				for i, label in next, ContextMenu.Inner:GetChildren() do
					if label:IsA('TextLabel') then
						menuWidth = math.max(menuWidth, label.TextBounds.X)
					end
				end

				ContextMenu.Container.Size = UDim2.fromOffset(
					menuWidth + 8,
					ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
				)
			end

			DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(updateMenuPosition)
			ContextMenu.Inner.Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(updateMenuSize)

			task.spawn(updateMenuPosition)
			task.spawn(updateMenuSize)

			Library:AddToRegistry(ContextMenu.Inner, {
				BackgroundColor3 = 'BackgroundColor';
				BorderColor3 = 'OutlineColor';
			});

			function ContextMenu:Show()
				if Library.IsMobile then
					Library.CanDrag = false;
				end;

				self.Container.Visible = true;
			end

			function ContextMenu:Hide()
				if Library.IsMobile and self.Container.Visible then
					Library.CanDrag = true;
				end;

				self.Container.Visible = false;
			end

			function ContextMenu:AddOption(Str, Callback)
				if type(Callback) ~= 'function' then
					Callback = function() end
				end

				local Button = Library:CreateLabel({
					Active = false;
					Size = UDim2.new(1, 0, 0, 15);
					TextSize = 13;
					Text = Str;
					ZIndex = 16;
					Parent = self.Inner;
					TextXAlignment = Enum.TextXAlignment.Left,
				});

				Library:OnHighlight(Button, Button, 
					{ TextColor3 = 'AccentColor' },
					{ TextColor3 = 'FontColor' }
				);

				Button.InputBegan:Connect(function(Input)
					if Input.UserInputType ~= Enum.UserInputType.MouseButton1 and Input.UserInputType ~= Enum.UserInputType.Touch then
						return
					end

					self:Hide()
					Callback()
				end)
			end

			ContextMenu:AddOption('Copy color', function()
				Library.ColorClipboard = ColorPicker.Value
				Library:Notify('Copied color!', 2)
			end)

			ContextMenu:AddOption('Paste color', function()
				if not Library.ColorClipboard then
					return Library:Notify('You have not copied a color!', 2)
				end
				ColorPicker:SetValueRGB(Library.ColorClipboard, ColorPicker.Transparency)
				Library:AttemptSave()
			end)

			local function CopyText(Text, Message)
				local Clipboard = setclipboard or toclipboard

				if not Clipboard then
					return Library:Notify('Your executor cannot copy to the clipboard', 3, nil, 'error')
				end

				local Success = pcall(Clipboard, Text)

				Elevate()

				if not Success then
					return Library:Notify('Failed to copy to the clipboard', 3, nil, 'error')
				end

				Library:Notify(Message, 2)
			end

			ContextMenu:AddOption('Copy HEX', function()
				CopyText(ColorPicker.Value:ToHex(), 'Copied hex code to clipboard!')
			end)

			ContextMenu:AddOption('Copy RGB', function()
				CopyText(table.concat({ math.round(ColorPicker.Value.R * 255), math.round(ColorPicker.Value.G * 255), math.round(ColorPicker.Value.B * 255) }, ', '), 'Copied RGB values to clipboard!')
			end)

		end

		Library:AddToRegistry(PickerFrameInner, { BackgroundColor3 = 'BackgroundColor'; BorderColor3 = 'OutlineColor'; });
		Library:AddToRegistry(Highlight, { BackgroundColor3 = 'AccentColor'; });
		Library:AddToRegistry(SatVibMapInner, { BackgroundColor3 = 'BackgroundColor'; BorderColor3 = 'OutlineColor'; });

		Library:AddToRegistry(HueBoxInner, { BackgroundColor3 = 'MainColor'; BorderColor3 = 'OutlineColor'; });
		Library:AddToRegistry(RgbBoxBase.Frame, { BackgroundColor3 = 'MainColor'; BorderColor3 = 'OutlineColor'; });
		Library:AddToRegistry(RgbBox, { TextColor3 = 'FontColor', });
		Library:AddToRegistry(HueBox, { TextColor3 = 'FontColor', });

		local SequenceTable = {};

		for Hue = 0, 1, 0.1 do
			table.insert(SequenceTable, ColorSequenceKeypoint.new(Hue, Color3.fromHSV(Hue, 1, 1)));
		end;

		local HueSelectorGradient = Library:Create('UIGradient', {
			Color = ColorSequence.new(SequenceTable);
			Rotation = 90;
			Parent = HueSelectorInner;
		});

		HueBox.FocusLost:Connect(function(enter)
			if enter then
				local success, result = pcall(Color3.fromHex, HueBox.Text)
				if success and typeof(result) == 'Color3' then
					ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(result)
					Library:AttemptSave();
				end
			end

			ColorPicker:Display()
		end)

		RgbBox.FocusLost:Connect(function(enter)
			if enter then
				local r, g, b = RgbBox.Text:match('(%d+),%s*(%d+),%s*(%d+)')
				if r and g and b then
					ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(Color3.fromRGB(
						math.clamp(tonumber(r), 0, 255),
						math.clamp(tonumber(g), 0, 255),
						math.clamp(tonumber(b), 0, 255)
					))
					Library:AttemptSave();
				end
			end

			ColorPicker:Display()
		end)

		function ColorPicker:Display()
			ColorPicker.Value = Color3.fromHSV(ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib);
			SatVibMap.BackgroundColor3 = Color3.fromHSV(ColorPicker.Hue, 1, 1);

			Library:Create(DisplayFrame, {
				BackgroundColor3 = ColorPicker.Value;
				BackgroundTransparency = ColorPicker.Transparency;
				BorderColor3 = Library:GetDarkerColor(ColorPicker.Value);
			});

			if TransparencyBoxInner then
				TransparencyBoxInner.BackgroundColor3 = ColorPicker.Value;
				TransparencyCursor.Position = UDim2.new(1 - ColorPicker.Transparency, 0, 0, 0);
			end;

			CursorOuter.Position = UDim2.new(ColorPicker.Sat, 0, 1 - ColorPicker.Vib, 0);
			HueCursor.Position = UDim2.new(0, 0, ColorPicker.Hue, 0);

			HueBox.Text = '#' .. ColorPicker.Value:ToHex()
			RgbBox.Text = table.concat({ math.round(ColorPicker.Value.R * 255), math.round(ColorPicker.Value.G * 255), math.round(ColorPicker.Value.B * 255) }, ', ')

			Library:SafeCallback(ColorPicker.Callback, ColorPicker.Value);
			Library:SafeCallback(ColorPicker.Changed, ColorPicker.Value);
		end;

		function ColorPicker:OnChanged(Func)
			local Connection = AddListener(ColorPicker, 'Changed', Func);
			Func(ColorPicker.Value);
			return Connection;
		end;

		if ParentObj.Addons then
			table.insert(ParentObj.Addons, ColorPicker)
		end

		function ColorPicker:Show()
			for Frame, Val in next, Library.OpenedFrames do
				if Frame.Name == 'Color' then
					Frame.Visible = false;
					Library.OpenedFrames[Frame] = nil;
				end;
			end;

			UpdatePickerPosition();
			PickerFrameOuter.Visible = true;
			Library.OpenedFrames[PickerFrameOuter] = true;
		end;

		function ColorPicker:Hide()
			PickerFrameOuter.Visible = false;
			Library.OpenedFrames[PickerFrameOuter] = nil;
		end;

		table.insert(Library.PopupClosers, function()
			if PickerFrameOuter.Visible then
				ColorPicker:Hide();
			end;

			if ContextMenu.Container.Visible then
				ContextMenu:Hide();
			end;
		end);

		function ColorPicker:SetValue(HSV, Transparency)
			local Color = Color3.fromHSV(HSV[1], HSV[2], HSV[3]);

			ColorPicker.Transparency = Transparency or 0;
			ColorPicker:SetHSVFromRGB(Color);
			ColorPicker:Display();
		end;

		function ColorPicker:SetValueRGB(Color, Transparency)
			ColorPicker.Transparency = Transparency or 0;
			ColorPicker:SetHSVFromRGB(Color);
			ColorPicker:Display();
		end;

		SatVibMap.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				while IsPointerHeld(Input) do
					local MinX = SatVibMap.AbsolutePosition.X;
					local MaxX = MinX + SatVibMap.AbsoluteSize.X;
					local MouseX = math.clamp((GetPointerPosition(Input)), MinX, MaxX);

					local MinY = SatVibMap.AbsolutePosition.Y;
					local MaxY = MinY + SatVibMap.AbsoluteSize.Y;
					local MouseY = math.clamp(select(2, GetPointerPosition(Input)), MinY, MaxY);

					local Sat = (MouseX - MinX) / (MaxX - MinX);
					local Vib = 1 - ((MouseY - MinY) / (MaxY - MinY));

					if Sat ~= ColorPicker.Sat or Vib ~= ColorPicker.Vib then
						ColorPicker.Sat = Sat;
						ColorPicker.Vib = Vib;
						ColorPicker:Display();
					end;

					RenderStepped:Wait();
				end;

				Library:AttemptSave();
			end;
		end);

		HueSelectorInner.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				while IsPointerHeld(Input) do
					local MinY = HueSelectorInner.AbsolutePosition.Y;
					local MaxY = MinY + HueSelectorInner.AbsoluteSize.Y;
					local MouseY = math.clamp(select(2, GetPointerPosition(Input)), MinY, MaxY);

					local Hue = ((MouseY - MinY) / (MaxY - MinY));

					if Hue ~= ColorPicker.Hue then
						ColorPicker.Hue = Hue;
						ColorPicker:Display();
					end;

					RenderStepped:Wait();
				end;

				Library:AttemptSave();
			end;
		end);

		DisplayFrame.InputBegan:Connect(function(Input)
			if Library:MouseIsOverOpenedFrame() then
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				if PickerFrameOuter.Visible then
					ColorPicker:Hide()
				else
					ContextMenu:Hide()
					ColorPicker:Show()
				end;
			elseif Input.UserInputType == Enum.UserInputType.Touch then
				local Start = Input.Position;

				task.delay(0.45, function()
					if Input.UserInputState == Enum.UserInputState.End or Input.UserInputState == Enum.UserInputState.Cancel then
						return;
					end;

					if (Input.Position - Start).Magnitude > 10 then
						return;
					end;

					Library.CancelPendingTap();
					ColorPicker:Hide();
					ContextMenu:Show();
				end);

				TrackTap(Input, DisplayFrame:FindFirstAncestorWhichIsA('ScrollingFrame'), function()
					if PickerFrameOuter.Visible then
						ColorPicker:Hide()
					else
						ContextMenu:Hide()
						ColorPicker:Show()
					end;
				end);
			elseif Input.UserInputType == Enum.UserInputType.MouseButton2 then
				ContextMenu:Show()
				ColorPicker:Hide()
			end
		end);

		if TransparencyBoxInner then
			TransparencyBoxInner.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					while IsPointerHeld(Input) do
						local MinX = TransparencyBoxInner.AbsolutePosition.X;
						local MaxX = MinX + TransparencyBoxInner.AbsoluteSize.X;
						local MouseX = math.clamp((GetPointerPosition(Input)), MinX, MaxX);

						local Transparency = 1 - ((MouseX - MinX) / (MaxX - MinX));

						if Transparency ~= ColorPicker.Transparency then
							ColorPicker.Transparency = Transparency;
							ColorPicker:Display();
						end;

						RenderStepped:Wait();
					end;

					Library:AttemptSave();
				end;
			end);
		end;

		Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				local AbsPos, AbsSize = PickerFrameOuter.AbsolutePosition, PickerFrameOuter.AbsoluteSize;
				local PointerX, PointerY = GetPointerPosition(Input);

				if PointerX < AbsPos.X or PointerX > AbsPos.X + AbsSize.X
					or PointerY < (AbsPos.Y - 20 - 1) or PointerY > AbsPos.Y + AbsSize.Y then

					ColorPicker:Hide();
				end;

				if not Library:MouseIsOverFrame(ContextMenu.Container, Input) then
					ContextMenu:Hide()
				end
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton2 and ContextMenu.Container.Visible then
				if not Library:MouseIsOverFrame(ContextMenu.Container, Input) and not Library:MouseIsOverFrame(DisplayFrame, Input) then
					ContextMenu:Hide()
				end
			end
		end))

		ColorPicker:Display();
		ColorPicker.DisplayFrame = DisplayFrame

		Options[Idx] = ColorPicker;

		return self;
	end;

	function Funcs:AddKeyPicker(Idx, Info)
		local ParentObj = self;
		local ToggleLabel = self.TextLabel;
		local Container = self.Container;

		assert(Info.Default, 'AddKeyPicker: Missing default value.');

		local KeyPicker = {
			Value = Info.Default;
			Toggled = false;
			Mode = Info.Mode or 'Toggle'; 
			Type = 'KeyPicker';
			Callback = Info.Callback or function(Value) end;
			ChangedCallback = Info.ChangedCallback or function(New) end;
			SyncToggleState = Info.SyncToggleState or false;
		};

		if KeyPicker.SyncToggleState then
			Info.Modes = { 'Toggle' }
			Info.Mode = 'Toggle'
			KeyPicker.Mode = 'Toggle'
		end

		local PickOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(0, 28, 0, 15);
			ZIndex = 6;
			Parent = ToggleLabel;
		});

		local PickInner = Library:Create('Frame', {
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 7;
			Parent = PickOuter;
		});

		Library:AddToRegistry(PickInner, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
		});

		local DisplayLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			TextSize = 13;
			Text = Info.Default;
			TextWrapped = true;
			ZIndex = 8;
			Parent = PickInner;
		});

		local ModeSelectOuter = Library:Create('Frame', {
			BorderColor3 = Color3.new(0, 0, 0);
			Position = UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1);
			Size = UDim2.new(0, 60, 0, 45 + 2);
			Active = true;
			Visible = false;
			ZIndex = 14;
			Parent = ScreenGui;
		});

		ToggleLabel:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
			ModeSelectOuter.Position = UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1);
		end);

		table.insert(Library.PopupClosers, function()
			ModeSelectOuter.Visible = false;
		end);

		local ModeSelectInner = Library:Create('Frame', {
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 15;
			Parent = ModeSelectOuter;
		});

		Library:AddToRegistry(ModeSelectInner, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
		});

		Library:Create('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = ModeSelectInner;
		});

		local ContainerLabel = Library:CreateLabel({
			TextXAlignment = Enum.TextXAlignment.Left;
			Size = UDim2.new(1, 0, 0, 18);
			TextSize = 13;
			Visible = false;
			ZIndex = 110;
			Parent = Library.KeybindContainer;
		},  true);

		local Modes = Info.Modes or { 'Always', 'Toggle', 'Hold' };
		local ModeButtons = {};

		for Idx, Mode in next, Modes do
			local ModeButton = {};

			local Label = Library:CreateLabel({
				Active = false;
				Size = UDim2.new(1, 0, 0, 15);
				TextSize = 13;
				Text = Mode;
				ZIndex = 16;
				Parent = ModeSelectInner;
			});

			function ModeButton:Select()
				for _, Button in next, ModeButtons do
					Button:Deselect();
				end;

				KeyPicker.Mode = Mode;

				Label.TextColor3 = Library.AccentColor;
				Library.RegistryMap[Label].Properties.TextColor3 = 'AccentColor';

				ModeSelectOuter.Visible = false;
			end;

			function ModeButton:Deselect()
				KeyPicker.Mode = nil;

				Label.TextColor3 = Library.FontColor;
				Library.RegistryMap[Label].Properties.TextColor3 = 'FontColor';
			end;

			Label.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					ModeButton:Select();
					Library:AttemptSave();
				end;
			end);

			if Mode == KeyPicker.Mode then
				ModeButton:Select();
			end;

			ModeButtons[Mode] = ModeButton;
		end;

		local LastText, LastState = nil, nil;

		function KeyPicker:Update()
			if Info.NoUI then
				return;
			end;

			local State = KeyPicker:GetState();
			local Text = string.format('[%s] %s (%s)', KeyPicker.Value, Info.Text, KeyPicker.Mode);

			if Text == LastText and State == LastState and ContainerLabel.Visible then
				return;
			end;

			local NeedsResize = Text ~= LastText or not ContainerLabel.Visible;
			LastText, LastState = Text, State;

			ContainerLabel.Text = Text;

			ContainerLabel.Visible = true;
			ContainerLabel.TextColor3 = State and Library.AccentColor or Library.FontColor;

			Library.RegistryMap[ContainerLabel].Properties.TextColor3 = State and 'AccentColor' or 'FontColor';

			if NeedsResize then
				Library:ResizeKeybindFrame();
			end;
		end;

		function KeyPicker:GetState()
			if KeyPicker.Mode == 'Always' then
				return true;
			elseif KeyPicker.Mode == 'Hold' then
				if KeyPicker.Value == 'None' then
					return false;
				end

				local Key = KeyPicker.Value;

				if Key == 'MB1' or Key == 'MB2' then
					return Key == 'MB1' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
						or Key == 'MB2' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2);
				else
					local Success, Code = pcall(function()
						return Enum.KeyCode[Key];
					end);

					return Success and InputService:IsKeyDown(Code) or false;
				end;
			else
				return KeyPicker.Toggled;
			end;
		end;

		function KeyPicker:SetValue(Data)
			local Key, Mode = Data[1], Data[2];
			if type(Key) ~= 'string' then
				Key = KeyPicker.Value;
			end;
			DisplayLabel.Text = tostring(Key);
			KeyPicker.Value = Key;
			if ModeButtons[Mode] then ModeButtons[Mode]:Select(); end
			KeyPicker:Update();
		end;

		function KeyPicker:OnClick(Callback)
			return AddListener(KeyPicker, 'Clicked', Callback)
		end

		function KeyPicker:OnChanged(Callback)
			local Connection = AddListener(KeyPicker, 'Changed', Callback)
			Callback(KeyPicker.Value)
			return Connection
		end

		if ParentObj.Addons then
			table.insert(ParentObj.Addons, KeyPicker)
		end

		function KeyPicker:DoClick()
			if ParentObj.Type == 'Toggle' and KeyPicker.SyncToggleState then
				ParentObj:Click();
				KeyPicker.Toggled = ParentObj.Value;
			end

			Library:SafeCallback(KeyPicker.Callback, KeyPicker.Toggled)
			Library:SafeCallback(KeyPicker.Clicked, KeyPicker.Toggled)
		end

		local Picking = false;

		PickOuter.InputBegan:Connect(function(Input)
			if Picking then
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				Picking = true;
				KeyPicker.Picking = true;

				DisplayLabel.Text = '';

				local Break;
				local Text = '';

				task.spawn(function()
					while (not Break and not Library.Unloaded) do
						if Text == '...' then
							Text = '';
						end;

						Text = Text .. '.';
						DisplayLabel.Text = Text;

						task.wait(0.4);
					end;
				end);

				task.wait(0.2);

				local Event;
				Event = Library:Connect(InputService.InputBegan, function(Input)
					local Key;

					if Input.UserInputType == Enum.UserInputType.Keyboard then
						Key = Input.KeyCode.Name;
					elseif Input.UserInputType == Enum.UserInputType.MouseButton1 then
						Key = 'MB1';
					elseif Input.UserInputType == Enum.UserInputType.MouseButton2 then
						Key = 'MB2';
					end;

					if not Key then
						return;
					end;

					Break = true;

					task.defer(function()
						Picking = false;
						KeyPicker.Picking = false;
					end);

					DisplayLabel.Text = Key;
					KeyPicker.Value = Key;

					local Picked = Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode or Input.UserInputType;

					Library:SafeCallback(KeyPicker.ChangedCallback, Picked)
					Library:SafeCallback(KeyPicker.Changed, Picked)

					Library:AttemptSave();

					Event:Disconnect();
				end);
			elseif Input.UserInputType == Enum.UserInputType.MouseButton2 and not Library:MouseIsOverOpenedFrame() then
				ModeSelectOuter.Visible = true;
			end;
		end);

		Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
			if KeyPicker.Value == "Unknown" then return end

			if (not Picking) and (not InputService:GetFocusedTextBox()) then
				if KeyPicker.Mode == 'Toggle' then
					local Key = KeyPicker.Value;

					if Key == 'MB1' or Key == 'MB2' then
						if Key == 'MB1' and Input.UserInputType == Enum.UserInputType.MouseButton1
						or Key == 'MB2' and Input.UserInputType == Enum.UserInputType.MouseButton2 then
							KeyPicker.Toggled = not KeyPicker.Toggled
							KeyPicker:DoClick()
						end;
					elseif Input.UserInputType == Enum.UserInputType.Keyboard then
						if Input.KeyCode.Name == Key then
							KeyPicker.Toggled = not KeyPicker.Toggled;
							KeyPicker:DoClick()
						end;
					end;
				end;

				KeyPicker:Update();
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				local AbsPos, AbsSize = ModeSelectOuter.AbsolutePosition, ModeSelectOuter.AbsoluteSize;

				if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
					or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then

					ModeSelectOuter.Visible = false;
				end;
			end;
		end))

		Library:GiveSignal(InputService.InputEnded:Connect(function(Input)
			if (not Picking) then
				KeyPicker:Update();
			end;
		end))

		KeyPicker:Update();
		KeyPicker.DisplayFrame = PickOuter

		Options[Idx] = KeyPicker;

		return self;
	end;

	BaseAddons.__index = Funcs;
	BaseAddons.__namecall = function(Table, Key, ...)
		return Funcs[Key](...);
	end;
end;

local PICKER_ROW_HEIGHT = 34;

local MobilePicker = {
	Owner = nil;
	OnClose = nil;
	SearchText = '';
	Rows = {};
};

function MobilePicker:Build()
	if self.Window then
		return;
	end;

	local Overlay = Library:Create('TextButton', {
		AutoButtonColor = false;
		BackgroundColor3 = Color3.new(0, 0, 0);
		BackgroundTransparency = 0.45;
		BorderSizePixel = 0;
		Position = UDim2.fromOffset(0, -100);
		Size = UDim2.new(1, 0, 1, 100);
		Text = '';
		Visible = false;
		ZIndex = 400;
		Parent = ScreenGui;
	});

	local Window = Library:Create('Frame', {
		Active = true;
		AnchorPoint = Vector2.new(0.5, 0.5);
		BackgroundColor3 = Color3.new(0, 0, 0);
		BorderSizePixel = 0;
		Position = UDim2.fromScale(0.5, 0.5);
		Size = UDim2.fromOffset(320, 360);
		Visible = false;
		ZIndex = 401;
		Parent = ScreenGui;
	});

	local Inner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.AccentColor;
		BorderMode = Enum.BorderMode.Inset;
		Position = UDim2.fromOffset(1, 1);
		Size = UDim2.new(1, -2, 1, -2);
		ZIndex = 402;
		Parent = Window;
	});

	Library:AddToRegistry(Inner, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'AccentColor';
	});

	local Title = Library:CreateLabel({
		Position = UDim2.fromOffset(8, 0);
		Size = UDim2.new(1, -48, 0, 30);
		Text = '';
		TextSize = 15;
		TextTruncate = Enum.TextTruncate.AtEnd;
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 403;
		Parent = Inner;
	});

	local CloseButton = Library:Create('TextButton', {
		AnchorPoint = Vector2.new(1, 0);
		AutoButtonColor = false;
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Font = Library.Font;
		Position = UDim2.new(1, -6, 0, 3);
		Size = UDim2.fromOffset(28, 24);
		Text = 'X';
		TextColor3 = Library.FontColor;
		TextSize = 15;
		ZIndex = 404;
		Parent = Inner;
	});

	Library:ApplyTextStroke(CloseButton);
	Library:AddToRegistry(CloseButton, {
		BackgroundColor3 = 'BackgroundColor';
		BorderColor3 = 'OutlineColor';
		TextColor3 = 'FontColor';
	});

	local SearchOuter = Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Position = UDim2.fromOffset(8, 32);
		Size = UDim2.new(1, -16, 0, 26);
		ZIndex = 403;
		Parent = Inner;
	});

	Library:AddToRegistry(SearchOuter, {
		BackgroundColor3 = 'BackgroundColor';
		BorderColor3 = 'OutlineColor';
	});

	local SearchBox = Library:Create('TextBox', {
		BackgroundTransparency = 1;
		ClearTextOnFocus = false;
		Font = Library.Font;
		PlaceholderColor3 = Color3.fromRGB(150, 150, 150);
		PlaceholderText = 'Search...';
		Position = UDim2.fromOffset(6, 0);
		Size = UDim2.new(1, -12, 1, 0);
		Text = '';
		TextColor3 = Library.FontColor;
		TextSize = 14;
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 404;
		Parent = SearchOuter;
	});

	Library:ApplyTextStroke(SearchBox);
	Library:AddToRegistry(SearchBox, {
		TextColor3 = 'FontColor';
	});

	local ListOuter = Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Position = UDim2.fromOffset(8, 64);
		Size = UDim2.new(1, -16, 1, -72);
		ZIndex = 403;
		Parent = Inner;
	});

	Library:AddToRegistry(ListOuter, {
		BackgroundColor3 = 'BackgroundColor';
		BorderColor3 = 'OutlineColor';
	});

	local Scroller = Library:Create('ScrollingFrame', {
		BackgroundTransparency = 1;
		BorderSizePixel = 0;
		CanvasSize = UDim2.new(0, 0, 0, 0);
		ScrollingDirection = Enum.ScrollingDirection.Y;
		Size = UDim2.new(1, 0, 1, 0);
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar;
		TopImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
		BottomImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
		ScrollBarThickness = 12;
		ScrollBarImageColor3 = Library.AccentColor;
		ZIndex = 404;
		Parent = ListOuter;
	});

	Library:AddToRegistry(Scroller, {
		ScrollBarImageColor3 = 'AccentColor';
	});

	Library:Create('UIListLayout', {
		FillDirection = Enum.FillDirection.Vertical;
		SortOrder = Enum.SortOrder.LayoutOrder;
		Parent = Scroller;
	});

	local Empty = Library:CreateLabel({
		Size = UDim2.new(1, 0, 0, 30);
		Text = 'No results';
		TextSize = 14;
		Visible = false;
		ZIndex = 405;
		Parent = ListOuter;
	});

	local DoneButton = Library:Create('TextButton', {
		AnchorPoint = Vector2.new(0, 1);
		AutoButtonColor = false;
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.AccentColor;
		Font = Library.Font;
		Position = UDim2.new(0, 8, 1, -8);
		Size = UDim2.new(1, -16, 0, 30);
		Text = 'Done';
		TextColor3 = Library.FontColor;
		TextSize = 15;
		Visible = false;
		ZIndex = 404;
		Parent = Inner;
	});

	Library:ApplyTextStroke(DoneButton);
	Library:AddToRegistry(DoneButton, {
		BackgroundColor3 = 'BackgroundColor';
		BorderColor3 = 'AccentColor';
		TextColor3 = 'FontColor';
	});

	local function CreateActionButton(Text, Index)
		local Button = Library:Create('TextButton', {
			AnchorPoint = Vector2.new(0, 1);
			AutoButtonColor = false;
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			Font = Library.Font;
			Position = UDim2.new(Index / 3, 8 + Index * (8 - 32 / 3), 1, -8);
			Size = UDim2.new(1 / 3, -32 / 3, 0, 30);
			Text = Text;
			TextColor3 = Library.FontColor;
			TextSize = 15;
			Visible = false;
			ZIndex = 404;
			Parent = Inner;
		});

		Library:ApplyTextStroke(Button);
		Library:AddToRegistry(Button, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
			TextColor3 = 'FontColor';
		});

		return Button;
	end;

	local AllButton = CreateActionButton('All', 0);
	local ClearButton = CreateActionButton('Clear', 1);

	self.Overlay = Overlay;
	self.Window = Window;
	self.Title = Title;
	self.SearchBox = SearchBox;
	self.ListOuter = ListOuter;
	self.Scroller = Scroller;
	self.Empty = Empty;
	self.DoneButton = DoneButton;
	self.AllButton = AllButton;
	self.ClearButton = ClearButton;

	local function IsOutsideWindow(Position)
		local WindowPosition, WindowSize = Window.AbsolutePosition, Window.AbsoluteSize;

		return Position.X < WindowPosition.X or Position.X > WindowPosition.X + WindowSize.X
			or Position.Y < WindowPosition.Y or Position.Y > WindowPosition.Y + WindowSize.Y;
	end;

	Overlay.InputBegan:Connect(function(Input)
		if not IsOutsideWindow(Input.Position) then
			return;
		end;

		if Input.UserInputType == Enum.UserInputType.Touch then
			TrackTap(Input, nil, function()
				MobilePicker:Close();
			end);
		elseif Input.UserInputType == Enum.UserInputType.MouseButton1 then
			MobilePicker:Close();
		end;
	end);

	CloseButton.MouseButton1Click:Connect(function()
		MobilePicker:Close();
	end);

	DoneButton.MouseButton1Click:Connect(function()
		MobilePicker:Close();
	end);

	local function ConfirmOnSecondPress(Button, Text, Bool)
		local Armed = 0;

		local function Reset()
			Armed = 0;
			Button.Text = Text;
			Button.TextColor3 = Library.FontColor;
			Library.RegistryMap[Button].Properties.TextColor3 = 'FontColor';
		end;

		Button.MouseButton1Click:Connect(function()
			if os.clock() - Armed < 1 then
				Reset();
				MobilePicker:SetShown(Bool);
				return;
			end;

			local Stamp = os.clock();
			Armed = Stamp;
			Button.Text = 'Sure?';
			Button.TextColor3 = Library.AccentColor;
			Library.RegistryMap[Button].Properties.TextColor3 = 'AccentColor';

			task.delay(1, function()
				if Armed == Stamp then
					Reset();
				end;
			end);
		end);
	end;

	ConfirmOnSecondPress(AllButton, 'All', true);
	ConfirmOnSecondPress(ClearButton, 'Clear', false);

	SearchBox:GetPropertyChangedSignal('Text'):Connect(function()
		if not MobilePicker.Owner or SearchBox.Text == MobilePicker.SearchText then
			return;
		end;

		MobilePicker.SearchText = SearchBox.Text;
		MobilePicker:Refresh();
		Scroller.CanvasPosition = Vector2.zero;
	end);

	ScreenGui:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
		if MobilePicker.Owner then
			MobilePicker:Layout();
		end;
	end);
end;

function MobilePicker:Layout()
	local Screen = ScreenGui.AbsoluteSize;
	local Width = math.clamp(Screen.X - 40, 220, 360);
	local Height = math.clamp(Screen.Y - 40, 200, 440);

	self.Window.Size = UDim2.fromOffset(Width, Height);
	self.ListOuter.Size = UDim2.new(1, -16, 1, -(64 + (self.DoneButton.Visible and 46 or 8)));

	local Multi = self.Owner ~= nil and self.Owner.Multi == true;

	self.AllButton.Visible = Multi;
	self.ClearButton.Visible = Multi;

	if Multi then
		self.DoneButton.Position = UDim2.new(2 / 3, 8 + 2 * (8 - 32 / 3), 1, -8);
		self.DoneButton.Size = UDim2.new(1 / 3, -32 / 3, 0, 30);
	else
		self.DoneButton.Position = UDim2.new(0, 8, 1, -8);
		self.DoneButton.Size = UDim2.new(1, -16, 0, 30);
	end;
end;

function MobilePicker:SetShown(Bool)
	local Owner = self.Owner;

	if not Owner or not Owner.Multi or not self.ShownValues then
		return;
	end;

	Owner:SetMany(self.ShownValues, Bool);

	if self.Owner == Owner then
		self:UpdateRows();
	end;
end;

function MobilePicker:ClearRows()
	for _, Row in next, self.Rows do
		Row.Frame:Destroy();
	end;

	table.clear(self.Rows);
end;

function MobilePicker:UpdateRows()
	local Owner = self.Owner;

	for _, Row in next, self.Rows do
		local Selected = Owner ~= nil and Owner:IsValueSelected(Row.Value);

		Row.Label.TextColor3 = Selected and Library.AccentColor or Library.FontColor;
		Row.Frame.BorderColor3 = Selected and Library.AccentColor or Library.OutlineColor;

		Library.RegistryMap[Row.Label].Properties.TextColor3 = Selected and 'AccentColor' or 'FontColor';
		Library.RegistryMap[Row.Frame].Properties.BorderColor3 = Selected and 'AccentColor' or 'OutlineColor';
	end;
end;

function MobilePicker:Refresh()
	local Owner = self.Owner;

	if not Owner then
		return;
	end;

	self:ClearRows();

	local Values = self.SearchText ~= '' and Library:FuzzyFilter(self.SearchText, Owner.Values) or Owner.Values;
	local Count = 0;

	self.ShownValues = Values;

	for _, Value in next, Values do
		Count = Count + 1;

		local Frame = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			LayoutOrder = Count;
			Size = UDim2.new(1, 0, 0, PICKER_ROW_HEIGHT);
			ZIndex = 405;
			Parent = self.Scroller;
		});

		Library:AddToRegistry(Frame, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Label = Library:CreateLabel({
			Position = UDim2.fromOffset(10, 0);
			Size = UDim2.new(1, -14, 1, 0);
			Text = tostring(Value);
			TextSize = 15;
			TextTruncate = Enum.TextTruncate.AtEnd;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 406;
			Parent = Frame;
		});

		Frame.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.Touch then
				TrackTap(Input, MobilePicker.Scroller, function()
					MobilePicker:Choose(Value);
				end);
			elseif Input.UserInputType == Enum.UserInputType.MouseButton1 then
				MobilePicker:Choose(Value);
			end;
		end);

		table.insert(self.Rows, { Frame = Frame; Label = Label; Value = Value });
	end;

	self.Scroller.CanvasSize = UDim2.fromOffset(0, Count * PICKER_ROW_HEIGHT);
	self.Empty.Visible = Count == 0;
	self:UpdateRows();
end;

function MobilePicker:ScrollToSelected()
	local Owner = self.Owner;

	if not Owner then
		return;
	end;

	for Index, Row in next, self.Rows do
		if Owner:IsValueSelected(Row.Value) then
			local Y = (Index - 1) * PICKER_ROW_HEIGHT - (self.Scroller.AbsoluteSize.Y - PICKER_ROW_HEIGHT) / 2;
			self.Scroller.CanvasPosition = Vector2.new(0, math.max(0, Y));
			return;
		end;
	end;
end;

function MobilePicker:Choose(Value)
	local Owner = self.Owner;

	if not Owner then
		return;
	end;

	Owner:SelectValue(Value);

	if self.Owner == Owner then
		self:UpdateRows();
	end;
end;

function MobilePicker:Open(Owner, TitleText, OnClose)
	self:Build();

	if self.Owner and self.Owner ~= Owner then
		self:Close();
	end;

	self.Owner = Owner;
	self.OnClose = OnClose;
	self.SearchText = '';
	self.SearchBox.Text = '';
	self.Title.Text = TitleText;
	self.DoneButton.Visible = true;

	self:Layout();

	self.Overlay.Visible = true;
	self.Window.Visible = true;
	Library.OpenedFrames[self.Window] = true;
	Library.PickerOpen = true;
	Library.CanDrag = false;

	self:Refresh();
	self.Scroller.CanvasPosition = Vector2.zero;

	task.defer(function()
		MobilePicker:ScrollToSelected();
	end);
end;

function MobilePicker:Close()
	if not self.Owner then
		return;
	end;

	local OnClose = self.OnClose;

	self.Owner = nil;
	self.OnClose = nil;

	if self.SearchBox:IsFocused() then
		self.SearchBox:ReleaseFocus();
	end;

	self.Overlay.Visible = false;
	self.Window.Visible = false;
	Library.OpenedFrames[self.Window] = nil;
	Library.PickerOpen = false;
	Library.CanDrag = true;

	self:ClearRows();

	if OnClose then
		OnClose();
	end;
end;

local ConfirmBox = nil;

function Library:Confirm(Info, OnYes, OnNo)
	if Library.Unloaded or (ConfirmBox and ConfirmBox.Open) then
		return false;
	end;

	Elevate();

	if type(Info) ~= 'table' then
		Info = { Text = Info };
	end;

	if not ConfirmBox then
		local Overlay = Library:Create('TextButton', {
			AutoButtonColor = false;
			BackgroundColor3 = Color3.new(0, 0, 0);
			BackgroundTransparency = 0.45;
			BorderSizePixel = 0;
			Position = UDim2.fromOffset(0, -100);
			Size = UDim2.new(1, 0, 1, 100);
			Text = '';
			Visible = false;
			ZIndex = 410;
			Parent = ScreenGui;
		});

		local Window = Library:Create('Frame', {
			Active = true;
			AnchorPoint = Vector2.new(0.5, 0.5);
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderSizePixel = 0;
			Position = UDim2.fromScale(0.5, 0.5);
			Size = UDim2.fromOffset(340, 120);
			Visible = false;
			ZIndex = 411;
			Parent = ScreenGui;
		});

		local Inner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Position = UDim2.fromOffset(1, 1);
			Size = UDim2.new(1, -2, 1, -2);
			ZIndex = 412;
			Parent = Window;
		});

		Library:AddToRegistry(Inner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Line = Library:Create('Frame', {
			BackgroundColor3 = Library.RiskColor;
			BorderSizePixel = 0;
			Size = UDim2.new(1, 0, 0, 2);
			ZIndex = 413;
			Parent = Inner;
		});

		Library:AddToRegistry(Line, {
			BackgroundColor3 = 'RiskColor';
		});

		local Title = Library:CreateLabel({
			Position = UDim2.fromOffset(10, 8);
			Size = UDim2.new(1, -20, 0, 18);
			Text = '';
			TextColor3 = Library.RiskColor;
			TextSize = 15;
			TextTruncate = Enum.TextTruncate.AtEnd;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 413;
			Parent = Inner;
		});

		Library:RemoveFromRegistry(Title);
		Library:AddToRegistry(Title, {
			TextColor3 = 'RiskColor';
		});

		local Body = Library:CreateLabel({
			Position = UDim2.fromOffset(10, 30);
			Size = UDim2.new(1, -20, 0, 16);
			Text = '';
			TextSize = 14;
			TextWrapped = true;
			TextXAlignment = Enum.TextXAlignment.Left;
			TextYAlignment = Enum.TextYAlignment.Top;
			ZIndex = 413;
			Parent = Inner;
		});

		local ButtonHeight = Library.IsMobile and 38 or 26;

		local NoButton = Library:Create('TextButton', {
			AnchorPoint = Vector2.new(0, 1);
			AutoButtonColor = false;
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			Font = Library.Font;
			Position = UDim2.new(0, 10, 1, -10);
			Size = UDim2.new(0.5, -14, 0, ButtonHeight);
			Text = 'Cancel';
			TextColor3 = Library.FontColor;
			TextSize = 14;
			ZIndex = 413;
			Parent = Inner;
		});

		Library:ApplyTextStroke(NoButton);
		Library:AddToRegistry(NoButton, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
			TextColor3 = 'FontColor';
		});

		local YesButton = Library:Create('TextButton', {
			AnchorPoint = Vector2.new(1, 1);
			AutoButtonColor = false;
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.RiskColor;
			Font = Library.Font;
			Position = UDim2.new(1, -10, 1, -10);
			Size = UDim2.new(0.5, -14, 0, ButtonHeight);
			Text = '';
			TextColor3 = Library.RiskColor;
			TextSize = 14;
			ZIndex = 413;
			Parent = Inner;
		});

		Library:ApplyTextStroke(YesButton);
		Library:AddToRegistry(YesButton, {
			BackgroundColor3 = 'BackgroundColor';
		});

		ConfirmBox = {
			Overlay = Overlay;
			Window = Window;
			Title = Title;
			Body = Body;
			YesButton = YesButton;
			ButtonHeight = ButtonHeight;
			Stamp = 0;
		};

		function ConfirmBox.Close(Accepted)
			if not ConfirmBox.Open then
				return;
			end;

			local Func = Accepted and ConfirmBox.OnYes or ConfirmBox.OnNo;

			ConfirmBox.Open = false;
			ConfirmBox.OnYes = nil;
			ConfirmBox.OnNo = nil;

			Elevate();

			Overlay.Visible = false;
			Window.Visible = false;
			Library.OpenedFrames[Window] = nil;
			Library.PickerOpen = false;
			Library.CanDrag = true;

			if Func then
				Library:SafeCallback(Func);
			end;
		end;

		NoButton.MouseButton1Click:Connect(function()
			ConfirmBox.Close(false);
		end);

		YesButton.MouseButton1Click:Connect(function()
			if ConfirmBox.Ready then
				ConfirmBox.Close(true);
			end;
		end);

		table.insert(Library.PopupClosers, function()
			ConfirmBox.Close(false);
		end);
	end;

	local Box = ConfirmBox;
	local Text = tostring(Info.Text or '');
	local Width = math.min(340, ScreenGui.AbsoluteSize.X - 24);
	local _, TextHeight = Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(Width - 22, 1000));

	if Text == '' then
		TextHeight = 0;
	end;

	Box.Title.Text = tostring(Info.Title or 'Are you sure?');
	Box.Body.Text = Text;
	Box.Body.Size = UDim2.new(1, -20, 0, TextHeight);
	Box.YesButton.Text = tostring(Info.Button or 'Confirm');
	Box.YesButton.TextColor3 = Library.DisabledColor;
	Box.YesButton.BorderColor3 = Library.OutlineColor;
	Box.Window.Size = UDim2.fromOffset(Width, 32 + TextHeight + (TextHeight > 0 and 12 or 4) + Box.ButtonHeight + 12);

	Box.OnYes = OnYes;
	Box.OnNo = OnNo;
	Box.Open = true;
	Box.Ready = false;
	Box.Stamp = Box.Stamp + 1;

	Library:HideToolTip();

	Box.Overlay.Visible = true;
	Box.Window.Visible = true;
	Library.OpenedFrames[Box.Window] = true;
	Library.PickerOpen = true;
	Library.CanDrag = false;

	local Stamp = Box.Stamp;

	task.delay(tonumber(Info.Delay) or 1, function()
		if Box.Open and Box.Stamp == Stamp and not Library.Unloaded then
			Elevate();

			Box.Ready = true;
			Box.YesButton.TextColor3 = Library.RiskColor;
			Box.YesButton.BorderColor3 = Library.RiskColor;
		end;
	end);

	return true;
end;

local NumberSuffixes = {
	{ 'k', 1e3 };
	{ 'm', 1e6 };
	{ 'b', 1e9 };
	{ 't', 1e12 };
	{ 'qa', 1e15 };
	{ 'qi', 1e18 };
};

local NumberMultipliers = { q = 1e15 };

for _, Item in ipairs(NumberSuffixes) do
	NumberMultipliers[Item[1]] = Item[2];
end;

function Library:ParseNumber(Text)
	if type(Text) == 'number' then
		return Text;
	end;

	if type(Text) ~= 'string' then
		return nil;
	end;

	local Clean = (Text:lower():gsub('[%s,_$]', ''));
	local Number, Suffix = Clean:match('^(%-?%d*%.?%d+)(%a*)$');

	if not Number then
		return nil;
	end;

	local Multiplier = Suffix == '' and 1 or NumberMultipliers[Suffix];

	if not Multiplier then
		return nil;
	end;

	return tonumber(Number) * Multiplier;
end;

local function TrimNumber(Number, Decimals)
	local Text = string.format('%.' .. Decimals .. 'f', Number);

	if Decimals > 0 then
		Text = (Text:gsub('0+$', ''):gsub('%.$', ''));
	end;

	return Text;
end;

function Library:FormatNumber(Number, Decimals)
	Number = tonumber(Number);

	if not Number then
		return '';
	end;

	Decimals = math.clamp(math.floor(tonumber(Decimals) or 2), 0, 6);

	local Index = 0;

	for Position, Item in ipairs(NumberSuffixes) do
		if math.abs(Number) >= Item[2] then
			Index = Position;
		end;
	end;

	if Index == 0 then
		return TrimNumber(Number, Decimals);
	end;

	local Text = TrimNumber(Number / NumberSuffixes[Index][2], Decimals);

	if math.abs(tonumber(Text)) >= 1000 and NumberSuffixes[Index + 1] then
		Index = Index + 1;
		Text = TrimNumber(Number / NumberSuffixes[Index][2], Decimals);
	end;

	return Text .. NumberSuffixes[Index][1];
end;

local function PlainNumber(Number)
	if Number == math.floor(Number) and math.abs(Number) < 1e15 then
		return string.format('%d', Number);
	end;

	return string.format('%.14g', Number);
end;

local function DisplayNumber(Number)
	local Short = Library:FormatNumber(Number);

	if Library:ParseNumber(Short) == Number then
		return Short;
	end;

	local Plain = PlainNumber(Number);

	if Plain:match('^%-?%d+$') then
		local Sign, Digits = Plain:match('^(%-?)(%d+)$');
		Digits = Digits:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '');
		return Sign .. Digits;
	end;

	return Plain;
end;

local LiveLabels = {};
local LiveLoopStarted = false;

local function IsShown(Object)
	local Node = Object;

	while Node and Node ~= ScreenGui do
		if not Node.Visible then
			return false;
		end;

		Node = Node.Parent;
	end;

	return Node == ScreenGui;
end;

local function StartLiveLoop()
	if LiveLoopStarted then
		return;
	end;

	LiveLoopStarted = true;

	Library:Loop(0.25, function()
		local Now = os.clock();

		for _, Label in ipairs(table.clone(LiveLabels)) do
			Elevate();

			if Now >= Label.LiveNext and IsShown(Label.TextLabel) then
				Label.LiveNext = Now + Label.LiveInterval;
				Label:Refresh();
			end;
		end;
	end);
end;

local SearchEntries = {};

local function RegisterSearch(Container, Text, Target)
	if Text == nil or not Target then
		return;
	end;

	table.insert(SearchEntries, { Container = Container; Text = Text; Target = Target });
end;

local MonthNames = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' };

local function FormatStamp(Stamp, Full)
	local Success, Date = pcall(os.date, '*t', Stamp);

	if not Success or type(Date) ~= 'table' then
		return '?';
	end;

	local Hour = Date.hour % 12;

	if Hour == 0 then
		Hour = 12;
	end;

	local Clock = string.format('%d:%02d %s', Hour, Date.min, Date.hour >= 12 and 'PM' or 'AM');
	local Today = os.date('*t');

	if not Full and Date.year == Today.year and Date.yday == Today.yday then
		return Clock;
	end;

	return string.format('%s %d, %s', MonthNames[Date.month] or '?', Date.day, Clock);
end;

local function EnsureFolder(Path)
	local Folder = Path:match('^(.*)/[^/]*$');

	if not Folder or not (isfolder and makefolder) then
		return;
	end;

	local Built = nil;

	for Part in Folder:gmatch('[^/]+') do
		Built = Built and Built .. '/' .. Part or Part;

		if not isfolder(Built) then
			pcall(makefolder, Built);
		end;
	end;
end;

local function CreateRepeater(Anchor, Nudge, Blocked)
	local Version = 0;
	local Repeater = {};

	local function Press(Direction)
		if Nudge(Direction) then
			Library:AttemptSave();
		end;
	end;

	local function Hold(Input, Direction)
		Version = Version + 1;

		local Mine = Version;
		local Start = Input.Position;
		local Scroller = Anchor:FindFirstAncestorWhichIsA('ScrollingFrame');
		local Canvas = Scroller and Scroller.CanvasPosition;

		task.wait(0.4);

		if Mine ~= Version or Library.Unloaded or not IsPointerHeld(Input) then
			return;
		end;

		if Input.UserInputType == Enum.UserInputType.Touch then
			if (Input.Position - Start).Magnitude > 10 or (Scroller and (Scroller.CanvasPosition - Canvas).Magnitude > 2) then
				return;
			end;

			Library.CancelPendingTap();
		end;

		Elevate();

		if Scroller then
			Scroller.ScrollingEnabled = false;
		end;

		local Delay = 0.12;
		local Changed = false;

		while Mine == Version and not Library.Unloaded and IsPointerHeld(Input) do
			if not Nudge(Direction) then
				break;
			end;

			Changed = true;
			task.wait(Delay);
			Delay = math.max(Delay * 0.92, 0.03);
		end;

		Elevate();

		if Scroller then
			Scroller.ScrollingEnabled = true;
		end;

		if Changed then
			Library:AttemptSave();
		end;
	end;

	function Repeater.Bind(Outer, Direction)
		Outer.InputBegan:Connect(function(Input)
			if Blocked and Blocked() then
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				Press(Direction);
				Hold(Input, Direction);
			elseif Input.UserInputType == Enum.UserInputType.Touch and not Library:MouseIsOverOpenedFrame(Input) then
				TrackTap(Input, Outer:FindFirstAncestorWhichIsA('ScrollingFrame'), function()
					Version = Version + 1;
					Press(Direction);
				end);

				Hold(Input, Direction);
			end;
		end);

		Outer.InputEnded:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				Version = Version + 1;
			end;
		end);
	end;

	return Repeater;
end;

local DropHistories = {};
local WrappedLabels = {};

local function ResolveKindColor(Kind)
	if typeof(Kind) == 'Color3' then
		return Kind, false;
	end;

	if type(Kind) ~= 'string' or Kind == '' then
		return nil;
	end;

	if Kind:sub(1, 1) == '#' then
		local Success, Color = pcall(Color3.fromHex, Kind);

		return Success and typeof(Color) == 'Color3' and Color or nil, false;
	end;

	if Kind:lower() == 'accent' then
		return Library.AccentColor, true;
	end;

	return type(Library.NotifyColors) == 'table' and Library.NotifyColors[Kind:lower()] or nil, false;
end;

local BaseGroupbox = {};

do
	local Funcs = {};

	function Funcs:AddBlank(Size)
		local Groupbox = self;
		local Container = Groupbox.Container;

		Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, 0, 0, Size);
			ZIndex = 1;
			Parent = Container;
		});
	end;

	function Funcs:AddLiveLabel(Source, Interval, DoesWrap)
		return self:AddLabel(Source, DoesWrap, Interval);
	end;

	function Funcs:AddLabel(Text, DoesWrap, Interval)
		local Label = {};
		local LiveSource = nil;

		if type(Text) == 'function' then
			LiveSource = Text;

			local Success, Result = pcall(LiveSource);

			Elevate();
			Text = Success and Result ~= nil and tostring(Result) or '';
		end;

		local Groupbox = self;
		local Container = Groupbox.Container;

		local TextLabel = Library:CreateLabel({
			Size = UDim2.new(1, -4, 0, 15);
			TextSize = 14;
			Text = Text;
			TextWrapped = DoesWrap or false,
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 5;
			Parent = Container;
		});

		if DoesWrap then
			local Y = select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
			TextLabel.Size = UDim2.new(1, -4, 0, Y)
		else
			Library:Create('UIListLayout', {
				Padding = UDim.new(0, 4);
				FillDirection = Enum.FillDirection.Horizontal;
				HorizontalAlignment = Enum.HorizontalAlignment.Right;
				SortOrder = Enum.SortOrder.LayoutOrder;
				Parent = TextLabel;
			});
		end

		Label.TextLabel = TextLabel;
		Label.Container = Container;

		if not DoesWrap then
			RegisterSearch(Groupbox, function()
				return TextLabel.Text;
			end, TextLabel);
		end;

		function Label:SetText(Text)
			Elevate();

			local Width = TextLabel.AbsoluteSize.X;

			if tostring(TextLabel.Text) == tostring(Text) and (not DoesWrap or Label.WrapWidth == Width) then
				return;
			end;

			Label.WrapWidth = Width;
			TextLabel.Text = Text

			if DoesWrap then
				local Y = select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
				TextLabel.Size = UDim2.new(1, -4, 0, Y)
			end

			Groupbox:Resize();
		end

		if (not DoesWrap) then
			setmetatable(Label, BaseAddons);
		else
			table.insert(WrappedLabels, Label);

			TextLabel:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
				if TextLabel.AbsoluteSize.X > 0 and TextLabel.AbsoluteSize.X ~= Label.WrapWidth then
					Label:SetText(TextLabel.Text);
				end;
			end);
		end

		Groupbox:AddBlank(5);
		Groupbox:Resize();

		function Label:Refresh()
			local Source = Label.LiveSource;

			if type(Source) ~= 'function' then
				return;
			end;

			local Success, Result = pcall(Source);

			Elevate();

			if not Success then
				if not Label.LiveFailed then
					Label.LiveFailed = true;
					Library:LogError(Result);
				end;

				return;
			end;

			if Result ~= nil then
				Label:SetText(tostring(Result));
			end;
		end;

		function Label:SetLive(Source, NewInterval)
			local Index = table.find(LiveLabels, Label);

			if type(Source) ~= 'function' then
				Label.LiveSource = nil;

				if Index then
					table.remove(LiveLabels, Index);
				end;

				return Label;
			end;

			Label.LiveSource = Source;
			Label.LiveFailed = false;
			Label.LiveInterval = math.max(tonumber(NewInterval) or 1, 0.1);
			Label.LiveNext = 0;

			if not Index then
				table.insert(LiveLabels, Label);
			end;

			StartLiveLoop();

			return Label;
		end;

		if LiveSource then
			Label:SetLive(LiveSource, Interval);
		end;

		return Label;
	end;

	function Funcs:AddButton(...)

		local Button = {};
		local function ProcessButtonParams(Class, Obj, ...)
			local Props = select(1, ...)
			if type(Props) == 'table' then
				Obj.Text = Props.Text
				Obj.Func = Props.Func
				Obj.DoubleClick = Props.DoubleClick
				Obj.Tooltip = Props.Tooltip
			else
				Obj.Text = select(1, ...)
				Obj.Func = select(2, ...)
			end

			assert(type(Obj.Func) == 'function', 'AddButton: `Func` callback is missing.');
		end

		ProcessButtonParams('Button', Button, ...)

		local Groupbox = self;
		local Container = Groupbox.Container;

		local function CreateBaseButton(Button)
			local Outer = Library:Create('Frame', {
				BackgroundColor3 = Color3.new(0, 0, 0);
				BorderColor3 = Color3.new(0, 0, 0);
				Size = UDim2.new(1, -4, 0, Library.ElementHeight);
				ZIndex = 5;
			});

			local Inner = Library:Create('Frame', {
				BackgroundColor3 = Library.MainColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 1, 0);
				ZIndex = 6;
				Parent = Outer;
			});

			local Label = Library:CreateLabel({
				Size = UDim2.new(1, 0, 1, 0);
				TextSize = 14;
				Text = Button.Text;
				ZIndex = 6;
				Parent = Inner;
			});

			Library:Create('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
				});
				Rotation = 90;
				Parent = Inner;
			});

			Library:AddToRegistry(Outer, {
				BorderColor3 = 'Black';
			});

			Library:AddToRegistry(Inner, {
				BackgroundColor3 = 'MainColor';
				BorderColor3 = 'OutlineColor';
			});

			Library:OnHighlight(Outer, Outer,
				{ BorderColor3 = 'AccentColor' },
				{ BorderColor3 = 'Black' }
			);

			return Outer, Inner, Label
		end

		local function InitEvents(Button)
			local function ValidateClick(Input)
				if Library:MouseIsOverOpenedFrame(Input) then
					return false
				end

				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					return true
				elseif Input.UserInputType == Enum.UserInputType.Touch then
					return true
				else
					return false
				end
			end

			local function ResetConfirm()
				Button.Armed = nil

				Library:RemoveFromRegistry(Button.Label)
				Library:AddToRegistry(Button.Label, { TextColor3 = 'FontColor' })

				Button.Label.TextColor3 = Library.FontColor
				Button.Label.Text = Button.Text
			end

			local function Press()
				if Button.DoubleClick then
					if Button.Armed and os.clock() - Button.Armed < 1 then
						ResetConfirm()
						Library:SafeCallback(Button.Func)
						return
					end

					local Stamp = os.clock()
					Button.Armed = Stamp

					Library:RemoveFromRegistry(Button.Label)
					Library:AddToRegistry(Button.Label, { TextColor3 = 'AccentColor' })

					Button.Label.TextColor3 = Library.AccentColor
					Button.Label.Text = 'Are you sure?'

					task.delay(1, function()
						if Button.Armed == Stamp and not Library.Unloaded then
							Elevate()
							ResetConfirm()
						end
					end)

					return
				end

				Library:SafeCallback(Button.Func);
			end

			Button.Outer.InputBegan:Connect(function(Input)
				if not ValidateClick(Input) then return end

				if Input.UserInputType == Enum.UserInputType.Touch then
					TrackTap(Input, Button.Outer:FindFirstAncestorWhichIsA('ScrollingFrame'), function()
						task.spawn(Press)
					end)
				else
					Press()
				end
			end)
		end

		Button.Outer, Button.Inner, Button.Label = CreateBaseButton(Button)
		Button.Outer.Parent = Container

		RegisterSearch(Groupbox, function()
			return Button.Text;
		end, Button.Outer)

		InitEvents(Button)

		function Button:AddTooltip(tooltip)
			if type(tooltip) == 'string' then
				Library:AddToolTip(tooltip, self.Outer)
			end
			return self
		end

		function Button:AddButton(...)
			local SubButton = {}

			ProcessButtonParams('SubButton', SubButton, ...)

			self.Outer.Size = UDim2.new(0.5, -2, 0, Library.ElementHeight)

			SubButton.Outer, SubButton.Inner, SubButton.Label = CreateBaseButton(SubButton)

			SubButton.Outer.Position = UDim2.new(1, 3, 0, 0)
			SubButton.Outer.Size = UDim2.new(1, -3, 1, 0)
			SubButton.Outer.Parent = self.Outer

			RegisterSearch(Groupbox, function()
				return SubButton.Text;
			end, SubButton.Outer)

			function SubButton:AddTooltip(tooltip)
				if type(tooltip) == 'string' then
					Library:AddToolTip(tooltip, self.Outer)
				end
				return SubButton
			end

			if type(SubButton.Tooltip) == 'string' then
				SubButton:AddTooltip(SubButton.Tooltip)
			end

			InitEvents(SubButton)
			return SubButton
		end

		if type(Button.Tooltip) == 'string' then
			Button:AddTooltip(Button.Tooltip)
		end

		Groupbox:AddBlank(5);
		Groupbox:Resize();

		return Button;
	end;

	function Funcs:AddDivider()
		local Groupbox = self;
		local Container = self.Container

		local Divider = {
			Type = 'Divider',
		}

		Groupbox:AddBlank(2);
		local DividerOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, -4, 0, 5);
			ZIndex = 5;
			Parent = Container;
		});

		local DividerInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = DividerOuter;
		});

		Library:AddToRegistry(DividerOuter, {
			BorderColor3 = 'Black';
		});

		Library:AddToRegistry(DividerInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		Groupbox:AddBlank(9);
		Groupbox:Resize();
	end

	function Funcs:AddInput(Idx, Info)
		assert(Info.Text, 'AddInput: Missing `Text` string.')

		local Textbox = {
			Value = Info.Default or '';
			Numeric = Info.Numeric or false;
			Finished = Info.Finished or false;
			Secret = Info.Secret == true;
			Suffixes = Info.Suffixes == true;
			VerifyValue = Info.VerifyValue;
			Type = 'Input';
			Callback = Info.Callback or function(Value) end;
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		local InputLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 0, 15);
			TextSize = 14;
			Text = Info.Text;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 5;
			Parent = Container;
		});

		Groupbox:AddBlank(1);

		local TextBoxOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, -4, 0, Library.ElementHeight);
			ZIndex = 5;
			Parent = Container;
		});

		local TextBoxInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = TextBoxOuter;
		});

		Library:AddToRegistry(TextBoxInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		Library:OnHighlight(TextBoxOuter, TextBoxOuter,
			{ BorderColor3 = 'AccentColor' },
			{ BorderColor3 = 'Black' }
		);

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, TextBoxOuter)
		end

		Library:Create('UIGradient', {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
			});
			Rotation = 90;
			Parent = TextBoxInner;
		});

		local Container = Library:Create('Frame', {
			BackgroundTransparency = 1;
			ClipsDescendants = true;

			Position = UDim2.new(0, 5, 0, 0);
			Size = UDim2.new(1, -5, 1, 0);

			ZIndex = 7;
			Parent = TextBoxInner;
		})

		local Box = Library:Create('TextBox', {
			BackgroundTransparency = 1;

			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromScale(5, 1),

			Font = Library.Font;
			PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
			PlaceholderText = Info.Placeholder or '';

			Text = Info.Default or '';
			TextColor3 = Library.FontColor;
			TextSize = 14;
			TextStrokeTransparency = 0;
			TextXAlignment = Enum.TextXAlignment.Left;

			ClearTextOnFocus = (typeof(Info.ClearTextOnFocus) ~= "boolean" and Info.Finished == true and not (Info.Secret == true or Info.Suffixes == true) or Info.ClearTextOnFocus == true);

			ZIndex = 7;
			Parent = Container;
		});

		Library:ApplyTextStroke(Box);

		local Special = Textbox.Secret or Textbox.Suffixes;
		local Revealed = false;
		local SettingText = false;

		local function GetShownText()
			local Text = tostring(Textbox.Value);

			if Textbox.Suffixes and Textbox.Number ~= nil then
				Text = DisplayNumber(Textbox.Number);
			end;

			if Textbox.Secret and not Revealed and Text ~= '' then
				Text = string.rep('*', math.clamp(#Text, 6, 16));
			end;

			return Text;
		end;

		local function ShowText()
			Elevate();
			SettingText = true;
			Box.Text = GetShownText();
			SettingText = false;
		end;

		if Textbox.Suffixes then
			local Number = Library:ParseNumber(tostring(Info.Default == nil and '' or Info.Default));

			Textbox.Number = Number;
			Textbox.Value = Number and PlainNumber(Number) or '';
		end;

		if Special then
			ShowText();
		end;

		local PendingInvalid = false;

		function Textbox:SetValue(Text, Typing)
			Text = tostring(Text == nil and '' or Text);

			local OldNumber = Textbox.Number;

			if Info.MaxLength and #Text > Info.MaxLength then
				Text = Text:sub(1, Info.MaxLength);
			end;

			if Textbox.Suffixes then
				if Text == '' then
					Textbox.Number = nil;
				else
					local Number = Library:ParseNumber(Text);

					if Number == nil then
						if Typing == true then
							return;
						end;

						ShowText();
						return false;
					else
						Textbox.Number = Number;
						Text = PlainNumber(Number);
					end;
				end;
			elseif Textbox.Numeric then
				if (not tonumber(Text)) and Text:len() > 0 then
					ShowText();
					return false;
				end
			end

			if type(Textbox.VerifyValue) == 'function' and Text ~= tostring(Textbox.Value) then
				local Success, Valid, Reason = pcall(Textbox.VerifyValue, Text, Textbox.Number);

				Elevate();

				if not Success then
					Library:LogError(Valid);
					Valid = false;
				end;

				if Valid ~= true then
					Textbox.Number = OldNumber;
					PendingInvalid = Typing == true;

					if Typing ~= true then
						ShowText();

						if type(Reason) == 'string' and Reason ~= '' then
							Library:Notify({ Text = Reason; Time = 4; Type = 'warning'; Key = 'InputInvalid_' .. tostring(Idx) });
						end;
					end;

					return false;
				end;
			end;

			PendingInvalid = false;
			Textbox.Value = Text;

			if not (Textbox.Suffixes and Typing == true) then
				ShowText();
			end;

			Library:SafeCallback(Textbox.Callback, Textbox.Value, Textbox.Number);
			Library:SafeCallback(Textbox.Changed, Textbox.Value, Textbox.Number);
		end;

		if Textbox.Finished then
			Box.FocusLost:Connect(function(enter)
				if (enter or (Info.ApplyOnLeave and Box.Text ~= '')) and Textbox:SetValue(Box.Text) ~= false then
					Library:AttemptSave();
				end;

				if Special or not enter then
					Revealed = false;
					ShowText();
				end;
			end)
		else
			Box:GetPropertyChangedSignal('Text'):Connect(function()
				if SettingText or (Textbox.Secret and not Revealed and Box.Text == GetShownText()) then
					return;
				end;

				if Textbox.Suffixes then
					if Box.Text == '' then
						if Textbox.Value == '' then
							PendingInvalid = false;
							return;
						end;
					else
						local Number = Library:ParseNumber(Box.Text);

						if Number == nil or Number == Textbox.Number then
							if Number == Textbox.Number then
								PendingInvalid = false;
							end;

							return;
						end;
					end;
				elseif Box.Text == tostring(Textbox.Value) then
					PendingInvalid = false;
					return;
				end;

				if Textbox:SetValue(Box.Text, true) ~= false then
					Library:AttemptSave();
				end;
			end);
		end

		if Special then
			Box.Focused:Connect(function()
				if Textbox.Secret then
					Revealed = true;
					ShowText();
				end;
			end);

		end;

		if not Textbox.Finished then
			Box.FocusLost:Connect(function()
				if PendingInvalid then
					PendingInvalid = false;

					if Special then
						Revealed = false;
					end;

					if Textbox:SetValue(Box.Text) ~= false then
						Library:AttemptSave();
					end;
				end;

				if Special then
					Revealed = false;
					ShowText();
				end;
			end);
		end;

		local function Update()
			local PADDING = 2
			local reveal = Container.AbsoluteSize.X

			if not Box:IsFocused() or Box.TextBounds.X <= reveal - 2 * PADDING then

				Box.Position = UDim2.new(0, PADDING, 0, 0)
			else

				local cursor = Box.CursorPosition
				if cursor ~= -1 then

					local subtext = string.sub(Box.Text, 1, cursor-1)
					local width = TextService:GetTextSize(subtext, Box.TextSize, Box.Font, Vector2.new(math.huge, math.huge)).X

					local currentCursorPos = Box.Position.X.Offset + width

					if currentCursorPos < PADDING then
						Box.Position = UDim2.fromOffset(PADDING-width, 0)
					elseif currentCursorPos > reveal - PADDING - 1 then
						Box.Position = UDim2.fromOffset(reveal-width-PADDING-1, 0)
					end
				end
			end
		end

		task.spawn(Update)

		Box:GetPropertyChangedSignal('Text'):Connect(Update)
		Box:GetPropertyChangedSignal('CursorPosition'):Connect(Update)
		Box.FocusLost:Connect(Update)
		Box.Focused:Connect(Update)

		Library:AddToRegistry(Box, {
			TextColor3 = 'FontColor';
		});

		function Textbox:OnChanged(Func)
			local Connection = AddListener(Textbox, 'Changed', Func);
			Func(Textbox.Value);
			return Connection;
		end;

		Groupbox:AddBlank(5);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, TextBoxOuter);

		Options[Idx] = Textbox;

		return Textbox;
	end;

	function Funcs:AddToggle(Idx, Info)
		assert(Info.Text, 'AddToggle: Missing `Text` string.')

		local Toggle = {
			Value = Info.Default or false;
			Type = 'Toggle';

			Callback = Info.Callback or function(Value) end;
			Addons = {},
			Risky = Info.Risky,
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		local ToggleOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(0, Library.ToggleSize, 0, Library.ToggleSize);
			ZIndex = 5;
			Parent = Container;
		});

		Library:AddToRegistry(ToggleOuter, {
			BorderColor3 = 'Black';
		});

		local ToggleInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = ToggleOuter;
		});

		Library:AddToRegistry(ToggleInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local ToggleLabel = Library:CreateLabel({
			Size = UDim2.new(0, 216, 1, 0);
			Position = UDim2.new(1, 6, 0, -1);
			TextSize = 14;
			Text = Info.Text;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 6;
			Parent = ToggleInner;
		});

		Library:Create('UIListLayout', {
			Padding = UDim.new(0, 4);
			FillDirection = Enum.FillDirection.Horizontal;
			HorizontalAlignment = Enum.HorizontalAlignment.Right;
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = ToggleLabel;
		});

		local ToggleRegion = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(0, 170, 1, 0);
			ZIndex = 8;
			Parent = ToggleOuter;
		});

		Library:OnHighlight(ToggleRegion, ToggleOuter,
			{ BorderColor3 = 'AccentColor' },
			{ BorderColor3 = 'Black' },
			function()
				for _, Addon in next, Toggle.Addons do
					if Library:MouseIsOverFrame(Addon.DisplayFrame) then return false end
				end
				return true
			end
		);

		function Toggle:UpdateColors()
			Toggle:Display();
		end;

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, ToggleRegion)
		end

		function Toggle:Display()
			ToggleInner.BackgroundColor3 = Toggle.Value and Library.AccentColor or Library.MainColor;
			ToggleInner.BorderColor3 = Toggle.Value and Library.AccentColorDark or Library.OutlineColor;

			Library.RegistryMap[ToggleInner].Properties.BackgroundColor3 = Toggle.Value and 'AccentColor' or 'MainColor';
			Library.RegistryMap[ToggleInner].Properties.BorderColor3 = Toggle.Value and 'AccentColorDark' or 'OutlineColor';
		end;

		function Toggle:OnChanged(Func)
			local Connection = AddListener(Toggle, 'Changed', Func);
			Func(Toggle.Value);
			return Connection;
		end;

		Toggle.Blockers = {};
		Toggle.Disabled = false;

		local Conflicts = {};
		local ManualDisabled = false;
		local ManualReason = nil;

		function Toggle.RefreshDisabled()
			Elevate();

			local Disabled = ManualDisabled or next(Toggle.Blockers) ~= nil;
			local Color = Disabled and 'DisabledColor' or (Toggle.Risky and 'RiskColor' or 'FontColor');
			local Registered = Library.RegistryMap[ToggleLabel];

			Toggle.Disabled = Disabled;
			ToggleLabel.TextColor3 = Library[Color];

			if Registered then
				Registered.Properties.TextColor3 = Color;
			end;
		end;

		function Toggle:SetDisabled(Disabled, Reason)
			ManualDisabled = Disabled == true;
			ManualReason = ManualDisabled and Reason or nil;
			Toggle.RefreshDisabled();
		end;

		function Toggle:GetDisabledReason()
			for _, Reason in next, Toggle.Blockers do
				return Reason;
			end;

			return ManualReason;
		end;

		local function ApplyConflicts()
			for _, Conflict in ipairs(Conflicts) do
				local Other = Conflict.Target;

				if type(Other) ~= 'table' then
					Other = Toggles[Other];
				end;

				if type(Other) == 'table' and Other ~= Toggle and type(Other.Blockers) == 'table' then
					if Toggle.Value then
						Other.Blockers[Toggle] = Conflict.Reason;

						if Other.Value then
							Other:SetValue(false);
						end;
					else
						Other.Blockers[Toggle] = nil;
					end;

					Other.RefreshDisabled();
				end;
			end;
		end;

		function Toggle:ConflictsWith(Targets, Reason)
			if type(Targets) ~= 'table' or Targets.Type ~= nil then
				Targets = { Targets };
			end;

			if type(Reason) ~= 'string' or Reason == '' then
				Reason = ('Off while %s is on'):format(tostring(Info.Text));
			end;

			for _, Target in ipairs(Targets) do
				table.insert(Conflicts, { Target = Target; Reason = Reason });
			end;

			ApplyConflicts();

			return Toggle;
		end;

		local function ClickToggle()
			if Toggle.Disabled then
				local Reason = Toggle:GetDisabledReason();

				if type(Reason) == 'string' and Reason ~= '' then
					Library:Notify({ Text = Reason; Time = 3; Type = 'warning'; Key = 'ToggleDisabled_' .. tostring(Idx) });
				end;

				return;
			end;

			if Info.Confirm and not Toggle.Value then
				local Ask = type(Info.Confirm) == 'table' and Info.Confirm or { Text = type(Info.Confirm) == 'string' and Info.Confirm or nil };

				Library:Confirm({
					Title = Ask.Title or ('Turn on %s?'):format(tostring(Info.Text));
					Text = Ask.Text;
					Button = Ask.Button or 'Turn On';
					Delay = Ask.Delay;
				}, function()
					if not Toggle.Value and not Toggle.Disabled then
						Library:AttemptSave();
						Toggle:SetValue(true);
						Library:AttemptSave();
					end;
				end);

				return;
			end;

			Library:AttemptSave();
			Toggle:SetValue(not Toggle.Value)
			Library:AttemptSave();
		end;

		function Toggle:Click()
			ClickToggle();
		end;

		function Toggle:Pin(Text)
			if Library.PinToDock then
				Library.PinToDock(Toggle, Text);
			end;

			return Toggle;
		end;

		function Toggle:Unpin()
			if Library.UnpinFromDock then
				Library.UnpinFromDock(Toggle);
			end;

			return Toggle;
		end;

		function Toggle:SetValue(Bool)
			Elevate();
			Bool = (not not Bool);

			if Bool and next(Toggle.Blockers) ~= nil then
				Bool = false;
			end;

			Toggle.Value = Bool;
			Toggle:Display();
			ApplyConflicts();

			for _, Addon in next, Toggle.Addons do
				if Addon.Type == 'KeyPicker' and Addon.SyncToggleState then
					Addon.Toggled = Bool
					Addon:Update()
				end
			end

			Library:UpdateDependencyBoxes();
			Library:SafeCallback(Toggle.Callback, Toggle.Value);
			Library:SafeCallback(Toggle.Changed, Toggle.Value);
		end;

		ToggleRegion.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				for _, Addon in next, Toggle.Addons do
					if Library:MouseIsOverFrame(Addon.DisplayFrame) then return end
				end
				ClickToggle();
			elseif Input.UserInputType == Enum.UserInputType.Touch and not Library:MouseIsOverOpenedFrame(Input) then
				for _, Addon in next, Toggle.Addons do
					if Library:MouseIsOverFrame(Addon.DisplayFrame, Input) then return end
				end
				TrackTap(Input, ToggleRegion:FindFirstAncestorWhichIsA('ScrollingFrame'), function()
					ClickToggle();
				end);
			end;
		end);

		if Toggle.Risky then
			Library:RemoveFromRegistry(ToggleLabel)
			ToggleLabel.TextColor3 = Library.RiskColor
			Library:AddToRegistry(ToggleLabel, { TextColor3 = 'RiskColor' })
		end

		Toggle:Display();
		Groupbox:AddBlank(Info.BlankSize or (Library.IsMobile and 9 or 7));
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, ToggleRegion);

		Toggle.TextLabel = ToggleLabel;
		Toggle.Container = Container;
		setmetatable(Toggle, BaseAddons);

		Toggles[Idx] = Toggle;

		Library:UpdateDependencyBoxes();

		return Toggle;
	end;

	function Funcs:AddSlider(Idx, Info)
		assert(Info.Default, 'AddSlider: Missing default value.');
		assert(Info.Text, 'AddSlider: Missing slider text.');
		assert(Info.Min, 'AddSlider: Missing minimum value.');
		assert(Info.Max, 'AddSlider: Missing maximum value.');
		assert(Info.Rounding, 'AddSlider: Missing rounding value.');

		local Slider = {
			Value = Info.Default;
			Min = Info.Min;
			Max = Info.Max;
			Rounding = Info.Rounding;
			MaxSize = 232;
			Type = 'Slider';
			Callback = Info.Callback or function(Value) end;
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		if not Info.Compact then
			Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Info.Text;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end

		local SliderHolder = nil;
		local StepWidth = Library.IsMobile and 28 or 20;

		if Info.Buttons then
			SliderHolder = Library:Create('Frame', {
				BackgroundTransparency = 1;
				Size = UDim2.new(1, -4, 0, Library.IsMobile and Library.ElementHeight or Library.ToggleSize);
				ZIndex = 5;
				Parent = Container;
			});
		end;

		local SliderOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Position = SliderHolder and UDim2.new(0, StepWidth + 3, 0, 0) or UDim2.new(0, 0, 0, 0);
			Size = SliderHolder and UDim2.new(1, -(StepWidth + 3) * 2, 1, 0) or UDim2.new(1, -4, 0, Library.ToggleSize);
			ZIndex = 5;
			Parent = SliderHolder or Container;
		});

		SliderOuter:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
			Slider.MaxSize = SliderOuter.AbsoluteSize.X - 2;
		end);

		Library:AddToRegistry(SliderOuter, {
			BorderColor3 = 'Black';
		});

		local SliderInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = SliderOuter;
		});

		Library:AddToRegistry(SliderInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Fill = Library:Create('Frame', {
			BackgroundColor3 = Library.AccentColor;
			BorderColor3 = Library.AccentColorDark;
			Size = UDim2.new(0, 0, 1, 0);
			ZIndex = 7;
			Parent = SliderInner;
		});

		Library:AddToRegistry(Fill, {
			BackgroundColor3 = 'AccentColor';
			BorderColor3 = 'AccentColorDark';
		});

		local HideBorderRight = Library:Create('Frame', {
			BackgroundColor3 = Library.AccentColor;
			BorderSizePixel = 0;
			Position = UDim2.new(1, 0, 0, 0);
			Size = UDim2.new(0, 1, 1, 0);
			ZIndex = 8;
			Parent = Fill;
		});

		Library:AddToRegistry(HideBorderRight, {
			BackgroundColor3 = 'AccentColor';
		});

		local DisplayLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			TextSize = 14;
			Text = 'Infinite';
			ZIndex = 9;
			Parent = SliderInner;
		});

		Library:OnHighlight(SliderOuter, SliderOuter,
			{ BorderColor3 = 'AccentColor' },
			{ BorderColor3 = 'Black' }
		);

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, SliderOuter)
		end

		function Slider:UpdateColors()
			Fill.BackgroundColor3 = Library.AccentColor;
			Fill.BorderColor3 = Library.AccentColorDark;
		end;

		function Slider:Display()
			local Suffix = Info.Suffix or '';

			if Info.Compact then
				DisplayLabel.Text = Info.Text .. ': ' .. Slider.Value .. Suffix
			elseif Info.HideMax then
				DisplayLabel.Text = string.format('%s', Slider.Value .. Suffix)
			else
				DisplayLabel.Text = string.format('%s/%s', Slider.Value .. Suffix, Slider.Max .. Suffix);
			end

			local X = Library:MapValue(Slider.Value, Slider.Min, Slider.Max, 0, 1);
			Fill.Size = UDim2.new(X, 0, 1, 0);

			HideBorderRight.Visible = not (X == 1 or X == 0);
		end;

		function Slider:OnChanged(Func)
			local Connection = AddListener(Slider, 'Changed', Func);
			Func(Slider.Value);
			return Connection;
		end;

		local function Round(Value)
			if Slider.Rounding == 0 then
				return math.floor(Value);
			end;

			return tonumber(string.format('%.' .. Slider.Rounding .. 'f', Value))
		end;

		function Slider:GetValueFromXScale(X)
			return Round(Library:MapValue(X, 0, 1, Slider.Min, Slider.Max));
		end;

		function Slider:SetMax(Value)
			assert(Value > Slider.Min, 'Max value cannot be less than the current min value.');

			Slider.Value = math.clamp(Slider.Value, Slider.Min, Value);
			Slider.Max = Value;
			Slider:Display();
		end;

		function Slider:SetMin(Value)
			assert(Value < Slider.Max, 'Min value cannot be greater than the current max value.');

			Slider.Value = math.clamp(Slider.Value, Value, Slider.Max);
			Slider.Min = Value;
			Slider:Display();
		end;

		function Slider:SetValue(Str)
			local Num = tonumber(Str);

			if (not Num) then
				return;
			end;

			Num = math.clamp(Num, Slider.Min, Slider.Max);

			Slider.Value = Num;
			Slider:Display();

			Library:SafeCallback(Slider.Callback, Slider.Value);
			Library:SafeCallback(Slider.Changed, Slider.Value);
		end;

		local function SetFromX(X)
			local Offset = math.clamp(X - Fill.AbsolutePosition.X, 0, Slider.MaxSize);
			local nValue = Slider:GetValueFromXScale(Library:MapValue(Offset, 0, Slider.MaxSize, 0, 1));

			if nValue ~= Slider.Value then
				Slider.Value = nValue;
				Slider:Display();

				Library:SafeCallback(Slider.Callback, Slider.Value);
				Library:SafeCallback(Slider.Changed, Slider.Value);
			end;
		end;

		local function IsTouchActive(Input)
			return Input.UserInputState ~= Enum.UserInputState.End and Input.UserInputState ~= Enum.UserInputState.Cancel;
		end;

		local Editing = false;
		local LastPress = 0;

		local function OpenEditor()
			if Editing or Library.IsMobile and Library.PickerOpen then
				return;
			end;

			Editing = true;

			local Box = Library:Create('TextBox', {
				BackgroundColor3 = Library.MainColor;
				BorderSizePixel = 0;
				ClearTextOnFocus = false;
				Font = Library.Font;
				Size = UDim2.new(1, 0, 1, 0);
				Text = tostring(Slider.Value);
				TextColor3 = Library.FontColor;
				TextSize = 14;
				ZIndex = 10;
				Parent = SliderInner;
			});

			Library:ApplyTextStroke(Box);
			Box:CaptureFocus();

			Box.FocusLost:Connect(function()
				local Number = tonumber(Box.Text);

				Box:Destroy();
				Editing = false;

				if Number then
					Slider:SetValue(Round(math.clamp(Number, Slider.Min, Slider.Max)));
					Library:AttemptSave();
				end;
			end);
		end;

		local function RegisterPress()
			local Now = os.clock();

			if Now - LastPress < 0.35 then
				LastPress = 0;
				OpenEditor();
			else
				LastPress = Now;
			end;
		end;

		local function HandleSliderTouch(Input)
			if Editing then
				return;
			end;

			local Start = Input.Position;
			local Scroller = SliderOuter:FindFirstAncestorWhichIsA('ScrollingFrame');
			local CanvasStart = Scroller and Scroller.CanvasPosition;
			local Dragging = false;

			while IsTouchActive(Input) do
				if Library.LongPressInput == Input then
					return;
				end;

				local Delta = Input.Position - Start;

				if math.abs(Delta.X) > 8 and math.abs(Delta.X) > math.abs(Delta.Y) then
					Dragging = true;
					break;
				end;

				if math.abs(Delta.Y) > 8 then
					return;
				end;

				RenderStepped:Wait();
			end;

			if not Dragging then
				if Library.LongPressInput == Input then
					return;
				end;

				if (Input.Position - Start).Magnitude <= 10 and (not Scroller or (Scroller.CanvasPosition - CanvasStart).Magnitude <= 2) then
					SetFromX(Input.Position.X);
					Library:AttemptSave();
					RegisterPress();
				end;

				return;
			end;

			Library.CanDrag = false;

			if Scroller then
				Scroller.ScrollingEnabled = false;
			end;

			while IsTouchActive(Input) do
				SetFromX(Input.Position.X);
				RenderStepped:Wait();
			end;

			if Scroller then
				Scroller.ScrollingEnabled = true;
			end;

			if not Library.PickerOpen then
				Library.CanDrag = true;
			end;

			Library:AttemptSave();
		end;

		SliderInner.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.Touch then
				if not Library:MouseIsOverOpenedFrame(Input) then
					HandleSliderTouch(Input);
				end;
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				if Editing then
					return;
				end;

				if Library.IsMobile then
					Library.CanDrag = false;
				end;

				local Sides = {};
				local ActiveTab = Library.Window and Library.Window.Tabs[Library.ActiveTab];
				if ActiveTab then
					Sides = ActiveTab:GetSides();
				end

				for _, Side in pairs(Sides) do
					if typeof(Side) == "Instance" then
						if Side:IsA("ScrollingFrame") then
							Side.ScrollingEnabled = false;
						end
					end;
				end;

				local mPos = Mouse.X;
				local gPos = Fill.AbsoluteSize.X;
				local Diff = mPos - (Fill.AbsolutePosition.X + gPos);

				while IsPointerHeld(Input) do
					local nMPos = Mouse.X;
					local nXOffset = math.clamp(gPos + (nMPos - mPos) + Diff, 0, Slider.MaxSize); 
					local nXScale = Library:MapValue(nXOffset, 0, Slider.MaxSize, 0, 1);

					local nValue = Slider:GetValueFromXScale(nXScale);
					local OldValue = Slider.Value;
					Slider.Value = nValue;

					Slider:Display();

					if nValue ~= OldValue then
						Library:SafeCallback(Slider.Callback, Slider.Value);
						Library:SafeCallback(Slider.Changed, Slider.Value);
					end;

					RenderStepped:Wait();
				end;

				if Library.IsMobile then
					Library.CanDrag = true;
				end;

				for _, Side in pairs(Sides) do
					if typeof(Side) == "Instance" then
						if Side:IsA("ScrollingFrame") then
							Side.ScrollingEnabled = true;
						end
					end;
				end;

				Library:AttemptSave();
				RegisterPress();
			end;
		end);

		if SliderHolder then
			local StepSize = math.abs(tonumber(Info.Step) or 1);

			if StepSize == 0 then
				StepSize = 1;
			end;

			local function Nudge(Direction)
				local Number = Round(math.clamp(Slider.Value + Direction * StepSize, Slider.Min, Slider.Max));

				if Number == nil or Number == Slider.Value then
					return false;
				end;

				Slider:SetValue(Number);

				return true;
			end;

			local Repeater = CreateRepeater(SliderHolder, Nudge, function()
				return Editing;
			end);

			local function CreateStepButton(Text, Position, Direction)
				local Outer = Library:Create('Frame', {
					BackgroundColor3 = Color3.new(0, 0, 0);
					BorderColor3 = Color3.new(0, 0, 0);
					Position = Position;
					Size = UDim2.new(0, StepWidth, 1, 0);
					ZIndex = 5;
					Parent = SliderHolder;
				});

				Library:AddToRegistry(Outer, {
					BorderColor3 = 'Black';
				});

				local Inner = Library:Create('Frame', {
					BackgroundColor3 = Library.MainColor;
					BorderColor3 = Library.OutlineColor;
					BorderMode = Enum.BorderMode.Inset;
					Size = UDim2.new(1, 0, 1, 0);
					ZIndex = 6;
					Parent = Outer;
				});

				Library:AddToRegistry(Inner, {
					BackgroundColor3 = 'MainColor';
					BorderColor3 = 'OutlineColor';
				});

				Library:CreateLabel({
					Size = UDim2.new(1, 0, 1, 0);
					TextSize = 14;
					Text = Text;
					ZIndex = 7;
					Parent = Inner;
				});

				Library:OnHighlight(Outer, Outer,
					{ BorderColor3 = 'AccentColor' },
					{ BorderColor3 = 'Black' }
				);

				Repeater.Bind(Outer, Direction);
			end;

			CreateStepButton('-', UDim2.new(0, 0, 0, 0), -1);
			CreateStepButton('+', UDim2.new(1, -StepWidth, 0, 0), 1);
		end;

		Slider:Display();
		Groupbox:AddBlank(Info.BlankSize or 6);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, SliderOuter);

		Options[Idx] = Slider;

		return Slider;
	end;

	function Funcs:AddSegmented(Idx, Info)
		assert(type(Info) == 'table' and type(Info.Values) == 'table' and #Info.Values >= 2, 'AddSegmented: Missing value list.');

		local Segmented = {
			Values = Info.Values;
			Value = nil;
			Type = 'Segmented';
			Callback = Info.Callback or function(Value) end;
		};

		local Groupbox = self;
		local Container = Groupbox.Container;
		local Count = #Info.Values;
		local Gap = 3;

		if table.find(Info.Values, Info.Default) then
			Segmented.Value = Info.Default;
		elseif type(Info.Default) == 'number' and Info.Values[Info.Default] ~= nil then
			Segmented.Value = Info.Values[Info.Default];
		else
			Segmented.Value = Info.Values[1];
		end;

		if Info.Text and not Info.Compact then
			Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Info.Text;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end;

		local Holder = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, -4, 0, Library.ElementHeight);
			ZIndex = 5;
			Parent = Container;
		});

		local Cells = {};

		function Segmented:Display()
			for _, Cell in ipairs(Cells) do
				local Selected = Cell.Value == Segmented.Value;

				Cell.Label.TextColor3 = Selected and Library.AccentColor or Library.FontColor;
				Cell.Inner.BorderColor3 = Selected and Library.AccentColor or Library.OutlineColor;
				Cell.Inner.BackgroundColor3 = Selected and Library.BackgroundColor or Library.MainColor;

				Library.RegistryMap[Cell.Label].Properties.TextColor3 = Selected and 'AccentColor' or 'FontColor';
				Library.RegistryMap[Cell.Inner].Properties.BorderColor3 = Selected and 'AccentColor' or 'OutlineColor';
				Library.RegistryMap[Cell.Inner].Properties.BackgroundColor3 = Selected and 'BackgroundColor' or 'MainColor';
			end;
		end;

		function Segmented:SetValue(Value)
			Elevate();

			if type(Value) == 'number' and Segmented.Values[Value] ~= nil and not table.find(Segmented.Values, Value) then
				Value = Segmented.Values[Value];
			end;

			if not table.find(Segmented.Values, Value) then
				return;
			end;

			Segmented.Value = Value;
			Segmented:Display();

			Library:UpdateDependencyBoxes();
			Library:SafeCallback(Segmented.Callback, Segmented.Value);
			Library:SafeCallback(Segmented.Changed, Segmented.Value);
		end;

		function Segmented:OnChanged(Func)
			local Connection = AddListener(Segmented, 'Changed', Func);
			Func(Segmented.Value);
			return Connection;
		end;

		for Index, Value in ipairs(Info.Values) do
			local Outer = Library:Create('Frame', {
				BackgroundColor3 = Color3.new(0, 0, 0);
				BorderColor3 = Color3.new(0, 0, 0);
				Position = UDim2.new((Index - 1) / Count, (Index - 1) * Gap / Count, 0, 0);
				Size = UDim2.new(1 / Count, -Gap * (Count - 1) / Count, 1, 0);
				ZIndex = 5;
				Parent = Holder;
			});

			Library:AddToRegistry(Outer, {
				BorderColor3 = 'Black';
			});

			local Inner = Library:Create('Frame', {
				BackgroundColor3 = Library.MainColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 1, 0);
				ZIndex = 6;
				Parent = Outer;
			});

			Library:AddToRegistry(Inner, {
				BackgroundColor3 = 'MainColor';
				BorderColor3 = 'OutlineColor';
			});

			local Label = Library:CreateLabel({
				Position = UDim2.fromOffset(2, 0);
				Size = UDim2.new(1, -4, 1, 0);
				TextSize = 14;
				Text = tostring(Value);
				TextTruncate = Enum.TextTruncate.AtEnd;
				ZIndex = 7;
				Parent = Inner;
			});

			Library:OnHighlight(Outer, Outer,
				{ BorderColor3 = 'AccentColor' },
				{ BorderColor3 = 'Black' }
			);

			local function Pick()
				if Segmented.Value ~= Value then
					Segmented:SetValue(Value);
					Library:AttemptSave();
				end;
			end;

			Outer.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
					Pick();
				elseif Input.UserInputType == Enum.UserInputType.Touch and not Library:MouseIsOverOpenedFrame(Input) then
					TrackTap(Input, Outer:FindFirstAncestorWhichIsA('ScrollingFrame'), Pick);
				end;
			end);

			table.insert(Cells, { Value = Value; Inner = Inner; Label = Label });
		end;

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, Holder)
		end

		Segmented:Display();
		Groupbox:AddBlank(Info.BlankSize or 5);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, Holder);

		Options[Idx] = Segmented;

		Library:UpdateDependencyBoxes();

		return Segmented;
	end;

	function Funcs:AddStepper(Idx, Info)
		assert(type(Info) == 'table', 'AddStepper: Missing info table.');

		local StepSize = math.abs(tonumber(Info.Step) or 1);

		if StepSize == 0 then
			StepSize = 1;
		end;

		local Decimals = tonumber(Info.Rounding) or #((string.format('%.6f', StepSize):gsub('0+$', '')):match('%.(%d+)$') or '');

		local Stepper = {
			Value = 0;
			Min = tonumber(Info.Min) or -math.huge;
			Max = tonumber(Info.Max) or math.huge;
			Step = StepSize;
			Type = 'Stepper';
			Callback = Info.Callback or function(Value) end;
		};

		local Groupbox = self;
		local Container = Groupbox.Container;
		local ButtonWidth = Library.ElementHeight + 8;

		local function Fit(Number)
			Number = math.clamp(Number, Stepper.Min, Stepper.Max);

			return tonumber(string.format('%.' .. math.clamp(math.floor(Decimals), 0, 6) .. 'f', Number)) or Number;
		end;

		Stepper.Value = Fit(Library:ParseNumber(Info.Default) or math.max(Stepper.Min, 0));

		if Info.Text and not Info.Compact then
			Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Info.Text;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end;

		local Holder = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, -4, 0, Library.ElementHeight);
			ZIndex = 5;
			Parent = Container;
		});

		local function CreatePart(Position, Size, Text, TextSize)
			local Outer = Library:Create('Frame', {
				BackgroundColor3 = Color3.new(0, 0, 0);
				BorderColor3 = Color3.new(0, 0, 0);
				Position = Position;
				Size = Size;
				ZIndex = 5;
				Parent = Holder;
			});

			Library:AddToRegistry(Outer, {
				BorderColor3 = 'Black';
			});

			local Inner = Library:Create('Frame', {
				BackgroundColor3 = Library.MainColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 1, 0);
				ZIndex = 6;
				Parent = Outer;
			});

			Library:AddToRegistry(Inner, {
				BackgroundColor3 = 'MainColor';
				BorderColor3 = 'OutlineColor';
			});

			local Label = Library:CreateLabel({
				Size = UDim2.new(1, 0, 1, 0);
				TextSize = TextSize;
				Text = Text;
				TextTruncate = Enum.TextTruncate.AtEnd;
				ZIndex = 7;
				Parent = Inner;
			});

			Library:OnHighlight(Outer, Outer,
				{ BorderColor3 = 'AccentColor' },
				{ BorderColor3 = 'Black' }
			);

			return Outer, Inner, Label;
		end;

		local MinusOuter = CreatePart(UDim2.new(0, 0, 0, 0), UDim2.new(0, ButtonWidth, 1, 0), '-', 16);
		local ValueOuter, ValueInner, ValueLabel = CreatePart(UDim2.new(0, ButtonWidth + 3, 0, 0), UDim2.new(1, -(ButtonWidth + 3) * 2, 1, 0), '', 14);
		local PlusOuter = CreatePart(UDim2.new(1, -ButtonWidth, 0, 0), UDim2.new(0, ButtonWidth, 1, 0), '+', 16);

		function Stepper:Display()
			local Text = DisplayNumber(Stepper.Value) .. (Info.Suffix or '');

			if Info.Compact and Info.Text then
				Text = Info.Text .. ': ' .. Text;
			end;

			ValueLabel.Text = Text;
		end;

		function Stepper:SetValue(Value)
			Elevate();

			local Number = Library:ParseNumber(Value);

			if not Number or Number ~= Number then
				return;
			end;

			Stepper.Value = Fit(Number);
			Stepper:Display();

			Library:SafeCallback(Stepper.Callback, Stepper.Value);
			Library:SafeCallback(Stepper.Changed, Stepper.Value);
		end;

		function Stepper:SetMin(Value)
			Stepper.Min = tonumber(Value) or Stepper.Min;
			Stepper:SetValue(Stepper.Value);
		end;

		function Stepper:SetMax(Value)
			Stepper.Max = tonumber(Value) or Stepper.Max;
			Stepper:SetValue(Stepper.Value);
		end;

		function Stepper:OnChanged(Func)
			local Connection = AddListener(Stepper, 'Changed', Func);
			Func(Stepper.Value);
			return Connection;
		end;

		local function Nudge(Direction)
			local Number = Fit(Stepper.Value + Direction * Stepper.Step);

			if Number ~= Stepper.Value then
				Stepper:SetValue(Number);
				return true;
			end;

			return false;
		end;

		local Editing = false;

		local Repeater = CreateRepeater(Holder, Nudge, function()
			return Editing;
		end);

		Repeater.Bind(MinusOuter, -1);
		Repeater.Bind(PlusOuter, 1);

		local function OpenEditor()
			if Editing or Library.IsMobile and Library.PickerOpen then
				return;
			end;

			Editing = true;

			local Box = Library:Create('TextBox', {
				BackgroundColor3 = Library.MainColor;
				BorderSizePixel = 0;
				ClearTextOnFocus = false;
				Font = Library.Font;
				Size = UDim2.new(1, 0, 1, 0);
				Text = PlainNumber(Stepper.Value);
				TextColor3 = Library.FontColor;
				TextSize = 14;
				ZIndex = 10;
				Parent = ValueInner;
			});

			Library:ApplyTextStroke(Box);
			Box:CaptureFocus();

			Box.FocusLost:Connect(function()
				local Number = Library:ParseNumber(Box.Text);

				Box:Destroy();
				Editing = false;

				if Number then
					Stepper:SetValue(Number);
					Library:AttemptSave();
				end;
			end);
		end;

		ValueOuter.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				OpenEditor();
			elseif Input.UserInputType == Enum.UserInputType.Touch and not Library:MouseIsOverOpenedFrame(Input) then
				TrackTap(Input, ValueOuter:FindFirstAncestorWhichIsA('ScrollingFrame'), OpenEditor);
			end;
		end);

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, ValueOuter)
		end

		Stepper:Display();
		Groupbox:AddBlank(Info.BlankSize or 5);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, Holder);

		Options[Idx] = Stepper;

		return Stepper;
	end;

	function Funcs:AddProgressBar(Idx, Info)
		Info = Info or {};

		local Bar = {
			Value = tonumber(Info.Default) or 0;
			Min = tonumber(Info.Min) or 0;
			Max = tonumber(Info.Max) or 100;
			Type = 'ProgressBar';
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		if Info.Text and not Info.Compact then
			Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Info.Text;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end;

		local BarOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, -4, 0, Library.ToggleSize);
			ZIndex = 5;
			Parent = Container;
		});

		Library:AddToRegistry(BarOuter, {
			BorderColor3 = 'Black';
		});

		local BarInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = BarOuter;
		});

		Library:AddToRegistry(BarInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Fill = Library:Create('Frame', {
			BackgroundColor3 = Library.AccentColor;
			BorderColor3 = Library.AccentColorDark;
			Size = UDim2.new(0, 0, 1, 0);
			ZIndex = 7;
			Parent = BarInner;
		});

		Library:AddToRegistry(Fill, {
			BackgroundColor3 = 'AccentColor';
			BorderColor3 = 'AccentColorDark';
		});

		local FillEdge = Library:Create('Frame', {
			BackgroundColor3 = Library.AccentColor;
			BorderSizePixel = 0;
			Position = UDim2.new(1, 0, 0, 0);
			Size = UDim2.new(0, 1, 1, 0);
			ZIndex = 8;
			Parent = Fill;
		});

		Library:AddToRegistry(FillEdge, {
			BackgroundColor3 = 'AccentColor';
		});

		local DisplayLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			TextSize = 14;
			Text = '';
			ZIndex = 9;
			Parent = BarInner;
		});

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, BarOuter)
		end

		local CustomText = nil;

		function Bar:Display()
			local Range = Bar.Max - Bar.Min;
			local Scale = Range > 0 and math.clamp((Bar.Value - Bar.Min) / Range, 0, 1) or 0;

			Fill.Size = UDim2.new(Scale, 0, 1, 0);
			Fill.Visible = Scale > 0;
			FillEdge.Visible = Scale > 0 and Scale < 1;

			local Text = CustomText;

			if Text == nil then
				if type(Info.Format) == 'function' then
					local Success, Result = pcall(Info.Format, Bar.Value, Bar.Max, Scale);
					Text = Success and Result or '';
				elseif Info.Display == 'fraction' then
					Text = Library:FormatNumber(Bar.Value) .. '/' .. Library:FormatNumber(Bar.Max) .. (Info.Suffix or '');
				else
					Text = math.floor(Scale * 100 + 0.5) .. '%';
				end;

				if Info.Compact and Info.Text then
					Text = Info.Text .. ': ' .. tostring(Text);
				end;
			end;

			DisplayLabel.Text = tostring(Text);
		end;

		function Bar:SetValue(Value, Max)
			Value = tonumber(Value);
			Max = tonumber(Max);

			if not Value or (Value == Bar.Value and (Max == nil or Max == Bar.Max)) then
				return;
			end;

			Bar.Value = Value;
			Bar.Max = Max or Bar.Max;

			Elevate();
			Bar:Display();
		end;

		function Bar:SetMax(Max)
			Bar:SetValue(Bar.Value, Max);
		end;

		function Bar:SetMin(Min)
			Min = tonumber(Min);

			if not Min or Min == Bar.Min then
				return;
			end;

			Bar.Min = Min;

			Elevate();
			Bar:Display();
		end;

		function Bar:SetText(Text)
			if Text ~= nil then
				Text = tostring(Text);
			end;

			if Text == CustomText then
				return;
			end;

			CustomText = Text;

			Elevate();
			Bar:Display();
		end;

		Bar:Display();
		Groupbox:AddBlank(Info.BlankSize or 6);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, BarOuter);

		if Idx ~= nil then
			Options[Idx] = Bar;
		end;

		return Bar;
	end;

	function Funcs:AddDropHistory(Idx, Info)
		Elevate();

		Info = type(Info) == 'table' and Info or {};

		local Groupbox = self;
		local Container = Groupbox.Container;
		local Max = math.max(math.floor(tonumber(Info.Max) or 50), 1);
		local CopyLimit = tonumber(Info.CopyLimit);
		local SaveFile = type(Info.SaveFile) == 'string' and Info.SaveFile ~= '' and Info.SaveFile or nil;
		local EntryHeight = Library.IsMobile and 36 or 32;
		local DetailLine = Info.DetailLine == true;
		local SubColor = Color3.fromRGB(150, 150, 150);

		local Box = {
			Entries = {};
			Max = Max;
			Title = type(Info.Title) == 'string' and Info.Title or nil;
			Type = 'DropHistory';
		};

		if Box.Title then
			Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Box.Title;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end;

		local ListOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, -4, 0, math.max(tonumber(Info.Height) or 160, 60));
			ZIndex = 5;
			Parent = Container;
		});

		Library:AddToRegistry(ListOuter, {
			BorderColor3 = 'Black';
		});

		local ListInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = ListOuter;
		});

		Library:AddToRegistry(ListInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Scroller = Library:Create('ScrollingFrame', {
			BackgroundTransparency = 1;
			BorderSizePixel = 0;
			BottomImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
			TopImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
			CanvasSize = UDim2.new(0, 0, 0, 0);
			ScrollBarImageColor3 = Library.AccentColor;
			ScrollBarThickness = Library.IsMobile and 6 or 3;
			ScrollingDirection = Enum.ScrollingDirection.Y;
			VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 7;
			Parent = ListInner;
		});

		Library:AddToRegistry(Scroller, {
			ScrollBarImageColor3 = 'AccentColor';
		});

		Library:Create('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = Scroller;
		});

		local EmptyLabel = Library:Create('TextLabel', {
			BackgroundTransparency = 1;
			Font = Library.Font;
			Size = UDim2.new(1, 0, 1, 0);
			Text = 'No drops yet';
			TextColor3 = SubColor;
			TextSize = 14;
			TextStrokeTransparency = 1;
			ZIndex = 8;
			Parent = ListInner;
		});

		if Library.IsMobile then
			local LastScroll = 0;

			Scroller:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
				Library.CanDrag = false;

				local Stamp = os.clock();
				LastScroll = Stamp;

				task.delay(0.15, function()
					if LastScroll == Stamp and not Library.PickerOpen then
						Library.CanDrag = true;
					end;
				end);
			end);
		end;

		local Rows = {};

		local GetKindColor = ResolveKindColor;

		local HasTips = false;

		local function Render()
			Elevate();

			if HasTips then
				Library:HideToolTip();
			end;

			HasTips = false;

			for _, Row in ipairs(Rows) do
				Row:Destroy();
			end;

			table.clear(Rows);

			local SubWidth = Scroller.AbsoluteWindowSize.X - 10;
			local _, TitleLine = Library:GetTextBounds('A', Library.Font, 14);

			TitleLine = math.max(TitleLine, 14);
			local CanvasHeight = 0;

			for Index, Entry in ipairs(Box.Entries) do
				local TitleHeight = 16;
				local TitleCut = false;
				local HasDetail = DetailLine and Entry.SubText ~= nil and Entry.SubText ~= '';

				if SubWidth > 0 then
					if DetailLine then
						local _, TextHeight = Library:GetTextBounds(Entry.Text, Library.Font, 14, Vector2.new(SubWidth, 1000));

						if TextHeight > TitleLine * 1.5 then
							TitleHeight = math.ceil(TitleLine * 2) + 2;
							TitleCut = TextHeight > TitleLine * 2.5;
						end;
					else
						TitleCut = Library:GetTextBounds(Entry.Text, Library.Font, 14) > SubWidth;
					end;
				end;

				local RowHeight = EntryHeight + (TitleHeight - 16) + (HasDetail and 14 or 0);

				CanvasHeight = CanvasHeight + RowHeight;

				local Row = Library:Create('Frame', {
					BackgroundTransparency = 1;
					LayoutOrder = Index;
					Size = UDim2.new(1, 0, 0, RowHeight);
					ZIndex = 8;
					Parent = Scroller;
				});

				Library:CreateLabel({
					Position = UDim2.fromOffset(6, 2);
					Size = UDim2.new(1, -10, 0, TitleHeight);
					Text = Entry.Text;
					TextSize = 14;
					TextTruncate = Enum.TextTruncate.AtEnd;
					TextWrapped = TitleHeight > 16;
					TextXAlignment = Enum.TextXAlignment.Left;
					TextYAlignment = TitleHeight > 16 and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center;
					ZIndex = 9;
					Parent = Row;
				});

				local Meta = FormatStamp(Entry.Time);

				if Entry.Tag and Entry.Tag ~= '' then
					Meta = Meta .. ' \u{00B7} ' .. Entry.Tag;
				end;

				local Sub = Meta;

				if DetailLine then
					Sub = Entry.SubText or '';

					Library:Create('TextLabel', {
						BackgroundTransparency = 1;
						Font = Library.Font;
						Position = UDim2.fromOffset(6, 2 + TitleHeight);
						Size = UDim2.new(1, -10, 0, 13);
						Text = Meta;
						TextColor3 = SubColor;
						TextSize = 13;
						TextStrokeTransparency = 1;
						TextTruncate = Enum.TextTruncate.AtEnd;
						TextXAlignment = Enum.TextXAlignment.Left;
						ZIndex = 9;
						Parent = Row;
					});
				elseif Entry.SubText and Entry.SubText ~= '' then
					Sub = Sub .. ' \u{00B7} ' .. Entry.SubText;
				end;

				if HasDetail or not DetailLine then
					Library:Create('TextLabel', {
						BackgroundTransparency = 1;
						Font = Library.Font;
						Position = UDim2.fromOffset(6, 2 + TitleHeight + (DetailLine and 14 or 0));
						Size = UDim2.new(1, -10, 0, 13);
						Text = Sub;
						TextColor3 = SubColor;
						TextSize = 13;
						TextStrokeTransparency = 1;
						TextTruncate = Enum.TextTruncate.AtEnd;
						TextXAlignment = Enum.TextXAlignment.Left;
						ZIndex = 9;
						Parent = Row;
					});
				end;

				local Tip = Entry.Tooltip;

				if not Tip and SubWidth > 0 then
					local Parts = {};

					if TitleCut then
						table.insert(Parts, Entry.Text);
					end;

					if DetailLine and Library:GetTextBounds(Meta, Library.Font, 13) > SubWidth then
						table.insert(Parts, Meta);
					end;

					if (HasDetail or not DetailLine) and Sub ~= '' and Library:GetTextBounds(Sub, Library.Font, 13) > SubWidth then
						table.insert(Parts, DetailLine and Entry.SubText or Sub);
					end;

					if #Parts > 0 then
						Tip = table.concat(Parts, '\n');
					end;
				end;

				if Tip then
					Library:AddToolTip(Tip, Row);
					HasTips = true;
				end;

				local KindColor, IsAccent = GetKindColor(Entry.Kind);

				if KindColor then
					local Bar = Library:Create('Frame', {
						BackgroundColor3 = KindColor;
						BorderSizePixel = 0;
						Position = UDim2.fromOffset(1, 2);
						Size = UDim2.new(0, 2, 1, -5);
						ZIndex = 9;
						Parent = Row;
					});

					if IsAccent then
						Library:AddToRegistry(Bar, {
							BackgroundColor3 = 'AccentColor';
						});
					end;
				end;

				if Index < #Box.Entries then
					local Line = Library:Create('Frame', {
						AnchorPoint = Vector2.new(0, 1);
						BackgroundColor3 = Library.OutlineColor;
						BorderSizePixel = 0;
						Position = UDim2.new(0, 4, 1, 0);
						Size = UDim2.new(1, -8, 0, 1);
						ZIndex = 9;
						Parent = Row;
					});

					Library:AddToRegistry(Line, {
						BackgroundColor3 = 'OutlineColor';
					});
				end;

				table.insert(Rows, Row);
			end;

			Scroller.CanvasSize = UDim2.fromOffset(0, CanvasHeight);
			EmptyLabel.Visible = #Box.Entries == 0;
		end;

		local function Save()
			if not SaveFile or not writefile then
				return;
			end;

			local List = {};

			for _, Entry in ipairs(Box.Entries) do
				table.insert(List, { Time = Entry.Time; Text = Entry.Text; SubText = Entry.SubText; Kind = Entry.Kind; Tooltip = Entry.Tooltip; Tag = Entry.Tag });
			end;

			local Success, Encoded = pcall(HttpService.JSONEncode, HttpService, List);

			if Success then
				EnsureFolder(SaveFile);
				pcall(writefile, SaveFile, Encoded);
			end;
		end;

		local function Load()
			if not SaveFile or not (isfile and readfile) then
				return;
			end;

			local Success, List = pcall(function()
				return isfile(SaveFile) and HttpService:JSONDecode(readfile(SaveFile)) or nil;
			end);

			if not Success or type(List) ~= 'table' then
				return;
			end;

			for _, Entry in ipairs(List) do
				if type(Entry) == 'table' and type(Entry.Text) == 'string' and tonumber(Entry.Time) then
					table.insert(Box.Entries, {
						Time = tonumber(Entry.Time);
						Text = Entry.Text;
						SubText = type(Entry.SubText) == 'string' and Entry.SubText or nil;
						Kind = type(Entry.Kind) == 'string' and Entry.Kind or nil;
						Tooltip = type(Entry.Tooltip) == 'string' and Entry.Tooltip ~= '' and Entry.Tooltip or nil;
						Tag = type(Entry.Tag) == 'string' and Entry.Tag ~= '' and Entry.Tag or nil;
					});
				end;

				if #Box.Entries >= Max then
					break;
				end;
			end;
		end;

		function Box:Refresh()
			Render();
		end;

		function Box:Add(Text, SubText, Kind, Tooltip, Tag)
			if type(Text) == 'table' then
				local Entry = Text;

				Text = Entry.Text;
				SubText = Entry.SubText;
				Kind = Entry.Kind or Entry.Color;
				Tooltip = Entry.Tooltip;
				Tag = Entry.Tag;
			end;

			if Tag ~= nil then
				Tag = tostring(Tag);

				if Tag == '' then
					Tag = nil;
				end;
			end;

			if Tooltip ~= nil then
				Tooltip = tostring(Tooltip);

				if Tooltip == '' then
					Tooltip = nil;
				end;
			end;

			if typeof(Kind) == 'Color3' then
				Kind = '#' .. Kind:ToHex();
			elseif type(Kind) ~= 'string' or Kind == '' then
				Kind = nil;
			end;

			local Entry = {
				Time = os.time();
				Text = tostring(Text == nil and '' or Text);
				SubText = SubText ~= nil and tostring(SubText) or nil;
				Kind = Kind;
				Tooltip = Tooltip;
				Tag = Tag;
			};

			table.insert(Box.Entries, 1, Entry);

			while #Box.Entries > Max do
				table.remove(Box.Entries);
			end;

			Render();
			Save();

			return Entry;
		end;

		function Box:Clear()
			table.clear(Box.Entries);

			Render();
			Save();
		end;

		function Box:GetText(Budget)
			local Lines = {};
			local Used = 0;

			local function Fits(Line)
				if not Budget then
					return true;
				end;

				local Add = #Line + (#Lines > 0 and 1 or 0);

				if #Lines > 0 and Used + Add > Budget then
					return false;
				end;

				Used = Used + Add;
				return true;
			end;

			if Box.Title then
				if Fits(Box.Title) then
					table.insert(Lines, Box.Title);
				end;
			end;

			for _, Entry in ipairs(Box.Entries) do
				local Line = FormatStamp(Entry.Time, true) .. ' | ' .. Entry.Text;

				if Entry.Tag and Entry.Tag ~= '' then
					Line = Line .. ' | ' .. Entry.Tag;
				end;

				if Entry.SubText and Entry.SubText ~= '' then
					Line = Line .. ' | ' .. Entry.SubText;
				end;

				if not Fits(Line) then
					break;
				end;

				table.insert(Lines, Line);
			end;

			if #Box.Entries == 0 then
				table.insert(Lines, 'No drops yet');
			end;

			return table.concat(Lines, '\n');
		end;

		function Box:Copy(Plain)
			local Text = Box:GetText(CopyLimit and (CopyLimit - (Plain and 0 or 8)) or nil);
			local Clipboard = setclipboard or toclipboard;

			if not Clipboard then
				Library:Notify('Your executor cannot copy to the clipboard', 3, nil, 'error');
				return false, Text;
			end;

			local Success = pcall(Clipboard, Plain and Text or '```\n' .. Text .. '\n```');

			Elevate();

			if not Success then
				Library:Notify('Failed to copy drops', 3, nil, 'error');
				return false, Text;
			end;

			Library:Notify('Copied drops', 3, nil, 'success');
			return true, Text;
		end;

		Load();
		Render();

		local RenderQueued = false;

		local function QueueRender()
			if RenderQueued or #Box.Entries == 0 then
				return;
			end;

			RenderQueued = true;

			task.defer(function()
				RenderQueued = false;

				if not Library.Unloaded then
					Render();
				end;
			end);
		end;

		Scroller:GetPropertyChangedSignal('AbsoluteSize'):Connect(QueueRender);
		Scroller:GetPropertyChangedSignal('AbsoluteWindowSize'):Connect(QueueRender);

		table.insert(DropHistories, Box);

		Groupbox:AddBlank(5);

		Groupbox:AddButton('Copy', function()
			Box:Copy();
		end):AddButton({
			Text = 'Clear',
			DoubleClick = true,
			Func = function()
				Box:Clear();
			end,
		});

		Library:Loop(60, function()
			if #Box.Entries > 0 and IsShown(Scroller) then
				Render();
			end;
		end);

		Groupbox:Resize();

		Box.Holder = ListOuter;

		if Idx ~= nil then
			Options[Idx] = Box;
		end;

		return Box;
	end;

	function Funcs:AddDropdown(Idx, Info)
		if Info.SpecialType == 'Player' then
			Info.Values = GetPlayersString();
			Info.AllowNull = true;
		elseif Info.SpecialType == 'Team' then
			Info.Values = GetTeamsString();
			Info.AllowNull = true;
		end;

		assert(Info.Values, 'AddDropdown: Missing dropdown value list.');
		assert(Info.AllowNull or Info.Default, 'AddDropdown: Missing default value. Pass `AllowNull` as true if this was intentional.')

		if (not Info.Text) then
			Info.Compact = true;
		end;

		local Dropdown = {
			Values = Info.Values;
			Value = Info.Multi and {};
			Multi = Info.Multi;
			Type = 'Dropdown';
			SpecialType = Info.SpecialType; 
			Callback = Info.Callback or function(Value) end;
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		local RelativeOffset = 0;

		if not Info.Compact then
			local DropdownLabel = Library:CreateLabel({
				Size = UDim2.new(1, 0, 0, 10);
				TextSize = 14;
				Text = Info.Text;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Bottom;
				ZIndex = 5;
				Parent = Container;
			});

			Groupbox:AddBlank(3);
		end

		for _, Element in next, Container:GetChildren() do
			if not Element:IsA('UIListLayout') then
				RelativeOffset = RelativeOffset + Element.Size.Y.Offset;
			end;
		end;

		local DropdownOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			Size = UDim2.new(1, -4, 0, Library.ElementHeight);
			ZIndex = 5;
			Parent = Container;
		});

		Library:AddToRegistry(DropdownOuter, {
			BorderColor3 = 'Black';
		});

		local DropdownInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 6;
			Parent = DropdownOuter;
		});

		Library:AddToRegistry(DropdownInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		Library:Create('UIGradient', {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
			});
			Rotation = 90;
			Parent = DropdownInner;
		});

		local DropdownArrow = Library:Create('ImageLabel', {
			AnchorPoint = Vector2.new(0, 0.5);
			BackgroundTransparency = 1;
			Position = UDim2.new(1, -16, 0.5, 0);
			Size = UDim2.new(0, 12, 0, 12);
			Image = 'http://www.roblox.com/asset/?id=6282522798';
			ZIndex = 8;
			Parent = DropdownInner;
		});

		local ItemList = Library:CreateLabel({
			Position = UDim2.new(0, 5, 0, 0);
			Size = UDim2.new(1, -23, 1, 0);
			TextSize = 14;
			Text = '--';
			TextXAlignment = Enum.TextXAlignment.Left;
			TextTruncate = Enum.TextTruncate.AtEnd;
			ZIndex = 7;
			Parent = DropdownInner;
		});

		Library:OnHighlight(DropdownOuter, DropdownOuter,
			{ BorderColor3 = 'AccentColor' },
			{ BorderColor3 = 'Black' }
		);

		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, DropdownOuter)
		end

		local MAX_DROPDOWN_ITEMS = 8;
		local ITEM_HEIGHT = Library.IsMobile and 26 or 20;
		local UsePicker = Library.IsMobile and Info.MobilePicker ~= false;
		local CurrentButtons = {};
		local SearchHeight = Info.Searchable and 24 or 0;
		local ActionsHeight = Info.Multi and 22 or 0;
		local HeaderHeight = SearchHeight + ActionsHeight;
		Dropdown.SearchText = '';

		local ListOuter = Library:Create('Frame', {
			BackgroundColor3 = Color3.new(0, 0, 0);
			BorderColor3 = Color3.new(0, 0, 0);
			ZIndex = 20;
			Visible = false;
			Parent = ScreenGui;
		});

		local function RecalculateListPosition()
			ListOuter.Position = UDim2.fromOffset(DropdownOuter.AbsolutePosition.X, DropdownOuter.AbsolutePosition.Y + DropdownOuter.Size.Y.Offset + 1);
		end;

		local function RecalculateListSize(YSize)
			local Y = YSize or math.clamp(#Dropdown.Values * ITEM_HEIGHT, 0, MAX_DROPDOWN_ITEMS * ITEM_HEIGHT) + 1 + HeaderHeight;
			ListOuter.Size = UDim2.fromOffset(DropdownOuter.AbsoluteSize.X + 0.5, Y)
		end;

		RecalculateListPosition();
		RecalculateListSize();

		DropdownOuter:GetPropertyChangedSignal('AbsolutePosition'):Connect(RecalculateListPosition);

		local ListInner = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			BorderMode = Enum.BorderMode.Inset;
			BorderSizePixel = 0;
			Size = UDim2.new(1, 0, 1, 0);
			ZIndex = 21;
			Parent = ListOuter;
		});

		Library:AddToRegistry(ListInner, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local Scrolling = Library:Create('ScrollingFrame', {
			BackgroundTransparency = 1;
			BorderSizePixel = 0;
			CanvasSize = UDim2.new(0, 0, 0, 0);
			Position = UDim2.fromOffset(0, HeaderHeight);
			Size = UDim2.new(1, 0, 1, -HeaderHeight);
			ZIndex = 21;
			Parent = ListInner;

			TopImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png',
			BottomImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png',

			ScrollBarThickness = Library.IsMobile and 6 or 3, 
			ScrollBarImageColor3 = Library.AccentColor,
		});

		Library:AddToRegistry(Scrolling, {
			ScrollBarImageColor3 = 'AccentColor'
		})

		if Info.Multi then
			local Actions = Library:Create('Frame', {
				BackgroundTransparency = 1;
				Position = UDim2.fromOffset(0, SearchHeight);
				Size = UDim2.new(1, 0, 0, ActionsHeight);
				ZIndex = 22;
				Parent = ListInner;
			});

			local function AddAction(Text, Index, Bool)
				local Label = Library:CreateLabel({
					Position = UDim2.new(Index * 0.5, 0, 0, 0);
					Size = UDim2.new(0.5, 0, 1, 0);
					Text = Text;
					TextSize = 13;
					ZIndex = 23;
					Parent = Actions;
				});

				Library:OnHighlight(Label, Label,
					{ TextColor3 = 'AccentColor' },
					{ TextColor3 = 'FontColor' }
				);

				Label.InputBegan:Connect(function(Input)
					if Input.UserInputType == Enum.UserInputType.MouseButton1 then
						Dropdown:SetMany(Dropdown:GetDisplayValues(), Bool);
					elseif Input.UserInputType == Enum.UserInputType.Touch then
						TrackTap(Input, nil, function()
							Dropdown:SetMany(Dropdown:GetDisplayValues(), Bool);
						end);
					end;
				end);
			end;

			AddAction('Select All', 0, true);
			AddAction('Clear', 1, false);
		end;

		local SearchBox;
		if Info.Searchable then
			local SearchOuter = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Library.OutlineColor;
				Position = UDim2.fromOffset(2, 2);
				Size = UDim2.new(1, -4, 0, SearchHeight - 4);
				ZIndex = 22;
				Parent = ListInner;
			});

			Library:AddToRegistry(SearchOuter, {
				BackgroundColor3 = 'BackgroundColor';
				BorderColor3 = 'OutlineColor';
			});

			SearchBox = Library:Create('TextBox', {
				BackgroundTransparency = 1;
				Position = UDim2.fromOffset(4, 0);
				Size = UDim2.new(1, -8, 1, 0);
				Font = Library.Font;
				PlaceholderColor3 = Color3.fromRGB(150, 150, 150);
				PlaceholderText = 'Search...';
				Text = '';
				TextColor3 = Library.FontColor;
				TextSize = 14;
				TextXAlignment = Enum.TextXAlignment.Left;
				ClearTextOnFocus = false;
				ZIndex = 23;
				Parent = SearchOuter;
			});

			Library:ApplyTextStroke(SearchBox);
			Library:AddToRegistry(SearchBox, {
				TextColor3 = 'FontColor';
			});

			SearchBox:GetPropertyChangedSignal('Text'):Connect(function()
				if SearchBox.Text == Dropdown.SearchText then
					return;
				end;

				Dropdown.SearchText = SearchBox.Text;
				Dropdown:BuildDropdownList();
				Scrolling.CanvasPosition = Vector2.zero;
			end);

			SearchBox.FocusLost:Connect(function(EnterPressed)
				if not EnterPressed or Info.Multi or Dropdown.SearchText == '' then
					return;
				end;

				local First = Dropdown:GetDisplayValues()[1];
				if First == nil then
					return;
				end;

				Dropdown.Value = First;
				Dropdown:BuildDropdownList();
				Dropdown:Display();

				Library:UpdateDependencyBoxes();
				Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
				Library:SafeCallback(Dropdown.Changed, Dropdown.Value);
				Library:AttemptSave();

				Dropdown:CloseDropdown();
			end);
		end;

		Library:Create('UIListLayout', {
			Padding = UDim.new(0, 0);
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = Scrolling;
		});

		function Dropdown:Display()
			local Values = Dropdown.Values;
			local Str = '';

			if Info.Multi then
				for Idx, Value in next, Values do
					if Dropdown.Value[Value] then
						Str = Str .. Value .. ', ';
					end;
				end;

				Str = Str:sub(1, #Str - 2);
			else
				Str = Dropdown.Value or '';
			end;

			ItemList.Text = (Str == '' and '--' or Str);
		end;

		function Dropdown:GetActiveValues()
			if Info.Multi then
				local T = {};

				for Value, Bool in next, Dropdown.Value do
					table.insert(T, Value);
				end;

				return T;
			else
				return Dropdown.Value and 1 or 0;
			end;
		end;

		function Dropdown:GetDisplayValues()
			if SearchBox and Dropdown.SearchText ~= '' then
				return Library:FuzzyFilter(Dropdown.SearchText, Dropdown.Values);
			end;
			return Dropdown.Values;
		end;

		function Dropdown:IsValueSelected(Value)
			if Info.Multi then
				return Dropdown.Value[Value] == true;
			end;

			return Dropdown.Value == Value;
		end;

		local function CommitChange()
			for _, Button in next, CurrentButtons do
				Button:UpdateButton();
			end;

			Dropdown:Display();

			if MobilePicker.Owner == Dropdown then
				MobilePicker:UpdateRows();
			end;

			Library:AttemptSave();
			Library:UpdateDependencyBoxes();
			Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
			Library:SafeCallback(Dropdown.Changed, Dropdown.Value);

			Library:AttemptSave();
		end;

		function Dropdown:SetMany(Values, Bool)
			if not Info.Multi then
				return;
			end;

			for _, Value in next, Values do
				Dropdown.Value[Value] = Bool and true or nil;
			end;

			CommitChange();
		end;

		function Dropdown:SelectValue(Value)
			local Try = not Dropdown:IsValueSelected(Value);

			if Dropdown:GetActiveValues() == 1 and (not Try) and (not Info.AllowNull) then
				return;
			end;

			if Info.Multi then
				Dropdown.Value[Value] = Try or nil;
			else
				Dropdown.Value = Try and Value or nil;
			end;

			CommitChange();
		end;

		local ListDirty = true;

		local function RebuildList()
			ListDirty = false;

			local Values = Dropdown:GetDisplayValues();
			local Buttons = {};
			CurrentButtons = Buttons;

			for _, Element in next, Scrolling:GetChildren() do
				if not Element:IsA('UIListLayout') then
					Element:Destroy();
				end;
			end;

			local Count = 0;
			for Idx, Value in next, Values do
				local Table = {};

				Count = Count + 1;

				local Button = Library:Create('Frame', {
					BackgroundColor3 = Library.MainColor;
					BorderColor3 = Library.OutlineColor;
					BorderMode = Enum.BorderMode.Middle;
					Size = UDim2.new(1, -1, 0, ITEM_HEIGHT);
					ZIndex = 23;
					Active = true,
					Parent = Scrolling;
				});

				Library:AddToRegistry(Button, {
					BackgroundColor3 = 'MainColor';
					BorderColor3 = 'OutlineColor';
				});

				local ButtonLabel = Library:CreateLabel({
					Active = false;
					Size = UDim2.new(1, -6, 1, 0);
					Position = UDim2.new(0, 6, 0, 0);
					TextSize = 14;
					Text = Value;
					TextXAlignment = Enum.TextXAlignment.Left;
					ZIndex = 25;
					Parent = Button;
				});

				Library:OnHighlight(Button, Button,
					{ BorderColor3 = 'AccentColor', ZIndex = 24 },
					{ BorderColor3 = 'OutlineColor', ZIndex = 23 }
				);

				local Selected;

				function Table:UpdateButton()
					if Info.Multi then
						Selected = Dropdown.Value[Value];
					else
						Selected = Dropdown.Value == Value;
					end;

					ButtonLabel.TextColor3 = Selected and Library.AccentColor or Library.FontColor;
					Library.RegistryMap[ButtonLabel].Properties.TextColor3 = Selected and 'AccentColor' or 'FontColor';
				end;

				ButtonLabel.InputBegan:Connect(function(Input)
					if Input.UserInputType == Enum.UserInputType.MouseButton1 then
						Dropdown:SelectValue(Value);
					elseif Input.UserInputType == Enum.UserInputType.Touch then
						TrackTap(Input, Scrolling, function()
							if ListOuter.Visible then
								Dropdown:SelectValue(Value);
							end;
						end);
					end;
				end);

				Table:UpdateButton();

				Buttons[Button] = Table;
			end;

			Scrolling.CanvasSize = UDim2.fromOffset(0, (Count * ITEM_HEIGHT) + 1);

			Scrolling.Visible = false;
			Scrolling.Visible = true;

			local Y = math.clamp(Count * ITEM_HEIGHT, 0, MAX_DROPDOWN_ITEMS * ITEM_HEIGHT) + 1 + HeaderHeight;
			RecalculateListSize(Y);
		end;

		function Dropdown:BuildDropdownList()
			Dropdown:Display();

			if ListOuter.Visible then
				RebuildList();
			else
				ListDirty = true;
			end;

			if MobilePicker.Owner == Dropdown then
				MobilePicker:Refresh();
			end;
		end;

		function Dropdown:SetValues(NewValues)
			if NewValues then
				Dropdown.Values = NewValues;
			end;

			local Pruned = false;

			if Info.Multi then
				for Value in next, Dropdown.Value do
					if not table.find(Dropdown.Values, Value) then
						Dropdown.Value[Value] = nil;
						Pruned = true;
					end;
				end;
			elseif Dropdown.Value ~= nil and not table.find(Dropdown.Values, Dropdown.Value) then
				Dropdown.Value = nil;
				Pruned = true;
			end;

			Dropdown:BuildDropdownList();

			if Pruned then
				Library:UpdateDependencyBoxes();
				Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
				Library:SafeCallback(Dropdown.Changed, Dropdown.Value);
			end;
		end;

		function Dropdown:OpenDropdown()
			if UsePicker then
				DropdownArrow.Rotation = 180;
				MobilePicker:Open(Dropdown, Info.Text or tostring(Idx), function()
					DropdownArrow.Rotation = 0;
				end);
				return;
			end;

			if Library.IsMobile then
				Library.CanDrag = false;
			end;

			ListOuter.Visible = true;
			Library.OpenedFrames[ListOuter] = true;
			DropdownArrow.Rotation = 180;

			if SearchBox then
				if Dropdown.SearchText ~= '' then
					ListDirty = true;
				end;

				Dropdown.SearchText = '';
				SearchBox.Text = '';
				if not Library.IsMobile then
					task.defer(function()
						if ListOuter.Visible then
							SearchBox:CaptureFocus();
						end;
					end);
				end;
			end;

			if ListDirty then
				RebuildList();
			else
				RecalculateListSize();
			end;
		end;

		function Dropdown:CloseDropdown()
			if MobilePicker.Owner == Dropdown then
				MobilePicker:Close();
			end;

			if not ListOuter.Visible then
				return;
			end;

			if Library.IsMobile then
				Library.CanDrag = true;
			end;

			ListOuter.Visible = false;
			Library.OpenedFrames[ListOuter] = nil;
			DropdownArrow.Rotation = 0;

			if SearchBox and SearchBox:IsFocused() then
				SearchBox:ReleaseFocus();
			end;
		end;

		function Dropdown:OnChanged(Func)
			local Connection = AddListener(Dropdown, 'Changed', Func);
			Func(Dropdown.Value);
			return Connection;
		end;

		function Dropdown:SetValue(Val)
			if Dropdown.Multi then
				local nTable = {};

				for Value, Bool in next, (type(Val) == 'table' and Val or {}) do
					if Bool and table.find(Dropdown.Values, Value) then
						nTable[Value] = true
					end;
				end;

				Dropdown.Value = nTable;
			else
				if (not Val) then
					Dropdown.Value = nil;
				elseif table.find(Dropdown.Values, Val) then
					Dropdown.Value = Val;
				end;
			end;

			Dropdown:BuildDropdownList();

			Library:UpdateDependencyBoxes();
			Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
			Library:SafeCallback(Dropdown.Changed, Dropdown.Value);
		end;

		local function ToggleList()
			if ListOuter.Visible or MobilePicker.Owner == Dropdown then
				Dropdown:CloseDropdown();
			else
				Dropdown:OpenDropdown();
			end;
		end;

		DropdownOuter.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				ToggleList();
			elseif Input.UserInputType == Enum.UserInputType.Touch then
				TrackTap(Input, DropdownOuter:FindFirstAncestorWhichIsA('ScrollingFrame'), ToggleList);
			end;
		end);

		Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
			if not ListOuter.Visible then
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				local AbsPos, AbsSize = ListOuter.AbsolutePosition, ListOuter.AbsoluteSize;
				local PointerX, PointerY = GetPointerPosition(Input);

				if PointerX < AbsPos.X or PointerX > AbsPos.X + AbsSize.X
					or PointerY < (AbsPos.Y - Library.ElementHeight - 1) or PointerY > AbsPos.Y + AbsSize.Y then

					Dropdown:CloseDropdown();
				end;
			end;
		end));

		Dropdown:BuildDropdownList();
		Dropdown:Display();

		local Defaults = {}

		if type(Info.Default) == 'string' then
			local Idx = table.find(Dropdown.Values, Info.Default)
			if Idx then
				table.insert(Defaults, Idx)
			end
		elseif type(Info.Default) == 'table' then
			for _, Value in next, Info.Default do
				local Idx = table.find(Dropdown.Values, Value)
				if Idx then
					table.insert(Defaults, Idx)
				end
			end
		elseif type(Info.Default) == 'number' and Dropdown.Values[Info.Default] ~= nil then
			table.insert(Defaults, Info.Default)
		end

		if next(Defaults) then
			for i = 1, #Defaults do
				local Index = Defaults[i]
				if Info.Multi then
					Dropdown.Value[Dropdown.Values[Index]] = true
				else
					Dropdown.Value = Dropdown.Values[Index];
				end

				if (not Info.Multi) then break end
			end

			Dropdown:BuildDropdownList();
			Dropdown:Display();
		end

		Groupbox:AddBlank(Info.BlankSize or 5);
		Groupbox:Resize();

		RegisterSearch(Groupbox, Info.Text, DropdownOuter);

		Options[Idx] = Dropdown;

		return Dropdown;
	end;

	function Funcs:AddDependencyBox()
		local Depbox = {
			Dependencies = {};
		};

		local Groupbox = self;
		local Container = Groupbox.Container;

		local Holder = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, 0, 0, 0);
			Visible = false;
			Parent = Container;
		});

		local Frame = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, 0, 1, 0);
			Visible = true;
			Parent = Holder;
		});

		local Layout = Library:Create('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = Frame;
		});

		function Depbox:Resize()
			Holder.Size = UDim2.new(1, 0, 0, Layout.AbsoluteContentSize.Y);
			Groupbox:Resize();
		end;

		Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
			Depbox:Resize();
		end);

		Holder:GetPropertyChangedSignal('Visible'):Connect(function()
			Depbox:Resize();
		end);

		function Depbox:Update()
			local Shown = true;

			for _, Dependency in next, Depbox.Dependencies do
				local Elem = Dependency[1];
				local Value = Dependency[2];

				if if Elem.Multi then not table.find(Elem:GetActiveValues(), Value) else Elem.Value ~= Value then
					Shown = false;
					break;
				end;
			end;

			if Holder.Visible ~= Shown then
				Holder.Visible = Shown;
			end;
		end;

		function Depbox:SetupDependencies(Dependencies)
			for _, Dependency in next, Dependencies do
				assert(type(Dependency) == 'table', 'SetupDependencies: Dependency is not of type `table`.');
				assert(Dependency[1], 'SetupDependencies: Dependency is missing element argument.');
				assert(Dependency[2] ~= nil, 'SetupDependencies: Dependency is missing value argument.');
			end;

			Depbox.Dependencies = Dependencies;
			Depbox:Update();
		end;

		Depbox.Container = Frame;
		Depbox.SearchParent = Groupbox;
		Depbox.SearchHolder = Holder;

		setmetatable(Depbox, BaseGroupbox);

		table.insert(Library.DependencyBoxes, Depbox);

		return Depbox;
	end;

	BaseGroupbox.__index = Funcs;
	BaseGroupbox.__namecall = function(Table, Key, ...)
		return Funcs[Key](...);
	end;
end;

do
	Library.NotificationArea = Library:Create('Frame', {
		BackgroundTransparency = 1;
		Position = UDim2.new(0, 0, 0, 40);
		Size = UDim2.new(0, 300, 0, 200);
		ZIndex = 100;
		Parent = ScreenGui;
	});

	Library.NotificationLayout = Library:Create('UIListLayout', {
		Padding = UDim.new(0, 4);
		FillDirection = Enum.FillDirection.Vertical;
		SortOrder = Enum.SortOrder.LayoutOrder;
		Parent = Library.NotificationArea;
	});

	local WatermarkOuter = Library:Create('Frame', {
		AnchorPoint = Vector2.new(0.5, 0);
		BorderColor3 = Color3.new(0, 0, 0);
		Position = UDim2.new(0.5, 0, 0, 10);
		Size = UDim2.new(0, 213, 0, 20);
		ZIndex = 200;
		Visible = false;
		Parent = ScreenGui;
	});

	local WatermarkInner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.AccentColor;
		BorderMode = Enum.BorderMode.Inset;
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 201;
		Parent = WatermarkOuter;
	});

	Library:AddToRegistry(WatermarkInner, {
		BorderColor3 = 'AccentColor';
	});

	local InnerFrame = Library:Create('Frame', {
		BackgroundColor3 = Color3.new(1, 1, 1);
		BorderSizePixel = 0;
		Position = UDim2.new(0, 1, 0, 1);
		Size = UDim2.new(1, -2, 1, -2);
		ZIndex = 202;
		Parent = WatermarkInner;
	});

	local Gradient = Library:Create('UIGradient', {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
			ColorSequenceKeypoint.new(1, Library.MainColor),
		});
		Rotation = -90;
		Parent = InnerFrame;
	});

	Library:AddToRegistry(Gradient, {
		Color = function()
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
				ColorSequenceKeypoint.new(1, Library.MainColor),
			});
		end
	});

	local WatermarkLabel = Library:CreateLabel({
		Position = UDim2.new(0, 5, 0, 0);
		Size = UDim2.new(1, -4, 1, 0);
		TextSize = 14;
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 203;
		Parent = InnerFrame;
	});

	Library.Watermark = WatermarkOuter;
	Library.WatermarkText = WatermarkLabel;
	Library:MakeDraggable(Library.Watermark);

	local KeybindOuter = Library:Create('Frame', {
		AnchorPoint = Vector2.new(0, 0.5);
		BorderColor3 = Color3.new(0, 0, 0);
		Position = UDim2.new(0, 10, 0.5, 0);
		Size = UDim2.new(0, 210, 0, 20);
		Visible = false;
		ZIndex = 100;
		Parent = ScreenGui;
	});

	local KeybindInner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.OutlineColor;
		BorderMode = Enum.BorderMode.Inset;
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 101;
		Parent = KeybindOuter;
	});

	Library:AddToRegistry(KeybindInner, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'OutlineColor';
	}, true);

	local ColorFrame = Library:Create('Frame', {
		BackgroundColor3 = Library.AccentColor;
		BorderSizePixel = 0;
		Size = UDim2.new(1, 0, 0, 2);
		ZIndex = 102;
		Parent = KeybindInner;
	});

	Library:AddToRegistry(ColorFrame, {
		BackgroundColor3 = 'AccentColor';
	}, true);

	local KeybindLabel = Library:CreateLabel({
		Size = UDim2.new(1, 0, 0, 20);
		Position = UDim2.fromOffset(5, 2),
		TextXAlignment = Enum.TextXAlignment.Left,

		Text = 'Keybinds';
		ZIndex = 104;
		Parent = KeybindInner;
	});
	local KeybindContainer = Library:Create('Frame', {
		BackgroundTransparency = 1;
		Size = UDim2.new(1, 0, 1, -20);
		Position = UDim2.new(0, 0, 0, 20);
		ZIndex = 1;
		Parent = KeybindInner;
	});

	Library:Create('UIListLayout', {
		FillDirection = Enum.FillDirection.Vertical;
		SortOrder = Enum.SortOrder.LayoutOrder;
		Parent = KeybindContainer;
	});

	Library:Create('UIPadding', {
		PaddingLeft = UDim.new(0, 5),
		Parent = KeybindContainer,
	})

	Library.KeybindFrame = KeybindOuter;
	Library.KeybindContainer = KeybindContainer;
	Library:MakeDraggable(KeybindOuter);
end;

function Library:SetWatermarkVisibility(Bool)
	Elevate();
	Library.Watermark.Visible = Bool;
end;

Library.NotifyTimestamps = true;
Library.NotifyTimeColor = Color3.fromRGB(200, 200, 200);
Library.NotifyTimeSeparator = ' | ';
Library.NotifyMax = 6;
Library.NotifyMerge = true;
Library.NotifyColors = {
	success = Color3.fromRGB(80, 200, 120);
	warning = Color3.fromRGB(255, 190, 60);
	error = Color3.fromRGB(255, 70, 70);
	info = Color3.fromRGB(90, 160, 255);
};
Library.GroupboxCollapse = true;
Library.GroupboxTitleAlign = 'Left';
Library.DisabledColor = Color3.fromRGB(110, 110, 120);

Library.DockFade = true;
Library.DockFadeDelay = 4;
Library.DockFadeTransparency = 0.6;

local function getTime()
	if getgenv().getTime then
		return getgenv().getTime();
	end;
	local t = os.date('*t');
	local hour = t.hour % 12;
	if hour == 0 then
		hour = 12;
	end;
	return string.format('%d:%02d %s', hour, t.min, t.hour >= 12 and 'PM' or 'AM');
end;

local function escapeRich(Str)
	return (Str:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'));
end;

local KeyedNotifications = {};
local NotifyCooldowns = {};

local function StampNotifyText(Text)
	local DisplayText = escapeRich(Text);

	if Library.NotifyTimestamps then
		local Stamp = getTime();
		Stamp = Stamp .. Library.NotifyTimeSeparator;
		Text = Stamp .. Text;
		DisplayText = string.format('<font color="#%s">%s</font>%s', Library.NotifyTimeColor:ToHex(), escapeRich(Stamp), DisplayText);
	end;

	return Text, DisplayText;
end;

local ActiveNotifications = {};

Library.NotifySide = 'TopLeft';

local NotifySides = {
	left = 'TopLeft';
	right = 'TopRight';
	topleft = 'TopLeft';
	topright = 'TopRight';
	bottomleft = 'BottomLeft';
	bottomright = 'BottomRight';
};

local AppliedNotifySide = nil;

local function ApplyNotifySide()
	local Side = NotifySides[tostring(Library.NotifySide):lower()] or 'TopLeft';

	if Side == AppliedNotifySide then
		return;
	end;

	Elevate();

	AppliedNotifySide = Side;
	Library.NotifySide = Side;

	local Right = Side:find('Right') ~= nil;
	local Bottom = Side:find('Bottom') ~= nil;
	local Area = Library.NotificationArea;
	local Layout = Library.NotificationLayout;

	Area.AnchorPoint = Vector2.new(Right and 1 or 0, Bottom and 1 or 0);
	Area.Position = UDim2.new(Right and 1 or 0, Right and -2 or 0, Bottom and 1 or 0, Bottom and -10 or 40);
	Layout.HorizontalAlignment = Right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left;
	Layout.VerticalAlignment = Bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top;
end;

function Library:SetNotifySide(Side)
	Library.NotifySide = Side;
	ApplyNotifySide();

	return Library.NotifySide;
end;

function Library:Notify(Text, Time, SoundId, Kind)
	if Library.Unloaded then
		return { Close = function() end };
	end;

	Elevate();
	ApplyNotifySide();

	local Key, Cooldown = nil, nil;
	local Merge = Library.NotifyMerge ~= false;

	if type(Text) == 'table' then
		local Info = Text;
		Text = Info.Text;
		Time = Info.Time or Time;
		SoundId = Info.SoundId or SoundId;
		Kind = Info.Type or Info.Kind or Kind;
		Key = Info.Key;
		Cooldown = tonumber(Info.Cooldown);

		if Info.Merge ~= nil then
			Merge = Info.Merge ~= false;
		end;
	end;

	if Key ~= nil then
		local Live = KeyedNotifications[Key];

		if Live then
			Live.SetText(Text);

			local Duration = tonumber(Time);

			if Live.Expire and (Duration == nil or Duration > 0) then
				Live.Expire = os.clock() + (Duration or 5);
			end;

			return Live.Handle;
		end;

		local Last = NotifyCooldowns[Key];

		if Cooldown and Last and os.clock() - Last < Cooldown then
			return { Close = function() end; SetText = function() end; Skipped = true };
		end;

		NotifyCooldowns[Key] = os.clock();
	end;

	local KindColor, KindIsAccent = ResolveKindColor(Kind);

	if KindIsAccent then
		KindColor = nil;
	end;

	Text = tostring(Text);
	if Text:lower():find('to hide', 1, true) then
		Library.HideNotified = true;
	end;

	local MergeKey = nil;

	if Merge and Key == nil and typeof(Time) ~= 'Instance' and not (type(Time) == 'number' and Time <= 0) then
		MergeKey = Text .. '\0' .. tostring(Kind);

		for _, Item in ipairs(ActiveNotifications) do
			if Item.MergeKey == MergeKey then
				Item.Count = Item.Count + 1;
				Item.SetText(Text .. ' (x' .. Item.Count .. ')');

				if Item.Expire then
					Item.Expire = os.clock() + (tonumber(Time) or 5);
				end;

				return Item.Handle;
			end;
		end;
	end;

	local DisplayText;
	Text, DisplayText = StampNotifyText(Text);

	local ScreenX = ScreenGui.AbsoluteSize.X;
	local MaxSize = Vector2.new(ScreenX > 0 and ScreenX - 24 or 1920, 1080);
	local XSize, YSize = Library:GetTextBounds(Text, Library.Font, 14, MaxSize);

	YSize = YSize + 7
	Elevate();
	local NotifyOuter = Library:Create('Frame', {
		BorderColor3 = Color3.new(0, 0, 0);
		Position = UDim2.new(0, 100, 0, 10);
		Size = UDim2.new(0, 0, 0, YSize);
		ClipsDescendants = true;
		ZIndex = 100;
		Parent = Library.NotificationArea;
	});

	local NotifyInner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.OutlineColor;
		BorderMode = Enum.BorderMode.Inset;
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 101;
		Parent = NotifyOuter;
	});

	Library:AddToRegistry(NotifyInner, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'OutlineColor';
	}, true);

	local InnerFrame = Library:Create('Frame', {
		BackgroundColor3 = Color3.new(1, 1, 1);
		BorderSizePixel = 0;
		Position = UDim2.new(0, 1, 0, 1);
		Size = UDim2.new(1, -2, 1, -2);
		ZIndex = 102;
		Parent = NotifyInner;
	});

	local Gradient = Library:Create('UIGradient', {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
			ColorSequenceKeypoint.new(1, Library.MainColor),
		});
		Rotation = -90;
		Parent = InnerFrame;
	});

	Library:AddToRegistry(Gradient, {
		Color = function()
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
				ColorSequenceKeypoint.new(1, Library.MainColor),
			});
		end
	});

	local NotifyLabel = Library:CreateLabel({
		Position = UDim2.new(0, 4, 0, 0);
		Size = UDim2.new(0, XSize + 4, 1, 0);
		Text = DisplayText;
		TextWrapped = true;
		RichText = true;
		TextXAlignment = Enum.TextXAlignment.Left;
		TextSize = 14;
		ZIndex = 103;
		Parent = InnerFrame;
	});

	local LeftColor = Library:Create('Frame', {
		BackgroundColor3 = KindColor or Library.AccentColor;
		BorderSizePixel = 0;
		Position = UDim2.new(0, -1, 0, -1);
		Size = UDim2.new(0, 3, 1, 2);
		ZIndex = 104;
		Parent = NotifyOuter;
	});

	if not KindColor then
		Library:AddToRegistry(LeftColor, {
			BackgroundColor3 = 'AccentColor';
		}, true);
	end;

	if SoundId then
		Library:Create('Sound', {
			SoundId = "rbxassetid://" .. tostring(SoundId):gsub("rbxassetid://", "");
			Volume = 3;
			PlayOnRemove = true;
			Parent = cloneref(game:GetService('SoundService'));
		}):Destroy();
	end

	pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 8 + 4, 0, YSize), 'Out', 'Quad', 0.4, true);

	local Entry = { Sticky = typeof(Time) == 'Instance' or (type(Time) == 'number' and Time <= 0); MergeKey = MergeKey; Count = 1 };
	local Closed = false;
	local function Close(Instant)
		if Closed then
			return;
		end;
		Closed = true;

		local Index = table.find(ActiveNotifications, Entry);
		if Index then
			table.remove(ActiveNotifications, Index);
		end;

		if Key ~= nil and KeyedNotifications[Key] == Entry then
			KeyedNotifications[Key] = nil;
		end;

		Elevate();

		if Instant == true then
			NotifyOuter:Destroy();
			return;
		end;

		pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), 'Out', 'Quad', 0.4, true);
		task.delay(0.4, function()
			Elevate();
			NotifyOuter:Destroy();
		end);
	end;

	local Dismiss = Library:Create('TextButton', {
		BackgroundTransparency = 1;
		Text = '';
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 105;
		Parent = NotifyOuter;
	});
	Dismiss.MouseButton1Click:Connect(function()
		if Key ~= nil then
			NotifyCooldowns[Key] = os.clock();
		end;

		Close();
	end);

	local function SetText(NewText)
		if Closed then
			return;
		end;

		local Full, Display = StampNotifyText(tostring(NewText));

		Elevate();

		if NotifyLabel.Text == Display then
			return;
		end;

		XSize, YSize = Library:GetTextBounds(Full, Library.Font, 14, MaxSize);
		YSize = YSize + 7;
		NotifyLabel.Size = UDim2.new(0, XSize + 4, 1, 0);
		NotifyLabel.Text = Display;
		pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 8 + 4, 0, YSize), 'Out', 'Quad', 0.2, true);
	end;

	Entry.Close = Close;
	Entry.SetText = SetText;
	Entry.Handle = { Close = Close; SetText = SetText };
	table.insert(ActiveNotifications, Entry);

	if Key ~= nil then
		KeyedNotifications[Key] = Entry;
	end;

	local Max = tonumber(Library.NotifyMax) or 6;
	if Max >= 1 then
		local Loose = {};

		for _, Item in ipairs(ActiveNotifications) do
			if not Item.Sticky then
				table.insert(Loose, Item);
			end;
		end;

		for Index = 1, #Loose - Max do
			Loose[Index].Close(true);
		end;
	end;

	task.spawn(function()
		if typeof(Time) == 'Instance' then
			Time.Destroying:Wait();
		elseif type(Time) == 'number' and Time <= 0 then
			return;
		else
			Entry.Expire = os.clock() + (tonumber(Time) or 5);

			while not Library.Unloaded do
				local Left = Entry.Expire - os.clock();

				if Left <= 0 then
					break;
				end;

				task.wait(math.min(Left, 0.25));
			end;
		end;
		Close();
	end);

	return Entry.Handle;
end;

Library.StartTime = os.clock();

local FramesThisSecond = 0;
local CurrentFPS = 0;
local FPSClock = os.clock();
Library:GiveSignal(RunService.RenderStepped:Connect(function()
	FramesThisSecond = FramesThisSecond + 1;
	local Now = os.clock();
	if Now - FPSClock >= 1 then
		CurrentFPS = math.floor(FramesThisSecond / (Now - FPSClock) + 0.5);
		FramesThisSecond = 0;
		FPSClock = Now;
	end;
end));

local function FormatElapsed(Seconds)
	Seconds = math.floor(Seconds);
	local Hours = math.floor(Seconds / 3600);
	local Minutes = math.floor(Seconds % 3600 / 60);
	local Secs = Seconds % 60;
	if Hours > 0 then
		return string.format('%d:%02d:%02d', Hours, Minutes, Secs);
	end;
	return string.format('%d:%02d', Minutes, Secs);
end;

local function GetPing()
	local Success, Ping = pcall(function()
		return LocalPlayer:GetNetworkPing();
	end);
	return Success and math.floor(Ping * 1000 + 0.5) or 0;
end;

Library.WatermarkTokens = {
	time = getTime,
	fps = function()
		return CurrentFPS;
	end,
	ping = GetPing,
	elapsed = function()
		return FormatElapsed(os.clock() - Library.StartTime);
	end,
};

local WatermarkTemplate = nil;

local function ApplyWatermarkText(Text)
	Elevate();
	local X, Y = Library:GetTextBounds(Text, Library.Font, 14);
	Library.Watermark.Size = UDim2.new(0, X + 15, 0, (Y * 1.5) + 3);
	Library.WatermarkText.Text = Text;
end;

local function FormatWatermark(Template)
	return (Template:gsub('{(%w+)}', function(Key)
		local Token = Library.WatermarkTokens[Key];
		if not Token then
			return nil;
		end;
		local Success, Value = pcall(Token);
		Elevate();
		return Success and tostring(Value) or '?';
	end));
end;

function Library:SetWatermark(Text)
	Text = tostring(Text);
	if Text:find('{%w+}') then
		WatermarkTemplate = Text;
		ApplyWatermarkText(FormatWatermark(Text));
	else
		WatermarkTemplate = nil;
		ApplyWatermarkText(Text);
	end;
	Library:SetWatermarkVisibility(true);
end;

Library.WatermarkTopOffset = 10;

local WatermarkFile = nil;

local function GetDefaultWatermarkPosition()
	local Success, Inset = pcall(function()
		return GuiService:GetGuiInset();
	end);
	local InsetY = Success and typeof(Inset) == 'Vector2' and Inset.Y or 0;
	return UDim2.new(0.5, 0, 0, Library.WatermarkTopOffset - InsetY);
end;

local function SetWatermarkPosition(Position)
	Library.Watermark.AnchorPoint = Vector2.new(0.5, 0);
	Library.Watermark.Position = Position;
end;

local function SaveWatermarkPosition()
	if not WatermarkFile or not writefile then
		return;
	end;
	local Screen = ScreenGui.AbsoluteSize;
	if Screen.X <= 0 or Screen.Y <= 0 then
		return;
	end;
	local Watermark = Library.Watermark;
	local X = (Watermark.AbsolutePosition.X + Watermark.AbsoluteSize.X * 0.5) / Screen.X;
	local Y = Watermark.AbsolutePosition.Y / Screen.Y;
	pcall(writefile, WatermarkFile, string.format('%.4f,%.4f', X, Y));
end;

local function LoadWatermarkPosition()
	if WatermarkFile and isfile and readfile and isfile(WatermarkFile) then
		local X, Y = readfile(WatermarkFile):match('^(%-?[%d%.]+),(%-?[%d%.]+)$');
		X, Y = tonumber(X), tonumber(Y);
		if X and Y then
			SetWatermarkPosition(UDim2.new(math.clamp(X, 0, 1), 0, math.clamp(Y, -0.1, 0.95), 0));
			return true;
		end;
	end;
	SetWatermarkPosition(GetDefaultWatermarkPosition());
	return false;
end;

local UISettingsFile = nil;
local UISettings = { LockUI = false; SideHidden = false };

local function ApplyUISettings()
	Library.CantDragForced = UISettings.LockUI == true;
	if Library.LockUILabel then
		Library.LockUILabel.Text = Library.CantDragForced and 'Unlock UI' or 'Lock UI';
	end;
	if Library.ApplySideDock then
		Library.ApplySideDock();
	end;
	if Library.ApplyStatsPanels then
		Library.ApplyStatsPanels();
	end;
	if Library.MenuKeybindPicker and UISettings.MenuKeybind and Library.MenuKeybindPicker.Value ~= UISettings.MenuKeybind then
		Library.MenuKeybindPicker:SetValue({ UISettings.MenuKeybind, Library.MenuKeybindPicker.Mode or 'Toggle' });
	end;
end;

local function SaveUISettings()
	if not UISettingsFile or not writefile then
		return;
	end;
	EnsureFolder(UISettingsFile);
	pcall(writefile, UISettingsFile, HttpService:JSONEncode(UISettings));
end;

function Library:SetUISettingsFile(Path)
	UISettingsFile = Path;
	if Path and isfile and readfile and isfile(Path) then
		local Success, Data = pcall(function()
			return HttpService:JSONDecode(readfile(Path));
		end);
		if Success and type(Data) == 'table' then
			UISettings.LockUI = Data.LockUI == true;
			UISettings.SideHidden = Data.SideHidden == true;
			UISettings.MenuKeybind = type(Data.MenuKeybind) == 'string' and Data.MenuKeybind or nil;
			UISettings.DockX = type(Data.DockX) == 'number' and math.clamp(Data.DockX, 0, 1) or nil;
			UISettings.DockY = type(Data.DockY) == 'number' and math.clamp(Data.DockY, 0, 1) or nil;
			UISettings.MenuHidden = Data.MenuHidden == true or nil;
			UISettings.Stats = nil;

			if type(Data.Stats) == 'table' then
				local Stats = {};

				for Key, Saved in next, Data.Stats do
					if type(Key) == 'string' and type(Saved) == 'table' then
						Stats[Key] = {
							X = type(Saved.X) == 'number' and math.clamp(Saved.X, 0, 1) or nil;
							Y = type(Saved.Y) == 'number' and math.clamp(Saved.Y, 0, 1) or nil;
							Collapsed = Saved.Collapsed == true or nil;
						};
					end;
				end;

				UISettings.Stats = Stats;
			end;
		end;
	end;
	ApplyUISettings();
	if Library.ResolveMenuState then
		task.defer(Library.ResolveMenuState);
	end;
end;

function Library:AddMenuKeybind(Groupbox, Info)
	if Library.IsMobile then
		return nil;
	end;

	Info = Info or {};

	local Idx = Info.Idx or 'MenuKeybind';

	Groupbox:AddLabel(Info.Text or 'Menu bind'):AddKeyPicker(Idx, {
		Default = UISettings.MenuKeybind or Info.Default or 'RightControl';
		NoUI = true;
		Text = 'Menu keybind';
	});

	local Picker = Options[Idx];

	Library.MenuKeybindPicker = Picker;
	Library.ToggleKeybind = Picker;

	Picker:OnChanged(function()
		if type(Picker.Value) == 'string' and Picker.Value ~= UISettings.MenuKeybind then
			UISettings.MenuKeybind = Picker.Value;
			SaveUISettings();
		end;
	end);

	return Picker;
end;

function Library:GetMenuKeybindText()
	local Picker = type(Library.ToggleKeybind) == 'table' and Library.ToggleKeybind;

	if Picker and type(Picker.Value) == 'string' and Picker.Value ~= 'None' and Picker.Value ~= 'Unknown' then
		return Picker.Value;
	end;

	return 'RightCtrl or RightShift';
end;

function Library:SetUILocked(Bool)
	UISettings.LockUI = not not Bool;
	ApplyUISettings();
	SaveUISettings();
end;

function Library:ResetDockPosition()
	UISettings.DockX = nil;
	UISettings.DockY = nil;
	SaveUISettings();
	if Library.ApplySideDock then
		Library.ApplySideDock();
	end;
end;

function Library:SetWatermarkSaveFile(Path)
	WatermarkFile = Path;
	return LoadWatermarkPosition();
end;

function Library:ResetWatermarkPosition()
	if WatermarkFile and isfile and delfile and isfile(WatermarkFile) then
		pcall(delfile, WatermarkFile);
	end;
	SetWatermarkPosition(GetDefaultWatermarkPosition());
end;

SetWatermarkPosition(GetDefaultWatermarkPosition());

do
	local DragStartPosition = nil;

	Library:GiveSignal(Library.Watermark.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
			DragStartPosition = Library.Watermark.Position;
		elseif Input.UserInputType == Enum.UserInputType.MouseButton2 then
			Library:ResetWatermarkPosition();
			Library:Notify('Watermark position reset', 2);
		end;
	end));

	Library:GiveSignal(InputService.InputEnded:Connect(function(Input)
		if not DragStartPosition then
			return;
		end;
		if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
			local StartPosition = DragStartPosition;
			DragStartPosition = nil;
			task.delay(0.1, function()
				if Library.Watermark.Position ~= StartPosition then
					SaveWatermarkPosition();
				end;
			end);
		end;
	end));
end;

Library:Loop(1, function()
	if WatermarkTemplate and Library.Watermark and Library.Watermark.Visible then
		ApplyWatermarkText(FormatWatermark(WatermarkTemplate));
	end;
end);

local StatsPanels = {};

function Library.ApplyStatsPanels()
	for _, Panel in ipairs(StatsPanels) do
		Panel.ApplySaved();
	end;
end;

function Library:CreateStatsPanel(Info)
	Elevate();

	if type(Info) == 'string' then
		Info = { Title = Info };
	end;

	Info = type(Info) == 'table' and Info or {};

	local Title = type(Info.Title) == 'string' and Info.Title or 'This Run';
	local Key = tostring(Info.Id or Title);
	local HeaderHeight = 22;
	local RowHeight = Library.IsMobile and 20 or 18;
	local Width = math.max(tonumber(Info.Width) or 150, 90);
	local MinWidth = Width;
	local DefaultPosition = typeof(Info.Position) == 'UDim2' and Info.Position or nil;
	local TitleWidth = 0;
	local BrandWidth = 0;
	local Dragging = false;
	local ResumeWindow = Info.Resume == true and 600 or tonumber(Info.Resume);
	local ResumeFile = nil;
	local ResumeData = nil;
	local ResumeChecked = false;

	if ResumeWindow and ResumeWindow <= 0 then
		ResumeWindow = nil;
	end;

	local Panel = {
		Stats = {};
		Order = {};
		Title = Title;
		Collapsed = false;
		Visible = Info.Visible ~= false;
		StartTime = os.clock();
		Brand = type(Info.Brand) == 'string' and Info.Brand or '';
		Extra = {};
		Type = 'StatsPanel';
	};

	local Outer = Library:Create('Frame', {
		Active = true;
		BackgroundColor3 = Color3.new(0, 0, 0);
		BorderColor3 = Color3.new(0, 0, 0);
		Position = DefaultPosition or UDim2.new(1, -(Width + 10), 0.3, 0);
		Size = UDim2.fromOffset(Width, HeaderHeight);
		Visible = Panel.Visible;
		ZIndex = 100;
		Parent = ScreenGui;
	});

	local Inner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.OutlineColor;
		BorderMode = Enum.BorderMode.Inset;
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 101;
		Parent = Outer;
	});

	Library:AddToRegistry(Inner, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'OutlineColor';
	}, true);

	local ColorFrame = Library:Create('Frame', {
		BackgroundColor3 = Library.AccentColor;
		BorderSizePixel = 0;
		Size = UDim2.new(1, 0, 0, 2);
		ZIndex = 102;
		Parent = Inner;
	});

	Library:AddToRegistry(ColorFrame, {
		BackgroundColor3 = 'AccentColor';
	}, true);

	local TitleLabel = Library:CreateLabel({
		Position = UDim2.fromOffset(5, 2);
		Size = UDim2.new(1, -24, 0, 20);
		Text = Title;
		TextSize = 14;
		TextTruncate = Enum.TextTruncate.AtEnd;
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 104;
		Parent = Inner;
	}, true);

	local Mark = Library:CreateLabel({
		AnchorPoint = Vector2.new(1, 0);
		Position = UDim2.new(1, -5, 0, 2);
		Size = UDim2.fromOffset(12, 20);
		Text = '-';
		TextSize = 14;
		ZIndex = 104;
		Parent = Inner;
	}, true);

	local BrandLabel = Library:CreateLabel({
		AnchorPoint = Vector2.new(1, 0);
		Position = UDim2.new(1, -21, 0, 2);
		Size = UDim2.fromOffset(0, 20);
		Text = '';
		TextColor3 = Library.AccentColor;
		TextSize = 14;
		TextXAlignment = Enum.TextXAlignment.Right;
		Visible = false;
		ZIndex = 104;
		Parent = Inner;
	}, true);

	Library:AddToRegistry(BrandLabel, {
		TextColor3 = 'AccentColor';
	}, true);

	local CopyColor = Color3.fromRGB(150, 150, 150);
	local CopyWidth = 0;

	local CopyLabel = Library:Create('TextLabel', {
		AnchorPoint = Vector2.new(1, 0);
		BackgroundTransparency = 1;
		Font = Library.Font;
		Position = UDim2.new(1, -21, 0, 2);
		Size = UDim2.fromOffset(0, 20);
		Text = 'Copy';
		TextColor3 = CopyColor;
		TextSize = 14;
		TextStrokeTransparency = 1;
		TextXAlignment = Enum.TextXAlignment.Right;
		Visible = Info.Copy ~= false;
		ZIndex = 104;
		Parent = Inner;
	});

	CopyLabel.MouseEnter:Connect(function()
		Elevate();
		CopyLabel.TextColor3 = Library.AccentColor;
	end);

	CopyLabel.MouseLeave:Connect(function()
		Elevate();
		CopyLabel.TextColor3 = CopyColor;
	end);

	local function UpdateHeader()
		local Brand = Panel.Brand;
		local Used = 0;

		BrandWidth = Brand ~= '' and Library:GetTextBounds(Brand, Library.Font, 14) or 0;

		BrandLabel.Text = Brand;
		BrandLabel.Visible = Brand ~= '';
		BrandLabel.Size = UDim2.fromOffset(BrandWidth, 20);

		if BrandWidth > 0 then
			Used = BrandWidth + 10;
		end;

		CopyWidth = CopyLabel.Visible and Library:GetTextBounds(CopyLabel.Text, Library.Font, 14) or 0;
		CopyLabel.Position = UDim2.new(1, -21 - Used, 0, 2);
		CopyLabel.Size = UDim2.fromOffset(CopyWidth, 20);

		if CopyWidth > 0 then
			Used = Used + CopyWidth + 10;
		end;

		TitleLabel.Text = Panel.Title;
		TitleLabel.Size = UDim2.new(1, -24 - Used, 0, 20);
		TitleWidth = Library:GetTextBounds(Panel.Title, Library.Font, 14) + 30 + Used;
	end;

	local Container = Library:Create('Frame', {
		BackgroundTransparency = 1;
		ClipsDescendants = true;
		Position = UDim2.fromOffset(0, HeaderHeight);
		Size = UDim2.new(1, 0, 1, -HeaderHeight);
		ZIndex = 102;
		Parent = Inner;
	});

	Library:Create('UIListLayout', {
		FillDirection = Enum.FillDirection.Vertical;
		SortOrder = Enum.SortOrder.LayoutOrder;
		Parent = Container;
	});

	Library:Create('UIPadding', {
		PaddingLeft = UDim.new(0, 5);
		PaddingRight = UDim.new(0, 5);
		Parent = Container;
	});

	local function GetPixels()
		local Screen = ScreenGui.AbsoluteSize;
		local Position = Outer.Position;

		return Position.X.Scale * Screen.X + Position.X.Offset, Position.Y.Scale * Screen.Y + Position.Y.Offset;
	end;

	local function Place(X, Y)
		local Screen = ScreenGui.AbsoluteSize;

		if Screen.X <= 0 or Screen.Y <= 0 then
			Outer.Position = UDim2.fromOffset(X, Y);
			return;
		end;

		X = math.clamp(X, 0, math.max(0, Screen.X - Outer.Size.X.Offset));
		Y = math.clamp(Y, 0, math.max(0, Screen.Y - Outer.Size.Y.Offset));

		Outer.Position = UDim2.fromScale(X / Screen.X, Y / Screen.Y);
	end;

	local function KeepOnScreen()
		local Screen = ScreenGui.AbsoluteSize;

		if Screen.X > 0 and Screen.Y > 0 then
			Place(GetPixels());
		end;
	end;

	local function Resize()
		local Count = 0;

		for _, Stat in ipairs(Panel.Order) do
			if Stat.Shown then
				Count = Count + 1;
			end;
		end;

		local Height = HeaderHeight;

		if not Panel.Collapsed and Count > 0 then
			Height = HeaderHeight + Count * RowHeight + 4;
		end;

		Outer.Size = UDim2.fromOffset(Width, Height);
		Container.Visible = not Panel.Collapsed;
		Mark.Text = Panel.Collapsed and '+' or '-';

		KeepOnScreen();
	end;

	local function Store(Field, Value)
		if type(UISettings.Stats) ~= 'table' then
			UISettings.Stats = {};
		end;

		local Saved = UISettings.Stats[Key];

		if type(Saved) ~= 'table' then
			Saved = {};
			UISettings.Stats[Key] = Saved;
		end;

		Saved[Field] = Value;
	end;

	local function GetStatText(Stat)
		if Stat.Time then
			return FormatElapsed(math.max(os.clock() - Stat.Started, 0));
		end;

		local Config = Stat.Info;
		local Value = Stat.Value;

		if Stat.Source then
			local Success, Result = pcall(Stat.Source);

			Elevate();

			if not Success then
				if not Stat.Failed then
					Stat.Failed = true;
					Library:LogError(Result);
				end;

				return Stat.LastText or '';
			end;

			Value = Result;
		end;

		if type(Value) ~= 'number' then
			return Value == nil and '' or tostring(Value);
		end;

		local Elapsed = math.max(os.clock() - Stat.Started, 1);
		local PerHour = Value / Elapsed * 3600;

		if type(Config.Format) == 'function' then
			local Success, Result = pcall(Config.Format, Value, PerHour, Elapsed);

			Elevate();

			if Success and Result ~= nil then
				return tostring(Result);
			end;
		end;

		local Text = Library:FormatNumber(Value, Config.Decimals);

		if Config.PerHour == 'both' then
			Text = Text .. ' (' .. Library:FormatNumber(PerHour, Config.Decimals) .. '/hr)';
		elseif Config.PerHour then
			Text = Library:FormatNumber(PerHour, Config.Decimals) .. '/hr';
		end;

		return (Config.Prefix or '') .. Text .. (Config.Suffix or '');
	end;

	function Panel:Refresh()
		Elevate();

		local Needed = TitleWidth;

		for _, Stat in ipairs(Panel.Order) do
			if Stat.Shown then
				local Text = GetStatText(Stat);

				if Text ~= Stat.LastText then
					Stat.LastText = Text;
					Stat.ValueLabel.Text = Text;
					Stat.ValueWidth = Library:GetTextBounds(Text, Library.Font, 14);
				end;

				Needed = math.max(Needed, Stat.LabelWidth + Stat.ValueWidth + 24);
			end;
		end;

		if Needed > Width then
			Width = math.ceil(Needed);
			Resize();
		end;
	end;

	function Panel:Remeasure()
		Elevate();

		UpdateHeader();

		local Needed = TitleWidth;

		for _, Stat in ipairs(Panel.Order) do
			Stat.LabelWidth = Library:GetTextBounds(Stat.Text, Library.Font, 14);
			Stat.ValueWidth = Library:GetTextBounds(Stat.LastText or '', Library.Font, 14);

			if Stat.Shown then
				Needed = math.max(Needed, Stat.LabelWidth + Stat.ValueWidth + 24);
			end;
		end;

		Width = math.max(MinWidth, math.ceil(Needed));

		Resize();
		Panel:Refresh();
	end;

	function Panel:SetTitle(Text)
		Elevate();

		Panel.Title = tostring(Text);
		UpdateHeader();

		Panel:Refresh();
	end;

	function Panel:SetBrand(Text)
		Elevate();

		Panel.Brand = Text == nil and '' or tostring(Text);
		UpdateHeader();

		Panel:Refresh();
	end;

	function Panel:SetVisible(Visible)
		Elevate();

		Panel.Visible = Visible == true;
		Outer.Visible = Panel.Visible;

		if Panel.Visible then
			Panel:Refresh();
			KeepOnScreen();
		end;
	end;

	function Panel:SetCollapsed(Collapsed, NoSave)
		Elevate();

		Panel.Collapsed = Collapsed == true;
		Resize();

		if not Panel.Collapsed then
			Panel:Refresh();
		end;

		if not NoSave then
			Store('Collapsed', Panel.Collapsed or nil);
			SaveUISettings();
		end;
	end;

	function Panel:GetText()
		Elevate();

		local Lines = { Panel.Brand ~= '' and (Panel.Brand .. ' | ' .. Panel.Title) or Panel.Title };

		for _, Stat in ipairs(Panel.Order) do
			if Stat.Shown then
				table.insert(Lines, Stat.Text .. ': ' .. GetStatText(Stat));
			end;
		end;

		return table.concat(Lines, '\n');
	end;

	function Panel:Copy(Plain)
		local Text = Panel:GetText();
		local Clipboard = setclipboard or toclipboard;

		if not Clipboard then
			Library:Notify('Your executor cannot copy to the clipboard', 3, nil, 'error');
			return false, Text;
		end;

		local Success = pcall(Clipboard, Plain and Text or '```\n' .. Text .. '\n```');

		Elevate();

		if not Success then
			Library:Notify('Failed to copy stats', 3, nil, 'error');
			return false, Text;
		end;

		Library:Notify('Copied stats', 3, nil, 'success');
		return true, Text;
	end;

	function Panel:ResetPosition()
		Elevate();

		Store('X', nil);
		Store('Y', nil);
		SaveUISettings();

		Outer.Position = DefaultPosition or UDim2.new(1, -(Width + 10), 0.3, 0);
		KeepOnScreen();
	end;

	local function FiniteNumber(Value)
		return type(Value) == 'number' and Value == Value and math.abs(Value) ~= math.huge;
	end;

	local function GetResumeFile()
		if ResumeFile or not ResumeWindow or not (isfile and readfile and writefile) then
			return ResumeFile;
		end;

		local Folder = type(Info.ResumeFolder) == 'string' and Info.ResumeFolder:gsub('/+$', '') or (UISettingsFile and UISettingsFile:match('^(.*)/[^/]*$'));

		if type(Folder) ~= 'string' or Folder == '' then
			return nil;
		end;

		Folder = Folder .. '/stats';

		if isfolder and makefolder and not isfolder(Folder) then
			pcall(makefolder, Folder);
		end;

		ResumeFile = Folder .. '/' .. Key:gsub('[^%w_%-]', '') .. '_' .. tostring(LocalPlayer.UserId) .. '.txt';

		return ResumeFile;
	end;

	local function ApplyResume(Stat)
		local Saved = ResumeData and ResumeData.Stats[Stat.Key];

		if type(Saved) ~= 'table' or Stat.Resumed then
			return;
		end;

		Stat.Resumed = true;

		if FiniteNumber(Saved.E) then
			Stat.Started = os.clock() - math.max(Saved.E, 0);
		end;

		if not Stat.Source and not Stat.Time and FiniteNumber(Saved.V) then
			Stat.Value = (FiniteNumber(Stat.Value) and Stat.Value - Stat.Default or 0) + Saved.V;
		end;
	end;

	local function LoadResume()
		if ResumeChecked or not GetResumeFile() then
			return;
		end;

		ResumeChecked = true;

		local Success, Data = pcall(function()
			return isfile(ResumeFile) and HttpService:JSONDecode(readfile(ResumeFile)) or nil;
		end);

		if not Success or type(Data) ~= 'table' or type(Data.Stats) ~= 'table' or not FiniteNumber(Data.Run) then
			return;
		end;

		local Age = os.time() - (tonumber(Data.Saved) or 0);

		if Age < 0 or Age > ResumeWindow or Data.Game ~= game.GameId then
			return;
		end;

		ResumeData = Data;
		Panel.Resumed = math.max(Data.Run, 0);
		Panel.StartTime = Panel.StartTime - Panel.Resumed;

		if type(Data.Extra) == 'table' then
			for Field, Value in next, Data.Extra do
				if Panel.Extra[Field] == nil then
					Panel.Extra[Field] = Value;
				end;
			end;
		end;

		for _, Stat in ipairs(Panel.Order) do
			ApplyResume(Stat);
		end;
	end;

	local function SaveResume()
		if not ResumeWindow then
			return;
		end;

		LoadResume();

		if not ResumeChecked then
			return;
		end;

		Elevate();

		local Now = os.clock();
		local Data = {
			Saved = os.time();
			Game = game.GameId;
			Run = Now - Panel.StartTime;
			Stats = ResumeData and table.clone(ResumeData.Stats) or {};
			Extra = Panel.Extra;
		};

		for _, Stat in ipairs(Panel.Order) do
			local Value = Stat.Value;

			if Stat.Source then
				local Success, Result = pcall(Stat.Source);

				Elevate();
				Value = Success and Result or nil;
			end;

			Data.Stats[Stat.Key] = {
				E = Now - Stat.Started;
				V = FiniteNumber(Value) and Value or nil;
			};
		end;

		local Success, Encoded = pcall(HttpService.JSONEncode, HttpService, Data);

		if not Success then
			Data.Extra = nil;
			Success, Encoded = pcall(HttpService.JSONEncode, HttpService, Data);
		end;

		if Success then
			pcall(writefile, ResumeFile, Encoded);
		end;
	end;

	function Panel:GetResumed(Idx)
		local Saved = ResumeData and ResumeData.Stats[tostring(Idx)];

		return type(Saved) == 'table' and Saved.V or nil;
	end;

	function Panel:SaveRun()
		SaveResume();
	end;

	function Panel:Reset()
		Panel.StartTime = os.clock();
		Panel.Resumed = nil;
		ResumeData = nil;

		for _, Stat in ipairs(Panel.Order) do
			Stat:Reset();
		end;

		Panel:Refresh();
		SaveResume();
	end;

	function Panel.ApplySaved()
		Elevate();

		local Saved = type(UISettings.Stats) == 'table' and UISettings.Stats[Key];

		if type(Saved) ~= 'table' then
			Saved = nil;
		end;

		if Saved and type(Saved.X) == 'number' and type(Saved.Y) == 'number' then
			Outer.Position = UDim2.fromScale(math.clamp(Saved.X, 0, 1), math.clamp(Saved.Y, 0, 1));
		elseif not Dragging then
			Outer.Position = DefaultPosition or UDim2.new(1, -(Width + 10), 0.3, 0);
		end;

		Panel.Collapsed = Saved ~= nil and Saved.Collapsed == true;
		Resize();
		LoadResume();
	end;

	local function CreateStat(Idx, Config, IsTime)
		Elevate();

		Config = type(Config) == 'table' and Config or {};

		local Text = tostring(Config.Text == nil and Idx or Config.Text);
		local Default = tonumber(Config.Default) or 0;

		local Stat = {
			Key = tostring(Idx);
			Info = Config;
			Text = Text;
			Default = Default;
			Value = Default;
			Time = IsTime == true;
			Started = tonumber(Config.Since) or os.clock();
			Shown = true;
			LabelWidth = Library:GetTextBounds(Text, Library.Font, 14);
			ValueWidth = 0;
			Type = 'Stat';
		};

		if type(Config.Value) == 'function' then
			Stat.Source = Config.Value;
		elseif Config.Value ~= nil then
			Stat.Value = Config.Value;
		end;

		local Row = Library:Create('Frame', {
			BackgroundTransparency = 1;
			LayoutOrder = #Panel.Order + 1;
			Size = UDim2.new(1, 0, 0, RowHeight);
			ZIndex = 102;
			Parent = Container;
		});

		local NameLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			Text = Text;
			TextSize = 14;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 104;
			Parent = Row;
		}, true);

		local ValueLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			Text = '';
			TextColor3 = Library.AccentColor;
			TextSize = 14;
			TextXAlignment = Enum.TextXAlignment.Right;
			ZIndex = 104;
			Parent = Row;
		}, true);

		Library:AddToRegistry(ValueLabel, {
			TextColor3 = 'AccentColor';
		}, true);

		Stat.ValueLabel = ValueLabel;

		function Stat:Add(Amount)
			if type(Stat.Value) ~= 'number' then
				Stat.Value = 0;
			end;

			Stat.Value = Stat.Value + (tonumber(Amount) or 1);

			return Stat.Value;
		end;

		function Stat:Set(Value)
			Stat.Value = Value;
		end;

		function Stat:Reset()
			Stat.Started = os.clock();
			Stat.Failed = false;

			if not Stat.Source then
				Stat.Value = Default;
			end;
		end;

		function Stat:SetText(NewText)
			Elevate();

			Stat.Text = tostring(NewText);
			NameLabel.Text = Stat.Text;
			Stat.LabelWidth = Library:GetTextBounds(Stat.Text, Library.Font, 14);

			Panel:Refresh();
		end;

		function Stat:SetVisible(Visible)
			Elevate();

			Stat.Shown = Visible == true;
			Row.Visible = Stat.Shown;

			Resize();
			Panel:Refresh();
		end;

		table.insert(Panel.Order, Stat);
		Panel.Stats[Idx] = Stat;
		ApplyResume(Stat);

		Resize();
		Panel:Refresh();

		return Stat;
	end;

	function Panel:AddStat(Idx, Config)
		return CreateStat(Idx, Config, false);
	end;

	function Panel:AddTime(Idx, Config)
		return CreateStat(Idx == nil and 'Time running' or Idx, Config, true);
	end;

	Outer.InputBegan:Connect(function(Input)
		Elevate();

		if Input.UserInputType == Enum.UserInputType.MouseButton2 then
			Panel:ResetPosition();
			Library:Notify('Stats panel position reset', 2);
			return;
		end;

		if Input.UserInputType ~= Enum.UserInputType.MouseButton1 and Input.UserInputType ~= Enum.UserInputType.Touch then
			return;
		end;

		if Dragging then
			return;
		end;

		Dragging = true;

		local StartX, StartY = GetPointerPosition(Input);
		local PanelX, PanelY = GetPixels();
		local OnHeader = StartY - Outer.AbsolutePosition.Y <= HeaderHeight;
		local OnCopy = false;

		if OnHeader and CopyLabel.Visible then
			local Left = CopyLabel.AbsolutePosition.X;

			OnCopy = StartX >= Left - 5 and StartX <= Left + CopyLabel.AbsoluteSize.X + 5;
		end;
		local Moved = false;

		while IsPointerHeld(Input) and not Library.Unloaded do
			local X, Y = GetPointerPosition(Input);
			local DeltaX, DeltaY = X - StartX, Y - StartY;

			if not Moved and not Library.CantDragForced and math.abs(DeltaX) + math.abs(DeltaY) > 8 then
				Moved = true;
				Library.CanDrag = false;
			end;

			if Moved then
				Place(PanelX + DeltaX, PanelY + DeltaY);
			end;

			RenderStepped:Wait();
		end;

		Dragging = false;

		if Library.Unloaded then
			return;
		end;

		if Moved then
			if not Library.PickerOpen then
				Library.CanDrag = true;
			end;

			local Screen = ScreenGui.AbsoluteSize;

			if Screen.X > 0 and Screen.Y > 0 then
				Store('X', Outer.Position.X.Scale);
				Store('Y', Outer.Position.Y.Scale);
				SaveUISettings();
			end;
		elseif OnCopy then
			Panel:Copy();
		elseif OnHeader then
			Panel:SetCollapsed(not Panel.Collapsed);
		end;
	end);

	Library:GiveSignal(ScreenGui:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
		Elevate();
		KeepOnScreen();
	end));

	UpdateHeader();

	table.insert(StatsPanels, Panel);

	Panel.Holder = Outer;
	Panel.ApplySaved();

	Library:Loop(math.max(tonumber(Info.Interval) or 0.5, 0.1), function()
		if Outer.Visible and not Panel.Collapsed then
			Panel:Refresh();
		end;
	end);

	if ResumeWindow then
		Library:Spawn(function()
			while not Library.Unloaded do
				task.wait(15);

				if Library.Unloaded then
					break;
				end;

				SaveResume();
			end;
		end);

		Library:OnUnload(SaveResume);

		Library:GiveSignal(LocalPlayer.OnTeleport:Connect(function(State)
			if State == Enum.TeleportState.Started then
				SaveResume();
			end;
		end));

		Library:GiveSignal(GuiService.ErrorMessageChanged:Connect(function()
			SaveResume();
		end));
	end;

	Library.StatsPanel = Library.StatsPanel or Panel;

	return Panel;
end;

function Library:SetFont(Font)
	if type(Font) == 'string' then
		local Success, Result = pcall(function()
			return Enum.Font[Font];
		end);
		if not Success then
			return false;
		end;
		Font = Result;
	end;
	if typeof(Font) ~= 'EnumItem' then
		return false;
	end;

	Library.Font = Font;
	for _, Object in ipairs(ScreenGui:GetDescendants()) do
		if Object:IsA('TextLabel') or Object:IsA('TextButton') or Object:IsA('TextBox') then
			Object.Font = Font;
		end;
	end;

	for _, Panel in ipairs(StatsPanels) do
		Panel:Remeasure();
	end;

	for _, Box in ipairs(DropHistories) do
		Box:Refresh();
	end;

	for _, Label in ipairs(WrappedLabels) do
		if Label.TextLabel.AbsoluteSize.X > 0 then
			Label.WrapWidth = nil;
			Label:SetText(Label.TextLabel.Text);
		end;
	end;

	local Window = Library.Window;

	if Window then
		for _, Tab in next, Window.Tabs do
			if type(Tab.UpdateWidth) == 'function' then
				Tab:UpdateWidth();
			end;

			if type(Tab.Status) == 'table' and type(Tab.Status.Refresh) == 'function' then
				Tab.Status:Refresh();
			end;
		end;

		Window:SetWindowTitle(Window.Title);
	end;

	if Library.WatermarkText and Library.WatermarkText.Text ~= '' then
		ApplyWatermarkText(Library.WatermarkText.Text);
	end;

	Library:ResizeKeybindFrame();

	return true;
end;

local TabFile = nil;
local PendingTab = nil;

function Library:SetTabSaveFile(Path)
	TabFile = Path;
	PendingTab = nil;

	if not (Path and isfile and readfile and isfile(Path)) then
		return;
	end;

	local Success, Name = pcall(readfile, Path);

	if not Success or type(Name) ~= 'string' or Name == '' then
		return;
	end;

	local Tab = Library.RememberTab and Library.Window and Library.Window.Tabs[Name];

	if Tab then
		Tab:ShowTab();
	else
		PendingTab = Name;
	end;
end;

local CollapseFile = nil;
local CollapseState = {};
local CollapseGroups = {};

local function SaveGroupboxCollapsed(Key, Collapsed)
	CollapseState[Key] = Collapsed or nil;

	if CollapseFile and writefile then
		pcall(writefile, CollapseFile, HttpService:JSONEncode(CollapseState));
	end;
end;

function Library:SetGroupboxSaveFile(Path)
	CollapseFile = Path;

	local State = {};

	if Path and isfile and readfile and isfile(Path) then
		local Success, Data = pcall(function()
			return HttpService:JSONDecode(readfile(Path));
		end);

		if Success and type(Data) == 'table' then
			for Key, Value in next, Data do
				if type(Key) == 'string' and (Value == true or type(Value) == 'string') then
					State[Key] = Value;
				end;
			end;
		end;
	end;

	CollapseState = State;

	for Key, Groupbox in next, CollapseGroups do
		Groupbox:SetCollapsed(Library.GroupboxCollapse ~= false and State[Key] == true, true);

		if Groupbox.RestoreTab then
			Groupbox:RestoreTab();
		end;
	end;
end;

function Library:CreateWindow(...)
	local Arguments = { ... }
	local Config = { AnchorPoint = Vector2.zero }

	if type(Arguments[1]) == 'table' then
		Config = Arguments[1];
	else
		Config.Title = Arguments[1]
		Config.AutoShow = Arguments[2] or false;
	end

	if type(Config.Title) ~= 'string' then Config.Title = 'No title' end
	if type(Config.TabPadding) ~= 'number' then Config.TabPadding = 1 end
	if type(Config.MenuFadeTime) ~= 'number' then Config.MenuFadeTime = 0.2 end
	if type(Config.ShowCustomCursor) ~= 'boolean' then Library.ShowCustomCursor = false else Library.ShowCustomCursor = Config.ShowCustomCursor end

	if typeof(Config.Position) ~= 'UDim2' then Config.Position = UDim2.fromOffset(175, 50) end
	if typeof(Config.Size) ~= 'UDim2' then 
		Config.Size = UDim2.fromOffset(550, 600)
		if Library.IsMobile then
			Config.Size = UDim2.fromOffset(550, 400)
		end
	end

	if Config.RememberTab ~= nil then
		Library.RememberTab = Config.RememberTab == true
	end

	if Config.RememberMenu ~= nil then
		Library.RememberMenu = Config.RememberMenu == true
	end

	if Config.TabPadding <= 0 then
		Config.TabPadding = 1
	end

	if Config.Center then

		Config.Position = UDim2.new(0.5, -Config.Size.X.Offset/2, 0.5, -Config.Size.Y.Offset/2)
	end

	local Window = {
		Tabs = {};
		Title = Config.Title;
	};

	local Outer = Library:Create('Frame', {
		AnchorPoint = Config.AnchorPoint;
		BackgroundColor3 = Color3.new(0, 0, 0);
		BorderSizePixel = 0;
		Position = Config.Position;
		Size = Config.Size;
		Visible = false;
		ZIndex = 1;
		Parent = ScreenGui;
	});
	LibraryMainOuterFrame = Outer;

	Outer:GetPropertyChangedSignal('Visible'):Connect(function()
		if not Outer.Visible then
			Library:HideToolTip();
		end;
	end);
	Library:MakeDraggable(Outer, 25);

	if Config.Resizable then
		Library:MakeResizable(Outer, Library.MinSize);
	end

	local Inner = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.AccentColor;
		BorderMode = Enum.BorderMode.Inset;
		Position = UDim2.new(0, 1, 0, 1);
		Size = UDim2.new(1, -2, 1, -2);
		ZIndex = 1;
		Parent = Outer;
	});

	Library:AddToRegistry(Inner, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'AccentColor';
	});

	local WindowLabel = Library:CreateLabel({
		Position = UDim2.new(0, 7, 0, 0);
		Size = UDim2.new(0, 0, 0, 25);
		Text = Config.Title or '';
		TextXAlignment = Enum.TextXAlignment.Left;
		ZIndex = 1;
		Parent = Inner;
	});

	local MainSectionOuter = Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Position = UDim2.new(0, 8, 0, 25);
		Size = UDim2.new(1, -16, 1, -33);
		ZIndex = 1;
		Parent = Inner;
	});

	Library:AddToRegistry(MainSectionOuter, {
		BackgroundColor3 = 'BackgroundColor';
		BorderColor3 = 'OutlineColor';
	});

	local MainSectionInner = Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Color3.new(0, 0, 0);
		BorderMode = Enum.BorderMode.Inset;
		Position = UDim2.new(0, 0, 0, 0);
		Size = UDim2.new(1, 0, 1, 0);
		ZIndex = 1;
		Parent = MainSectionOuter;
	});

	Library:AddToRegistry(MainSectionInner, {
		BackgroundColor3 = 'BackgroundColor';
	});

	local TabArea = Library:Create('ScrollingFrame', {
		ScrollingDirection = Enum.ScrollingDirection.X;
		CanvasSize = UDim2.new(0, 0, 2, 0);
		HorizontalScrollBarInset = Enum.ScrollBarInset.Always;
		AutomaticCanvasSize = Enum.AutomaticSize.XY;
		ScrollBarThickness = 0;
		BackgroundTransparency = 1;
		Position = UDim2.new(0, 8 - Config.TabPadding, 0, 4);
		Size = UDim2.new(1, -10, 0, 26);
		ZIndex = 1;
		Parent = MainSectionInner;
	});

	local TabListLayout = Library:Create('UIListLayout', {
		Padding = UDim.new(0, Config.TabPadding);
		FillDirection = Enum.FillDirection.Horizontal;
		SortOrder = Enum.SortOrder.LayoutOrder;
		VerticalAlignment = Enum.VerticalAlignment.Center;
		Parent = TabArea;
	});

	Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Size = UDim2.new(0, 0, 0, 0);
		LayoutOrder = -1;
		BackgroundTransparency = 1;
		ZIndex = 1;
		Parent = TabArea;
	});
	Library:Create('Frame', {
		BackgroundColor3 = Library.BackgroundColor;
		BorderColor3 = Library.OutlineColor;
		Size = UDim2.new(0, 0, 0, 0);
		LayoutOrder = 9999999;
		BackgroundTransparency = 1;
		ZIndex = 1;
		Parent = TabArea;
	});

	local TabArrows = {};
	local ArrowWidth = Library.IsMobile and 24 or 18;

	for Text, Direction in next, { ['<'] = -1, ['>'] = 1 } do
		local Arrow = Library:Create('Frame', {
			AnchorPoint = Vector2.new(Direction == 1 and 1 or 0, 0);
			BackgroundColor3 = Library.MainColor;
			BorderColor3 = Library.OutlineColor;
			Position = Direction == 1 and UDim2.new(1, -3, 0, 6) or UDim2.new(0, 8, 0, 6);
			Size = UDim2.fromOffset(ArrowWidth, 22);
			Visible = false;
			ZIndex = 4;
			Parent = MainSectionInner;
		});

		Library:AddToRegistry(Arrow, {
			BackgroundColor3 = 'MainColor';
			BorderColor3 = 'OutlineColor';
		});

		local ArrowLabel = Library:CreateLabel({
			Size = UDim2.new(1, 0, 1, 0);
			Text = Text;
			TextColor3 = Library.AccentColor;
			ZIndex = 5;
			Parent = Arrow;
		});

		Library.RegistryMap[ArrowLabel].Properties.TextColor3 = 'AccentColor';

		local function Scroll()
			local Max = math.max(0, TabArea.AbsoluteCanvasSize.X - TabArea.AbsoluteSize.X);
			local X = math.clamp(TabArea.CanvasPosition.X + TabArea.AbsoluteSize.X * 0.6 * Direction, 0, Max);

			Elevate();
			TweenService:Create(TabArea, TweenInfo.new(0.2), { CanvasPosition = Vector2.new(X, 0) }):Play();
		end;

		Arrow.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				Scroll();
			elseif Input.UserInputType == Enum.UserInputType.Touch and not Library:MouseIsOverOpenedFrame(Input) then
				TrackTap(Input, TabArea, Scroll);
			end;
		end);

		TabArrows[Direction] = Arrow;
	end;

	local function UpdateTabArrows()
		Elevate();
		TabArrows[-1].Visible = TabArea.CanvasPosition.X > 2;
		TabArrows[1].Visible = TabArea.CanvasPosition.X < TabArea.AbsoluteCanvasSize.X - TabArea.AbsoluteSize.X - 2;
	end;

	for _, Property in next, { 'CanvasPosition', 'AbsoluteCanvasSize', 'AbsoluteSize' } do
		TabArea:GetPropertyChangedSignal(Property):Connect(UpdateTabArrows);
	end;

	local TabContainer = Library:Create('Frame', {
		BackgroundColor3 = Library.MainColor;
		BorderColor3 = Library.OutlineColor;
		Position = UDim2.new(0, 8, 0, 30);
		Size = UDim2.new(1, -16, 1, -38);
		ZIndex = 2;
		Parent = MainSectionInner;
	});

	Library:AddToRegistry(TabContainer, {
		BackgroundColor3 = 'MainColor';
		BorderColor3 = 'OutlineColor';
	});

	local WindowSearchTabs = {};
	local EndSearch = nil;
	local LayoutSearch = nil;

	local FooterLabel = Library:Create('TextLabel', {
		AnchorPoint = Vector2.new(1, 1);
		BackgroundTransparency = 1;
		Font = Library.Font;
		Position = UDim2.new(1, (Config.Resizable and not Library.IsMobile) and -30 or -10, 1, 0);
		Size = UDim2.new(1, -40, 0, 18);
		Text = '';
		TextColor3 = Color3.fromRGB(150, 150, 150);
		TextSize = 13;
		TextStrokeTransparency = 1;
		TextTruncate = Enum.TextTruncate.AtEnd;
		TextXAlignment = Enum.TextXAlignment.Right;
		Visible = false;
		ZIndex = 1;
		Parent = Inner;
	});

	function Window:SetFooter(Text)
		Elevate();

		Text = Text == nil and '' or tostring(Text);

		local Shown = Text ~= '';

		Window.Footer = Shown and Text or nil;
		FooterLabel.Text = Text;
		FooterLabel.Visible = Shown;
		MainSectionOuter.Size = UDim2.new(1, -16, 1, Shown and -43 or -33);
	end;

	if Config.Footer ~= nil then
		Window:SetFooter(Config.Footer);
	end;

	function Window:SetWindowTitle(Title)
		WindowLabel.Text = Title;
		Window.Title = Title;

		if LayoutSearch then
			LayoutSearch();
		end;
	end;

	function Window:AddTab(Name)
		local Tab = {
			Groupboxes = {};
			Tabboxes = {};
		};

		local TabButtonWidth = Library:GetTextBounds(Name, Library.Font, 16);

		local TabButton = Library:Create('Frame', {
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			Size = UDim2.new(0, TabButtonWidth + 8 + 4, 0.85, 0);
			ZIndex = 1;
			Parent = TabArea;
		});

		Library:AddToRegistry(TabButton, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
		});

		local TabButtonLabel = Library:CreateLabel({
			Position = UDim2.new(0, 0, 0, 0);
			Size = UDim2.new(1, 0, 1, -1);
			Text = Name;
			ZIndex = 1;
			Parent = TabButton;
		});

		function Tab:UpdateWidth()
			Elevate();
			TabButton.Size = UDim2.new(0, Library:GetTextBounds(Name, Library.Font, 16) + 8 + 4, 0.85, 0);
		end;

		local Blocker = Library:Create('Frame', {
			BackgroundColor3 = Library.MainColor;
			BorderSizePixel = 0;
			Position = UDim2.new(0, 0, 1, 0);
			Size = UDim2.new(1, 0, 0, 1);
			Visible = false;
			ZIndex = 3;
			Parent = TabButton;
		});

		Library:AddToRegistry(Blocker, {
			BackgroundColor3 = 'MainColor';
		});

		local TabFrame = Library:Create('Frame', {
			Name = 'TabFrame',
			BackgroundTransparency = 1;
			Position = UDim2.new(0, 0, 0, 0);
			Size = UDim2.new(1, 0, 1, 0);
			Visible = false;
			ZIndex = 2;
			Parent = TabContainer;
		});

		local TabSearch = { Name = Name; Tab = Tab; Button = TabButton; Frame = TabFrame };
		table.insert(WindowSearchTabs, TabSearch);

		local LeftSide = Library:Create('ScrollingFrame', {
			BackgroundTransparency = 1;
			BorderSizePixel = 0;
			Position = UDim2.new(0, 8 - 1, 0, 8 - 1);
			Size = UDim2.new(0.5, -12 + 2, 1, -14);
			CanvasSize = UDim2.new(0, 0, 0, 0);
			BottomImage = '';
			TopImage = '';
			ScrollBarThickness = 0;
			ZIndex = 2;
			Parent = TabFrame;
		});

		local RightSide = Library:Create('ScrollingFrame', {
			BackgroundTransparency = 1;
			BorderSizePixel = 0;
			Position = UDim2.new(0.5, 4 + 1, 0, 8 - 1);
			Size = UDim2.new(0.5, -12 + 2, 1, -14);
			CanvasSize = UDim2.new(0, 0, 0, 0);
			BottomImage = '';
			TopImage = '';
			ScrollBarThickness = 0;
			ZIndex = 2;
			Parent = TabFrame;
		});

		Library:Create('UIListLayout', {
			Padding = UDim.new(0, 8);
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			HorizontalAlignment = Enum.HorizontalAlignment.Center;
			Parent = LeftSide;
		});

		Library:Create('UIListLayout', {
			Padding = UDim.new(0, 8);
			FillDirection = Enum.FillDirection.Vertical;
			SortOrder = Enum.SortOrder.LayoutOrder;
			HorizontalAlignment = Enum.HorizontalAlignment.Center;
			Parent = RightSide;
		});

		if Library.IsMobile then
			local SidesValues = {
				["Left"] = tick(),
				["Right"] = tick(),
			}

			LeftSide:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
				Library.CanDrag = false;

				local ChangeTick = tick();
				SidesValues.Left = ChangeTick;
				task.wait(0.15);

				if SidesValues.Left == ChangeTick and not Library.PickerOpen then
					Library.CanDrag = true;
				end
			end);

			RightSide:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
				Library.CanDrag = false;

				local ChangeTick = tick();
				SidesValues.Right = ChangeTick;
				task.wait(0.15);

				if SidesValues.Right == ChangeTick and not Library.PickerOpen then
					Library.CanDrag = true;
				end
			end);
		end;

		for _, Side in next, { LeftSide, RightSide } do
			Side:WaitForChild('UIListLayout'):GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
				Side.CanvasSize = UDim2.fromOffset(0, Side.UIListLayout.AbsoluteContentSize.Y);
			end);
		end;

		function Tab:ShowTab()
			if EndSearch then
				EndSearch();
			end;

			Library.ActiveTab = Name;

			if Library.RememberTab and TabFile and writefile then
				pcall(writefile, TabFile, Name);
			end;

			for _, Tab in next, Window.Tabs do
				Tab:HideTab();
			end;

			Blocker.Visible = true;
			TabButton.BackgroundColor3 = Library.MainColor;
			Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'MainColor';
			TabFrame.Visible = true;
		end;

		function Tab:HideTab()
			Blocker.Visible = false;
			TabButton.BackgroundColor3 = Library.BackgroundColor;
			Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'BackgroundColor';
			TabFrame.Visible = false;
		end;

		function Tab:SetLayoutOrder(Position)
			TabButton.LayoutOrder = Position;
			TabListLayout:ApplyLayout();
		end;

		function Tab:SetVisible(Visible)
			TabButton.Visible = Visible == true;
			if not TabButton.Visible and Library.ActiveTab == Name then
				Tab:HideTab();
			end;
			TabListLayout:ApplyLayout();
		end;

		function Tab:GetSides()
			return { ["Left"] = LeftSide, ["Right"] = RightSide };
		end;

		function Tab:AddStatus(Info)
			Elevate();

			if Tab.Status then
				local Existing = Tab.Status;

				if type(Info) == 'table' then
					if Info.Kind ~= nil then
						Existing:SetKind(Info.Kind);
					end;

					if Info.Visible ~= nil then
						Existing:SetVisible(Info.Visible);
					end;

					if type(Info.Text) == 'function' then
						Existing:SetLive(Info.Text, Info.Interval);
					elseif Info.Text ~= nil then
						Existing:SetText(Info.Text);
					end;
				elseif Info ~= nil then
					Existing:SetText(Info);
				end;

				return Existing;
			end;

			if type(Info) ~= 'table' then
				Info = { Text = Info };
			end;

			local Status = {
				Text = '';
				Collapsed = false;
				Visible = Info.Visible ~= false;
				MaxLines = math.clamp(math.floor(tonumber(Info.MaxLines) or 3), 1, 8);
				Type = 'TabStatus';
			};

			local StatusKey = tostring(Name) .. '/@status';
			local Source = nil;
			local Failed = false;
			local LastWidth = -1;
			local Lines = 1;
			local KindApplied = false;
			local OutlineMode = Info.Outline == true;
			local HoverOn = { BorderColor3 = OutlineMode and 'FontColor' or 'AccentColor' };
			local HoverOff = { BorderColor3 = 'OutlineColor' };
			local TextInset = OutlineMode and 29 or 32;
			local SourceUsesKind = false;

			local Strip = Library:Create('Frame', {
				Active = true;
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				ClipsDescendants = true;
				Position = UDim2.new(0, 7, 0, 7);
				Size = UDim2.new(1, -14, 0, 22);
				Visible = Status.Visible;
				ZIndex = 3;
				Parent = TabFrame;
			});

			Library:AddToRegistry(Strip, {
				BackgroundColor3 = 'BackgroundColor';
				BorderColor3 = 'OutlineColor';
			});

			local Bar = Library:Create('Frame', {
				BackgroundColor3 = Library.AccentColor;
				BorderSizePixel = 0;
				Position = UDim2.fromOffset(1, 1);
				Size = UDim2.new(0, 3, 1, -2);
				Visible = not OutlineMode;
				ZIndex = 4;
				Parent = Strip;
			});

			local StatusLabel = Library:CreateLabel({
				Position = UDim2.fromOffset(OutlineMode and 7 or 10, 3);
				Size = UDim2.new(1, -TextInset, 1, -6);
				Text = '';
				TextSize = 14;
				TextTruncate = Enum.TextTruncate.AtEnd;
				TextXAlignment = Enum.TextXAlignment.Left;
				TextYAlignment = Enum.TextYAlignment.Top;
				ZIndex = 4;
				Parent = Strip;
			});

			local StatusMark = Library:CreateLabel({
				AnchorPoint = Vector2.new(1, 0);
				Position = UDim2.new(1, -6, 0, 3);
				Size = UDim2.fromOffset(12, 16);
				Text = '-';
				TextSize = 14;
				Visible = false;
				ZIndex = 4;
				Parent = Strip;
			});

			local function Layout()
				Elevate();

				local Shown = Status.Visible and Status.Text ~= '';
				local Width = Strip.AbsoluteSize.X - TextInset;
				local _, LineHeight = Library:GetTextBounds('A', Library.Font, 14);

				LineHeight = math.max(LineHeight, 14);
				Lines = 1;

				local TextHeight = LineHeight;

				if Width > 0 and Status.Text ~= '' then
					local _, Measured = Library:GetTextBounds(Status.Text, Library.Font, 14, Vector2.new(Width, 2000));

					TextHeight = Measured;
					Lines = math.clamp(math.floor(TextHeight / LineHeight + 0.5), 1, Status.MaxLines);
				end;

				local Multi = Lines > 1 or Status.Text:find('\n', 1, true) ~= nil;
				local ContentHeight = LineHeight;

				if not Status.Collapsed then
					ContentHeight = math.max(Lines * LineHeight, math.min(TextHeight, Status.MaxLines * LineHeight + 2));
				end;

				local Height = math.ceil(ContentHeight) + 8;

				StatusLabel.TextWrapped = not Status.Collapsed;
				StatusLabel.Text = Status.Collapsed and (Status.Text:match('^[^\r\n]*') or '') or Status.Text;
				StatusMark.Visible = Multi;

				if not Multi then
					local Registered = Library.RegistryMap[Strip];
					local Border = HoverOff.BorderColor3;

					Strip.BorderColor3 = Library[Border] or Border;

					if Registered then
						Registered.Properties.BorderColor3 = Border;
					end;
				end;
				StatusMark.Text = Status.Collapsed and '+' or '-';

				Strip.Visible = Shown;
				Strip.Size = UDim2.new(1, -14, 0, Height);

				local Offset = Shown and Height + 6 or 0;

				LeftSide.Position = UDim2.new(0, 8 - 1, 0, 8 - 1 + Offset);
				LeftSide.Size = UDim2.new(0.5, -12 + 2, 1, -14 - Offset);
				RightSide.Position = UDim2.new(0.5, 4 + 1, 0, 8 - 1 + Offset);
				RightSide.Size = UDim2.new(0.5, -12 + 2, 1, -14 - Offset);
			end;

			function Status:Refresh()
				Layout();
			end;

			local function ApplyText(Text)
				Text = Text == nil and '' or tostring(Text);

				if Text == Status.Text then
					return;
				end;

				Status.Text = Text;
				Layout();
			end;

			function Status:SetText(Text)
				if type(Text) == 'function' then
					return Status:SetLive(Text);
				end;

				Source = nil;
				ApplyText(Text);
			end;

			function Status:SetKind(Kind)
				Elevate();

				local Color, IsAccent = ResolveKindColor(Kind);
				local Key = nil;

				if Color and not IsAccent then
					Key = typeof(Kind) == 'Color3' and Kind or Kind:lower();
				end;

				if KindApplied and Key == Status.Kind then
					return;
				end;

				KindApplied = true;
				Status.Kind = Key;

				if not OutlineMode then
					Library:RemoveFromRegistry(Bar);

					if Key then
						Bar.BackgroundColor3 = Color;
					else
						Bar.BackgroundColor3 = Library.AccentColor;
						Library:AddToRegistry(Bar, {
							BackgroundColor3 = 'AccentColor';
						});
					end;
				end;

				if OutlineMode then
					local Registered = Library.RegistryMap[Strip];

					HoverOff.BorderColor3 = Key and Color or 'AccentColor';
					Strip.BorderColor3 = Key and Color or Library.AccentColor;

					if Registered then
						Registered.Properties.BorderColor3 = HoverOff.BorderColor3;
					end;
				end;
			end;

			function Status:SetVisible(Visible)
				Visible = Visible == true;

				if Visible == Status.Visible then
					return;
				end;

				Status.Visible = Visible;
				Layout();

				if Visible and Source and IsShown(TabFrame) then
					Status.ReadNow();
				end;
			end;

			function Status:SetCollapsed(Collapsed, NoSave)
				Collapsed = Collapsed == true;

				if Status.Collapsed == Collapsed then
					return;
				end;

				Status.Collapsed = Collapsed;
				Layout();

				if not NoSave then
					SaveGroupboxCollapsed(StatusKey, Collapsed);
				end;
			end;

			local function ReadSource()
				if not Source then
					return;
				end;

				local Success, Result, Kind = pcall(Source);

				Elevate();

				if not Success then
					if not Failed then
						Failed = true;
						Library:LogError(Result);
					end;

					return;
				end;

				if Kind ~= nil then
					SourceUsesKind = true;
				end;

				if SourceUsesKind then
					Status:SetKind(Kind);
				end;

				if Result ~= nil then
					ApplyText(Result);
				end;
			end;

			Status.ReadNow = ReadSource;

			function Status:SetLive(NewSource, Interval)
				if type(NewSource) ~= 'function' then
					Source = nil;
					return Status;
				end;

				local Starting = Status.LiveInterval == nil;

				Source = NewSource;
				Failed = false;
				SourceUsesKind = false;
				Status.LiveInterval = math.max(tonumber(Interval) or Status.LiveInterval or 1, 0.1);

				ReadSource();

				if Starting then
					Library:Spawn(function()
						while not Library.Unloaded do
							task.wait(Status.LiveInterval);

							if Library.Unloaded then
								break;
							end;

							if Source and Status.Visible and IsShown(TabFrame) then
								ReadSource();
							end;
						end;
					end);
				end;

				return Status;
			end;

			local function ToggleStatus()
				if StatusMark.Visible then
					Status:SetCollapsed(not Status.Collapsed);
				end;
			end;

			Strip.InputBegan:Connect(function(Input)
				if Library:MouseIsOverOpenedFrame(Input) then
					return;
				end;

				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					ToggleStatus();
				elseif Input.UserInputType == Enum.UserInputType.Touch then
					TrackTap(Input, nil, ToggleStatus);
				end;
			end);

			TabFrame:GetPropertyChangedSignal('Visible'):Connect(function()
				if Source and Status.Visible and IsShown(TabFrame) then
					ReadSource();
				end;
			end);

			Library:OnHighlight(Strip, Strip, HoverOn, HoverOff, function()
				return StatusMark.Visible;
			end);

			Strip:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
				local Width = Strip.AbsoluteSize.X;

				if Width ~= LastWidth then
					LastWidth = Width;
					Layout();
				end;
			end);

			Tab.Status = Status;
			CollapseGroups[StatusKey] = Status;

			if CollapseState[StatusKey] then
				Status.Collapsed = true;
			end;

			Status:SetKind(Info.Kind);

			if type(Info.Text) == 'function' then
				Status:SetLive(Info.Text, Info.Interval);
			else
				Status.Text = Info.Text == nil and '' or tostring(Info.Text);
			end;

			Layout();

			return Status;
		end;

		function Tab:AddGroupbox(Info)
			local Groupbox = {};

			local BoxOuter = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 0, 507 + 2);
				ZIndex = 2;
				Parent = Info.Side == 1 and LeftSide or RightSide;
			});

			Library:AddToRegistry(BoxOuter, {
				BackgroundColor3 = 'BackgroundColor';
				BorderColor3 = 'OutlineColor';
			});

			local BoxInner = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Color3.new(0, 0, 0);

				Size = UDim2.new(1, -2, 1, -2);
				Position = UDim2.new(0, 1, 0, 1);
				ZIndex = 4;
				Parent = BoxOuter;
			});

			Library:AddToRegistry(BoxInner, {
				BackgroundColor3 = 'BackgroundColor';
			});

			local Highlight = Library:Create('Frame', {
				BackgroundColor3 = Library.AccentColor;
				BorderSizePixel = 0;
				Size = UDim2.new(1, 0, 0, 2);
				ZIndex = 5;
				Parent = BoxInner;
			});

			Library:AddToRegistry(Highlight, {
				BackgroundColor3 = 'AccentColor';
			});

			local TitleCentered = type(Library.GroupboxTitleAlign) == 'string' and Library.GroupboxTitleAlign:lower() == 'center';

			local GroupboxLabel = Library:CreateLabel({
				Size = TitleCentered and UDim2.new(1, -44, 0, 18) or UDim2.new(1, 0, 0, 18);
				Position = TitleCentered and UDim2.new(0, 22, 0, 2) or UDim2.new(0, 4, 0, 2);
				TextSize = 14;
				Text = Info.Name;
				TextXAlignment = TitleCentered and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left;
				ZIndex = 5;
				Parent = BoxInner;
			});

			if TitleCentered then
				GroupboxLabel.TextTruncate = Enum.TextTruncate.AtEnd;
			end;

			local Container = Library:Create('Frame', {
				BackgroundTransparency = 1;
				Position = UDim2.new(0, 4, 0, 20);
				Size = UDim2.new(1, -4, 1, -20);
				ZIndex = 1;
				Parent = BoxInner;
			});

			Library:Create('UIListLayout', {
				FillDirection = Enum.FillDirection.Vertical;
				SortOrder = Enum.SortOrder.LayoutOrder;
				Parent = Container;
			});

			function Groupbox:Resize()
				local Size = 0;

				for _, Element in next, Groupbox.Container:GetChildren() do
					if (not Element:IsA('UIListLayout')) and Element.Visible then
						Size = Size + Element.Size.Y.Offset;
					end;
				end;

				BoxOuter.Size = UDim2.new(1, 0, 0, Groupbox.Collapsed and 24 or 20 + Size + 2 + 2);
			end;

			Groupbox.SearchPath = { Owner = TabSearch; Group = Info.Name };
			Groupbox.Container = Container;
			Groupbox.Collapsed = false;

			local CollapseKey = tostring(Name) .. '/' .. tostring(Info.Name);
			local CollapseCount = 1;

			while CollapseGroups[CollapseKey] do
				CollapseCount = CollapseCount + 1;
				CollapseKey = tostring(Name) .. '/' .. tostring(Info.Name) .. '#' .. CollapseCount;
			end;

			local CollapseMark = Library:CreateLabel({
				AnchorPoint = Vector2.new(1, 0);
				Position = UDim2.new(1, -6, 0, 2);
				Size = UDim2.fromOffset(12, 18);
				Text = '-';
				TextSize = 14;
				Visible = Library.GroupboxCollapse ~= false;
				ZIndex = 5;
				Parent = BoxInner;
			});

			function Groupbox:SetCollapsed(Collapsed, NoSave)
				Elevate();
				Collapsed = Collapsed == true;

				if Groupbox.Collapsed == Collapsed then
					return;
				end;

				Groupbox.Collapsed = Collapsed;
				Container.Visible = not Collapsed;
				CollapseMark.Text = Collapsed and '+' or '-';

				if Collapsed then
					for _, Option in next, Options do
						if Option.Type == 'Dropdown' then
							Option:CloseDropdown();
						end;
					end;

					for _, Close in ipairs(Library.PopupClosers) do
						pcall(Close);
					end;

					Library:HideToolTip();
				end;

				Groupbox:Resize();

				if not NoSave then
					SaveGroupboxCollapsed(CollapseKey, Collapsed);
				end;
			end;

			Groupbox.SearchShow = function()
				Groupbox:SetCollapsed(false);
			end;

			local function TitleInput(Input)
				if Library.GroupboxCollapse == false or Library:MouseIsOverOpenedFrame(Input) then
					return;
				end;

				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					Groupbox:SetCollapsed(not Groupbox.Collapsed);
				elseif Input.UserInputType == Enum.UserInputType.Touch then
					TrackTap(Input, BoxOuter:FindFirstAncestorWhichIsA('ScrollingFrame'), function()
						Groupbox:SetCollapsed(not Groupbox.Collapsed);
					end);
				end;
			end;

			if TitleCentered then
				local TitleHit = Library:Create('Frame', {
					BackgroundTransparency = 1;
					Size = UDim2.new(1, 0, 0, 20);
					ZIndex = 6;
					Parent = BoxInner;
				});

				TitleHit.InputBegan:Connect(TitleInput);
			else
				GroupboxLabel.InputBegan:Connect(TitleInput);
			end;

			setmetatable(Groupbox, BaseGroupbox);

			Groupbox:AddBlank(3);
			Groupbox:Resize();

			CollapseGroups[CollapseKey] = Groupbox;

			if CollapseState[CollapseKey] and Library.GroupboxCollapse ~= false then
				Groupbox:SetCollapsed(true, true);
			end;

			Tab.Groupboxes[Info.Name] = Groupbox;

			return Groupbox;
		end;

		function Tab:AddLeftGroupbox(Name)
			return Tab:AddGroupbox({ Side = 1; Name = Name; });
		end;

		function Tab:AddRightGroupbox(Name)
			return Tab:AddGroupbox({ Side = 2; Name = Name; });
		end;

		function Tab:AddTabbox(Info)
			local TabHeight = Library.IsMobile and 26 or 18;
			local Tabbox = {
				Tabs = {};
			};

			local BoxOuter = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Library.OutlineColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 0, 0);
				ZIndex = 2;
				Parent = Info.Side == 1 and LeftSide or RightSide;
			});

			Library:AddToRegistry(BoxOuter, {
				BackgroundColor3 = 'BackgroundColor';
				BorderColor3 = 'OutlineColor';
			});

			local BoxInner = Library:Create('Frame', {
				BackgroundColor3 = Library.BackgroundColor;
				BorderColor3 = Color3.new(0, 0, 0);

				Size = UDim2.new(1, -2, 1, -2);
				Position = UDim2.new(0, 1, 0, 1);
				ZIndex = 4;
				Parent = BoxOuter;
			});

			Library:AddToRegistry(BoxInner, {
				BackgroundColor3 = 'BackgroundColor';
			});

			local Highlight = Library:Create('Frame', {
				BackgroundColor3 = Library.AccentColor;
				BorderSizePixel = 0;
				Size = UDim2.new(1, 0, 0, 2);
				ZIndex = 10;
				Parent = BoxInner;
			});

			Library:AddToRegistry(Highlight, {
				BackgroundColor3 = 'AccentColor';
			});

			local CanCollapse = Library.GroupboxCollapse ~= false;
			local CollapseWidth = Library.IsMobile and 26 or 18;
			local CollapsePrefix = tostring(Name) .. '/tabs/';
			local CollapseKey = nil;

			local TabboxButtons = Library:Create('Frame', {
				BackgroundTransparency = 1;
				Position = UDim2.new(0, 0, 0, 1);
				Size = UDim2.new(1, CanCollapse and -CollapseWidth or 0, 0, TabHeight);
				ZIndex = 5;
				Parent = BoxInner;
			});

			Library:Create('UIListLayout', {
				FillDirection = Enum.FillDirection.Horizontal;
				HorizontalAlignment = Enum.HorizontalAlignment.Left;
				SortOrder = Enum.SortOrder.LayoutOrder;
				Parent = TabboxButtons;
			});

			local CollapseButton = Library:Create('Frame', {
				AnchorPoint = Vector2.new(1, 0);
				BackgroundColor3 = Library.MainColor;
				BorderColor3 = Color3.new(0, 0, 0);
				Position = UDim2.new(1, 0, 0, 1);
				Size = UDim2.fromOffset(CollapseWidth, TabHeight);
				Visible = CanCollapse;
				ZIndex = 8;
				Parent = BoxInner;
			});

			Library:AddToRegistry(CollapseButton, {
				BackgroundColor3 = 'MainColor';
			});

			local CollapseMark = Library:CreateLabel({
				Size = UDim2.new(1, 0, 1, 0);
				TextSize = 14;
				Text = '-';
				TextXAlignment = Enum.TextXAlignment.Center;
				ZIndex = 9;
				Parent = CollapseButton;
			});

			Tabbox.Collapsed = false;
			Tabbox.Single = false;

			function Tabbox:UpdateHeader()
				Elevate();

				local Count = 0;

				for _ in next, Tabbox.Tabs do
					Count = Count + 1;
				end;

				local Single = CanCollapse and Count == 1;

				Tabbox.Single = Single;
				TabboxButtons.Size = UDim2.new(1, (CanCollapse and not Single) and -CollapseWidth or 0, 0, TabHeight);
				CollapseButton.BackgroundTransparency = Single and 1 or 0;
				CollapseButton.BorderSizePixel = Single and 0 or 1;
				CollapseButton.Size = UDim2.fromOffset(Single and 12 or CollapseWidth, TabHeight);
				CollapseButton.Position = UDim2.new(1, Single and -6 or 0, 0, 1);
			end;

			function Tabbox:SetCollapsed(Collapsed, NoSave)
				Elevate();
				Collapsed = Collapsed == true;

				if Tabbox.Collapsed == Collapsed then
					return;
				end;

				Tabbox.Collapsed = Collapsed;
				CollapseMark.Text = Collapsed and '+' or '-';

				if Collapsed then
					for _, Tab in next, Tabbox.Tabs do
						Tab:Hide();
					end;

					for _, Option in next, Options do
						if Option.Type == 'Dropdown' then
							Option:CloseDropdown();
						end;
					end;

					for _, Close in ipairs(Library.PopupClosers) do
						pcall(Close);
					end;

					Library:HideToolTip();

					BoxOuter.Size = UDim2.new(1, 0, 0, TabHeight + 4);
				elseif Tabbox.Active then
					Tabbox.Active:Show();
				end;

				if not NoSave and CollapseKey then
					SaveGroupboxCollapsed(CollapseKey, Collapsed);
				end;
			end;

			function Tabbox:RestoreTab()
				Elevate();

				local Saved = Library.RememberTab and CollapseKey and Tabbox.Tabs[CollapseState[CollapseKey .. '/selected']];

				if not Saved or Tabbox.Active == Saved then
					return;
				end;

				if Tabbox.Collapsed then
					Tabbox.Active = Saved;
				else
					Saved:Show();
				end;
			end;

			local LastToggle = 0;

			local function ToggleCollapsed()
				if tick() - LastToggle < 0.2 then
					return;
				end;

				LastToggle = tick();
				Tabbox:SetCollapsed(not Tabbox.Collapsed);
			end;

			CollapseButton.InputBegan:Connect(function(Input)
				if Library.GroupboxCollapse == false or Library:MouseIsOverOpenedFrame(Input) then
					return;
				end;

				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					ToggleCollapsed();
				elseif Input.UserInputType == Enum.UserInputType.Touch then
					TrackTap(Input, BoxOuter:FindFirstAncestorWhichIsA('ScrollingFrame'), ToggleCollapsed);
				end;
			end);

			function Tabbox:AddTab(Name)
				local Tab = {};

				local Button = Library:Create('Frame', {
					BackgroundColor3 = Library.MainColor;
					BorderColor3 = Color3.new(0, 0, 0);
					Size = UDim2.new(0.5, 0, 1, 0);
					ZIndex = 6;
					Parent = TabboxButtons;
				});

				Library:AddToRegistry(Button, {
					BackgroundColor3 = 'MainColor';
				});

				local ButtonLabel = Library:CreateLabel({
					Size = UDim2.new(1, 0, 1, 0);
					TextSize = 14;
					Text = Name;
					TextXAlignment = Enum.TextXAlignment.Center;
					ZIndex = 7;
					Parent = Button;
				});

				local Block = Library:Create('Frame', {
					BackgroundColor3 = Library.BackgroundColor;
					BorderSizePixel = 0;
					Position = UDim2.new(0, 0, 1, 0);
					Size = UDim2.new(1, 0, 0, 1);
					Visible = false;
					ZIndex = 9;
					Parent = Button;
				});

				Library:AddToRegistry(Block, {
					BackgroundColor3 = 'BackgroundColor';
				});

				local Container = Library:Create('Frame', {
					BackgroundTransparency = 1;
					Position = UDim2.new(0, 4, 0, TabHeight + 2);
					Size = UDim2.new(1, -4, 1, -(TabHeight + 2));
					ZIndex = 1;
					Visible = false;
					Parent = BoxInner;
				});

				Library:Create('UIListLayout', {
					FillDirection = Enum.FillDirection.Vertical;
					SortOrder = Enum.SortOrder.LayoutOrder;
					Parent = Container;
				});

				function Tab:Show()
					Tabbox.Active = Tab;

					if Tabbox.Collapsed then
						Tabbox:SetCollapsed(false);
						return;
					end;

					for _, Tab in next, Tabbox.Tabs do
						Tab:Hide();
					end;

					Container.Visible = true;
					Block.Visible = true;

					Button.BackgroundColor3 = Library.BackgroundColor;
					Library.RegistryMap[Button].Properties.BackgroundColor3 = 'BackgroundColor';

					Tab:Resize();
				end;

				function Tab:Hide()
					Container.Visible = false;
					Block.Visible = false;

					Button.BackgroundColor3 = Library.MainColor;
					Library.RegistryMap[Button].Properties.BackgroundColor3 = 'MainColor';
				end;

				function Tab:Resize()
					local TabCount = 0;

					for _, Tab in next, Tabbox.Tabs do
						TabCount = TabCount + 1;
					end;

					for _, Button in next, TabboxButtons:GetChildren() do
						if not Button:IsA('UIListLayout') then
							Button.Size = UDim2.new(1 / TabCount, 0, 1, 0);
						end;
					end;

					if (not Container.Visible) then
						return;
					end;

					local Size = 0;

					for _, Element in next, Tab.Container:GetChildren() do
						if (not Element:IsA('UIListLayout')) and Element.Visible then
							Size = Size + Element.Size.Y.Offset;
						end;
					end;

					BoxOuter.Size = UDim2.new(1, 0, 0, TabHeight + 2 + Size + 2 + 2);
				end;

				Button.InputBegan:Connect(function(Input)
					local function Pick()
						if Tabbox.Single then
							ToggleCollapsed();
							return;
						end;

						Tab:Show();
						Tab:Resize();

						if Library.RememberTab and CollapseKey and CollapseState[CollapseKey .. '/selected'] ~= Name then
							SaveGroupboxCollapsed(CollapseKey .. '/selected', Name);
						end;
					end;

					if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
						Pick();
					elseif Input.UserInputType == Enum.UserInputType.Touch then
						TrackTap(Input, Button:FindFirstAncestorWhichIsA('ScrollingFrame'), Pick);
					end;
				end);

				Tab.Container = Container;
				Tabbox.Tabs[Name] = Tab;
				Tabbox:UpdateHeader();
				Tab.SearchPath = { Owner = TabSearch; Group = Name };
				Tab.SearchShow = function()
					Tab:Show();
				end;

				setmetatable(Tab, BaseGroupbox);

				Tab:AddBlank(3);
				Tab:Resize();

				if #TabboxButtons:GetChildren() == 2 then
					Tab:Show();

					local CollapseCount = 1;
					CollapseKey = CollapsePrefix .. tostring(Info.Name or Name);

					while CollapseGroups[CollapseKey] do
						CollapseCount = CollapseCount + 1;
						CollapseKey = CollapsePrefix .. tostring(Info.Name or Name) .. '#' .. CollapseCount;
					end;

					CollapseGroups[CollapseKey] = Tabbox;

					if CollapseState[CollapseKey] and CanCollapse then
						Tabbox:SetCollapsed(true, true);
					end;
				end;

				Tabbox:RestoreTab();

				return Tab;
			end;

			Tab.Tabboxes[Info.Name or ''] = Tabbox;

			return Tabbox;
		end;

		function Tab:AddLeftTabbox(Name)
			return Tab:AddTabbox({ Name = Name, Side = 1; });
		end;

		function Tab:AddRightTabbox(Name)
			return Tab:AddTabbox({ Name = Name, Side = 2; });
		end;

		TabButton.InputBegan:Connect(function(Input)
			for _, Arrow in next, TabArrows do
				if Arrow.Visible and Library:MouseIsOverFrame(Arrow, Input) then
					return;
				end;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				Tab:ShowTab();
			elseif Input.UserInputType == Enum.UserInputType.Touch then
				TrackTap(Input, TabArea, function()
					Tab:ShowTab();
				end);
			end;
		end);

	Library.TotalTabs = Library.TotalTabs + 1;
		if next(Window.Tabs) == nil then
			Tab:ShowTab();
		end;

		Window.Tabs[Name] = Tab;

		if Library.RememberTab and PendingTab == Name then
			PendingTab = nil;
			Tab:ShowTab();
		end;

		return Tab;
	end;

	if Config.Search ~= false then
		local RowHeight = Library.IsMobile and 34 or 26;
		local BoxHeight = Library.IsMobile and 21 or 17;
		local SearchActive = false;
		local HiddenTab = nil;
		local FirstEntry = nil;
		local Rows = {};

		local SearchOuter = Library:Create('Frame', {
			AnchorPoint = Vector2.new(1, 0);
			BackgroundColor3 = Library.BackgroundColor;
			BorderColor3 = Library.OutlineColor;
			Position = UDim2.new(1, -9, 0, math.floor((25 - BoxHeight) / 2));
			Size = UDim2.fromOffset(150, BoxHeight);
			ZIndex = 2;
			Parent = Inner;
		});

		Library:AddToRegistry(SearchOuter, {
			BackgroundColor3 = 'BackgroundColor';
			BorderColor3 = 'OutlineColor';
		});

		local SearchHint = Library:Create('TextLabel', {
			BackgroundTransparency = 1;
			Font = Library.Font;
			Position = UDim2.fromOffset(5, 0);
			Size = UDim2.new(1, -22, 1, 0);
			Text = 'Search';
			TextColor3 = Color3.fromRGB(150, 150, 150);
			TextSize = 13;
			TextStrokeTransparency = 1;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 3;
			Parent = SearchOuter;
		});

		local SearchBox = Library:Create('TextBox', {
			BackgroundTransparency = 1;
			ClearTextOnFocus = false;
			ClipsDescendants = true;
			Font = Library.Font;
			PlaceholderText = '';
			Position = UDim2.fromOffset(5, 0);
			Size = UDim2.new(1, -22, 1, 0);
			Text = '';
			TextColor3 = Library.FontColor;
			TextSize = 13;
			TextXAlignment = Enum.TextXAlignment.Left;
			ZIndex = 3;
			Parent = SearchOuter;
		});

		Library:ApplyTextStroke(SearchBox);
		Library:AddToRegistry(SearchBox, {
			TextColor3 = 'FontColor';
		});

		local ClearLabel = Library:CreateLabel({
			Active = true;
			AnchorPoint = Vector2.new(1, 0);
			Position = UDim2.new(1, -1, 0, 0);
			Size = UDim2.new(0, 16, 1, 0);
			Text = 'x';
			TextSize = 13;
			Visible = false;
			ZIndex = 4;
			Parent = SearchOuter;
		});

		local SearchIcon = Library:Create('Frame', {
			BackgroundTransparency = 1;
			Size = UDim2.new(1, 0, 1, 0);
			Visible = false;
			ZIndex = 3;
			Parent = SearchOuter;
		});

		local IconRing = Library:Create('Frame', {
			AnchorPoint = Vector2.new(0.5, 0.5);
			BackgroundTransparency = 1;
			Position = UDim2.new(0.5, -1, 0.5, -1);
			Size = UDim2.fromOffset(7, 7);
			ZIndex = 4;
			Parent = SearchIcon;
		});

		Library:Create('UICorner', {
			CornerRadius = UDim.new(1, 0);
			Parent = IconRing;
		});

		Library:AddToRegistry(Library:Create('UIStroke', {
			Color = Library.FontColor;
			Thickness = 1;
			Parent = IconRing;
		}), {
			Color = 'FontColor';
		});

		Library:AddToRegistry(Library:Create('Frame', {
			AnchorPoint = Vector2.new(0.5, 0.5);
			BackgroundColor3 = Library.FontColor;
			BorderSizePixel = 0;
			Position = UDim2.new(0.5, 3, 0.5, 3);
			Rotation = 45;
			Size = UDim2.fromOffset(5, 1);
			ZIndex = 4;
			Parent = SearchIcon;
		}), {
			BackgroundColor3 = 'FontColor';
		});

		local SearchCompact = false;
		local SearchExpanded = false;
		local SearchSpace = 150;
		local SearchWidth = 550;

		local function ApplySearchLayout()
			local HasText = SearchBox.Text ~= '';
			local Open = not SearchCompact or SearchExpanded or HasText;

			SearchBox.Visible = Open;
			SearchHint.Visible = Open and not HasText;
			ClearLabel.Visible = Open and HasText;
			SearchIcon.Visible = not Open;
			WindowLabel.Visible = not (SearchCompact and Open);

			if not SearchCompact then
				SearchOuter.Size = UDim2.fromOffset(SearchSpace, BoxHeight);
			elseif Open then
				SearchOuter.Size = UDim2.fromOffset(math.max(BoxHeight, math.min(220, SearchWidth - 18)), BoxHeight);
			else
				SearchOuter.Size = UDim2.fromOffset(BoxHeight, BoxHeight);
			end;

			WindowLabel.TextTruncate = Enum.TextTruncate.AtEnd;
			WindowLabel.Size = UDim2.fromOffset(math.max(0, SearchWidth - SearchOuter.Size.X.Offset - 32), 25);
		end;

		local ResultsFrame = Library:Create('ScrollingFrame', {
			BackgroundTransparency = 1;
			BorderSizePixel = 0;
			BottomImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
			TopImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png';
			CanvasSize = UDim2.new(0, 0, 0, 0);
			Position = UDim2.fromOffset(8, 8);
			Size = UDim2.new(1, -16, 1, -16);
			ScrollBarImageColor3 = Library.AccentColor;
			ScrollBarThickness = Library.IsMobile and 6 or 3;
			ScrollingDirection = Enum.ScrollingDirection.Y;
			Visible = false;
			ZIndex = 3;
			Parent = TabContainer;
		});

		Library:AddToRegistry(ResultsFrame, {
			ScrollBarImageColor3 = 'AccentColor';
		});

		Library:Create('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical;
			Padding = UDim.new(0, 4);
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = ResultsFrame;
		});

		local EmptyLabel = Library:CreateLabel({
			Position = UDim2.fromOffset(0, 12);
			Size = UDim2.new(1, 0, 0, 20);
			Text = 'No results';
			TextSize = 14;
			Visible = false;
			ZIndex = 4;
			Parent = TabContainer;
		});

		local function ResolveEntry(Entry)
			local Node = Entry.Container;

			while Node do
				local Holder = rawget(Node, 'SearchHolder');
				if Holder and not Holder.Visible then
					return nil;
				end;

				local Path = rawget(Node, 'SearchPath');
				if Path then
					if not Path.Owner.Button.Visible then
						return nil;
					end;

					return Path, Node;
				end;

				Node = rawget(Node, 'SearchParent');
			end;

			return nil;
		end;

		local function GetEntryText(Entry)
			local Text = Entry.Text;

			if type(Text) == 'function' then
				local Success, Result = pcall(Text);
				Text = Success and Result or nil;
			end;

			if Text == nil then
				return '';
			end;

			return tostring(Text);
		end;

		local function ClearRows()
			for _, Row in next, Rows do
				Row:Destroy();
			end;

			table.clear(Rows);
			FirstEntry = nil;
		end;

		local function CloseSearch(Restore)
			if not SearchActive then
				return;
			end;

			SearchActive = false;
			ResultsFrame.Visible = false;
			EmptyLabel.Visible = false;
			ClearRows();

			if Restore and HiddenTab and HiddenTab.Button.Visible then
				HiddenTab.Frame.Visible = true;
			end;

			HiddenTab = nil;

			if SearchBox.Text ~= '' then
				SearchBox.Text = '';
			end;
		end;

		EndSearch = function()
			CloseSearch(false);
		end;

		local function OpenSearch()
			if SearchActive then
				return;
			end;

			Elevate();
			SearchActive = true;

			for _, Option in next, Options do
				if Option.Type == 'Dropdown' then
					Option:CloseDropdown();
				end;
			end;

			for _, Close in ipairs(Library.PopupClosers) do
				pcall(Close);
			end;

			Library:HideToolTip();

			for _, Item in ipairs(WindowSearchTabs) do
				if Item.Frame.Visible then
					HiddenTab = Item;
					Item.Frame.Visible = false;
				end;
			end;

			ResultsFrame.Visible = true;
		end;

		local function FlashTarget(Target)
			local Flash = Library:Create('Frame', {
				BackgroundTransparency = 1;
				BorderSizePixel = 0;
				ZIndex = 30;
				Parent = ScreenGui;
			});

			local Stroke = Library:Create('UIStroke', {
				Color = Library.AccentColor;
				LineJoinMode = Enum.LineJoinMode.Miter;
				Thickness = 1;
				Parent = Flash;
			});

			local function Place()
				local Position, Size = Target.AbsolutePosition, Target.AbsoluteSize;
				Flash.Position = UDim2.fromOffset(Position.X - 3, Position.Y - 3);
				Flash.Size = UDim2.fromOffset(Size.X + 6, Size.Y + 6);
			end;

			Place();

			local Connection = Target:GetPropertyChangedSignal('AbsolutePosition'):Connect(Place);

			TweenService:Create(Stroke, TweenInfo.new(1.4, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Transparency = 1 }):Play();

			task.wait(1.4);

			Connection:Disconnect();
			Flash:Destroy();
		end;

		local function JumpTo(Entry)
			local Path, Node = ResolveEntry(Entry);

			if not Path then
				return;
			end;

			CloseSearch(false);
			Path.Owner.Tab:ShowTab();

			local Show = rawget(Node, 'SearchShow');
			if Show then
				Show();
			end;

			local Target = Entry.Target;

			Library:Spawn(function()
				RenderStepped:Wait();
				RenderStepped:Wait();

				if Library.Unloaded or not Target.Parent then
					return;
				end;

				Elevate();

				local TabButton = Path.Owner.Button;
				local Left = TabButton.AbsolutePosition.X - TabArea.AbsolutePosition.X;

				if Left < ArrowWidth or Left + TabButton.AbsoluteSize.X > TabArea.AbsoluteSize.X - ArrowWidth then
					TabArea.CanvasPosition = Vector2.new(math.max(0, Left + TabArea.CanvasPosition.X - ArrowWidth - 8), 0);
				end;

				local Side = Target:FindFirstAncestorWhichIsA('ScrollingFrame');

				if Side then
					local Max = math.max(0, Side.CanvasSize.Y.Offset - Side.AbsoluteSize.Y);
					local Y = Target.AbsolutePosition.Y - Side.AbsolutePosition.Y + Side.CanvasPosition.Y - Side.AbsoluteSize.Y / 2;

					Side.CanvasPosition = Vector2.new(0, math.clamp(Y, 0, Max));
					RenderStepped:Wait();
				end;

				if Library.Unloaded or not Outer.Visible then
					return;
				end;

				FlashTarget(Target);
			end);
		end;

		local function RefreshResults(Query)
			ClearRows();

			local Matches = {};
			local Words = {};
			local BestRank = 0;

			for Word in Query:lower():gmatch('%w+') do
				table.insert(Words, ' ' .. Word);
			end;

			local function HasWords(Text)
				if #Words == 0 then
					return false;
				end;

				Text = ' ' .. Text:gsub('[^%w]+', ' ');

				for _, Word in ipairs(Words) do
					if not Text:find(Word, 1, true) then
						return false;
					end;
				end;

				return true;
			end;

			for Index, Entry in ipairs(SearchEntries) do
				local Path = ResolveEntry(Entry);
				local Text = Path and GetEntryText(Entry) or '';

				if Text ~= '' then
					local Lower = Text:lower();
					local Rank, Score = nil, nil;

					if HasWords(Lower) then
						Rank = 2;
						Score = Library:FuzzyScore(Query, Text) or 0;
					elseif HasWords(tostring(Path.Group or ''):lower()) then
						Rank = 1;
						Score = 0;
					else
						Score = Library:FuzzyScore(Query, Text);
						Rank = Score and 0 or nil;
					end;

					if Rank then
						BestRank = math.max(BestRank, Rank);
						table.insert(Matches, { Entry = Entry; Text = Text; Lower = Lower; Path = Path; Rank = Rank; Score = Score; Index = Index });
					end;
				end;
			end;

			if BestRank > 0 then
				for Index = #Matches, 1, -1 do
					if Matches[Index].Rank == 0 then
						table.remove(Matches, Index);
					end;
				end;
			end;

			table.sort(Matches, function(A, B)
				if A.Rank ~= B.Rank then
					return A.Rank > B.Rank;
				end;

				if A.Score ~= B.Score then
					return A.Score > B.Score;
				end;

				if A.Lower ~= B.Lower then
					return A.Lower < B.Lower;
				end;

				return A.Index < B.Index;
			end);

			local Count = math.min(#Matches, 40);

			for Index = 1, Count do
				local Match = Matches[Index];
				local Entry = Match.Entry;
				local Group = Match.Path.Group;
				local Where = Match.Path.Owner.Name;

				if type(Group) == 'string' and Group ~= '' then
					Where = Where .. ' / ' .. Group;
				end;

				local Row = Library:Create('Frame', {
					Active = true;
					BackgroundColor3 = Library.BackgroundColor;
					BorderColor3 = Library.OutlineColor;
					BorderMode = Enum.BorderMode.Inset;
					LayoutOrder = Index;
					Size = UDim2.new(1, -6, 0, RowHeight);
					ZIndex = 4;
					Parent = ResultsFrame;
				});

				Library:AddToRegistry(Row, {
					BackgroundColor3 = 'BackgroundColor';
					BorderColor3 = 'OutlineColor';
				});

				Library:CreateLabel({
					Position = UDim2.fromOffset(8, 0);
					Size = UDim2.new(0.6, -8, 1, 0);
					Text = Match.Text;
					TextSize = 14;
					TextTruncate = Enum.TextTruncate.AtEnd;
					TextXAlignment = Enum.TextXAlignment.Left;
					ZIndex = 5;
					Parent = Row;
				});

				Library:Create('TextLabel', {
					BackgroundTransparency = 1;
					Font = Library.Font;
					Position = UDim2.new(0.6, 0, 0, 0);
					Size = UDim2.new(0.4, -8, 1, 0);
					Text = Where;
					TextColor3 = Color3.fromRGB(150, 150, 150);
					TextSize = 13;
					TextStrokeTransparency = 1;
					TextTruncate = Enum.TextTruncate.AtEnd;
					TextXAlignment = Enum.TextXAlignment.Right;
					ZIndex = 5;
					Parent = Row;
				});

				Library:OnHighlight(Row, Row,
					{ BorderColor3 = 'AccentColor' },
					{ BorderColor3 = 'OutlineColor' }
				);

				Row.InputBegan:Connect(function(Input)
					if Input.UserInputType == Enum.UserInputType.MouseButton1 then
						JumpTo(Entry);
					elseif Input.UserInputType == Enum.UserInputType.Touch then
						TrackTap(Input, ResultsFrame, function()
							JumpTo(Entry);
						end);
					end;
				end);

				table.insert(Rows, Row);
			end;

			FirstEntry = Matches[1] and Matches[1].Entry or nil;

			ResultsFrame.CanvasSize = UDim2.fromOffset(0, Count * (RowHeight + 4));
			ResultsFrame.CanvasPosition = Vector2.zero;
			EmptyLabel.Visible = Count == 0;
		end;

		SearchBox:GetPropertyChangedSignal('Text'):Connect(function()
			local Query = (SearchBox.Text:gsub('^%s+', ''):gsub('%s+$', ''));

			if SearchCompact and SearchBox.Text == '' and not SearchBox:IsFocused() then
				SearchExpanded = false;
			end;

			ApplySearchLayout();

			if Query == '' then
				CloseSearch(true);
				return;
			end;

			OpenSearch();
			RefreshResults(Query);
		end);

		SearchBox.FocusLost:Connect(function(EnterPressed)
			if EnterPressed and SearchActive and FirstEntry then
				JumpTo(FirstEntry);
			end;

			if SearchCompact and SearchBox.Text == '' then
				SearchExpanded = false;
				ApplySearchLayout();
			end;
		end);

		local function FocusSearch()
			if SearchCompact and not SearchExpanded then
				SearchExpanded = true;
				ApplySearchLayout();
			end;

			Library:Spawn(function()
				RenderStepped:Wait();

				if Library.Unloaded or not Outer.Visible then
					return;
				end;

				Elevate();
				SearchBox:CaptureFocus();
			end);
		end;

		SearchOuter.InputBegan:Connect(function(Input)
			if not SearchCompact or SearchBox.Visible then
				return;
			end;

			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				FocusSearch();
			end;
		end);

		if not Library.IsMobile and Config.SearchKeybind ~= false then
			Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
				if Input.KeyCode ~= Enum.KeyCode.F or not Outer.Visible or SearchBox:IsFocused() then
					return;
				end;

				if InputService:IsKeyDown(Enum.KeyCode.LeftControl) or InputService:IsKeyDown(Enum.KeyCode.RightControl) then
					FocusSearch();
				end;
			end));
		end;

		ClearLabel.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
				SearchBox.Text = '';
			end;
		end);

		LayoutSearch = function()
			local Width = Outer.AbsoluteSize.X;

			if Width <= 0 then
				Width = Outer.Size.X.Offset;
			end;

			local TitleWidth = Library:GetTextBounds(WindowLabel.Text, Library.Font, 16);

			SearchWidth = Width;
			SearchSpace = math.min(150, Width - TitleWidth - 36);
			SearchCompact = SearchSpace < 70;

			if not SearchCompact then
				SearchExpanded = false;
			end;

			ApplySearchLayout();
		end;

		Outer:GetPropertyChangedSignal('AbsoluteSize'):Connect(LayoutSearch);
		LayoutSearch();

		function Window:SetSearch(Text)
			Elevate();
			SearchBox.Text = tostring(Text == nil and '' or Text);
		end;
	end;

	local ModalElement = Library:Create('TextButton', {
		BackgroundTransparency = 1;
		Size = UDim2.new(0, 0, 0, 0);
		Visible = true;
		Text = '';
		Modal = false;
		Parent = ScreenGui;
	});

	local Toggled = false;
	local Fading = false;

	function Library:Toggle()
		if Fading then
			return;
		end;

		Fading = true;
		Toggled = (not Toggled);
		Library.Toggled = Toggled;
		ModalElement.Modal = Toggled;

		if Library.RememberMenu and (UISettings.MenuHidden == true) ~= (not Toggled) then
			UISettings.MenuHidden = not Toggled or nil;
			SaveUISettings();
		end;

		if Toggled then

			Outer.Visible = true;

			if Library.ShowCustomCursor and Drawing then
				local Cursor = Drawing.new("Triangle")
				Cursor.Thickness = 1
				Cursor.Filled = true
				Cursor.Visible = true
				local CursorOutline = Drawing.new("Triangle")
				CursorOutline.Thickness = 1
				CursorOutline.Filled = false
				CursorOutline.Color = Color3.new(0, 0, 0)
				CursorOutline.Visible = true

				local OldMouseIconState = InputService.MouseIconEnabled
				RunService:BindToRenderStep("LinoriaCursor", Enum.RenderPriority.Camera.Value - 1, function()
					InputService.MouseIconEnabled = false
					local mPos = InputService:GetMouseLocation()
					local X, Y = mPos.X, mPos.Y
					Cursor.Color = Library.AccentColor
					Cursor.PointA = Vector2.new(X, Y)
					Cursor.PointB = Vector2.new(X + 16, Y + 6)
					Cursor.PointC = Vector2.new(X + 6, Y + 16)
					CursorOutline.PointA = Cursor.PointA
					CursorOutline.PointB = Cursor.PointB
					CursorOutline.PointC = Cursor.PointC
					if not (Toggled and ScreenGui.Parent and Library.ShowCustomCursor) then
						InputService.MouseIconEnabled = OldMouseIconState
						pcall(Cursor.Remove or Cursor.Destroy, Cursor)
						pcall(CursorOutline.Remove or CursorOutline.Destroy, CursorOutline)
						RunService:UnbindFromRenderStep("LinoriaCursor")
					end
				end)
			end
		end;

		for _, Option in Options do
			if Option.Type == 'Dropdown' then
				Option:CloseDropdown()
			end
		end

		for _, Close in ipairs(Library.PopupClosers) do
			pcall(Close);
		end

		Library:HideToolTip();

		Elevate();

		Outer.Visible = Toggled;

		Fading = false;
	end

	Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
		if Library.Window ~= Window then
			return;
		end;

		if type(Library.ToggleKeybind) == 'table' and Library.ToggleKeybind.Type == 'KeyPicker' then
			if Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == Library.ToggleKeybind.Value and not Library.ToggleKeybind.Picking and not InputService:GetFocusedTextBox() then
				task.spawn(Library.Toggle)
			end
		elseif Input.KeyCode == Enum.KeyCode.RightControl or (Input.KeyCode == Enum.KeyCode.RightShift and (not Processed)) then
			task.spawn(Library.Toggle)
		end
	end));

	if Library.IsMobile then
		local Dock = Library:Create('Frame', {
			AutomaticSize = Enum.AutomaticSize.XY;
			BackgroundTransparency = 1;
			Position = UDim2.fromScale(0.008, 0.45);
			Size = UDim2.fromOffset(0, 0);
			ZIndex = 200;
			Parent = ScreenGui;
		});

		Library:Create('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical;
			Padding = UDim.new(0, 8);
			SortOrder = Enum.SortOrder.LayoutOrder;
			Parent = Dock;
		});

		local function CreateDockButton(Text, Order, Height)
			local ButtonOuter = Library:Create('Frame', {
				BackgroundColor3 = Color3.new(0, 0, 0);
				BorderColor3 = Color3.new(0, 0, 0);
				LayoutOrder = Order;
				Size = UDim2.fromOffset(100, Height);
				ZIndex = 200;
				Parent = Dock;
			});

			local ButtonInner = Library:Create('Frame', {
				BackgroundColor3 = Library.MainColor;
				BorderColor3 = Library.AccentColor;
				BorderMode = Enum.BorderMode.Inset;
				Size = UDim2.new(1, 0, 1, 0);
				ZIndex = 201;
				Parent = ButtonOuter;
			});

			Library:AddToRegistry(ButtonInner, {
				BackgroundColor3 = 'MainColor';
				BorderColor3 = 'AccentColor';
			});

			local ButtonFill = Library:Create('Frame', {
				BackgroundColor3 = Color3.new(1, 1, 1);
				BorderSizePixel = 0;
				Position = UDim2.new(0, 1, 0, 1);
				Size = UDim2.new(1, -2, 1, -2);
				ZIndex = 202;
				Parent = ButtonInner;
			});

			local Gradient = Library:Create('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
					ColorSequenceKeypoint.new(1, Library.MainColor),
				});
				Rotation = -90;
				Parent = ButtonFill;
			});

			Library:AddToRegistry(Gradient, {
				Color = function()
					return ColorSequence.new({
						ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
						ColorSequenceKeypoint.new(1, Library.MainColor),
					});
				end
			});

			local Button = Library:Create('TextButton', {
				AutoButtonColor = false;
				BackgroundTransparency = 1;
				Font = Library.Font;
				Size = UDim2.new(1, 0, 1, 0);
				Text = Text;
				TextColor3 = Library.FontColor;
				TextSize = 15;
				TextStrokeTransparency = 0;
				ZIndex = 203;
				Parent = ButtonFill;
			});

			Library:AddToRegistry(Button, {
				TextColor3 = 'FontColor';
			});

			return ButtonOuter, Button, ButtonInner, ButtonFill;
		end;

		local GripOuter, GripButton, GripInner, GripFill = CreateDockButton('Hide', 1, 26);
		local ToggleUIOuter, ToggleUIButton, ToggleUIInner, ToggleUIFill = CreateDockButton('Toggle UI', 2, 38);
		local LockUIOuter, LockUIButton, LockUIInner, LockUIFill = CreateDockButton(Library.CantDragForced and 'Unlock UI' or 'Lock UI', 3, 38);

		Library.LockUILabel = LockUIButton;

		ToggleUIButton.MouseButton1Click:Connect(function()
			task.spawn(Library.Toggle);
		end);

		LockUIButton.MouseButton1Click:Connect(function()
			Library:SetUILocked(not Library.CantDragForced);
			Library:Notify(Library.CantDragForced and 'Locked UI' or 'Unlocked UI', 2);
		end);

		local function ClampDock(X, Y)
			local Screen = ScreenGui.AbsoluteSize;
			local Size = Dock.AbsoluteSize;

			return math.clamp(X, 0, math.max(0, Screen.X - Size.X)), math.clamp(Y, 0, math.max(0, Screen.Y - Size.Y));
		end;

		local function PlaceDock(X, Y)
			X, Y = ClampDock(X, Y);

			local Screen = ScreenGui.AbsoluteSize;

			if Screen.X > 0 and Screen.Y > 0 then
				Dock.Position = UDim2.fromScale(X / Screen.X, Y / Screen.Y);
			else
				Dock.Position = UDim2.fromOffset(X, Y);
			end;
		end;

		local function KeepDockOnScreen()
			task.defer(function()
				local Position = Dock.AbsolutePosition;
				PlaceDock(Position.X, Position.Y);
			end);
		end;

		local DockParts = {
			{ GripOuter, GripButton, GripInner, GripFill };
			{ ToggleUIOuter, ToggleUIButton, ToggleUIInner, ToggleUIFill };
			{ LockUIOuter, LockUIButton, LockUIInner, LockUIFill };
		};
		local DockPins = {};
		local DockHidden = false;
		local DockIdle = false;
		local DockBusy = false;
		local DockVersion = 0;

		local function ApplyDockGoal(Object, Goal, Instant)
			if Instant then
				for Property, Value in next, Goal do
					Object[Property] = Value;
				end;
			else
				TweenService:Create(Object, TweenInfo.new(0.25), Goal):Play();
			end;
		end;

		local function RefreshDockLook(Instant)
			local Fade = 0;

			if DockIdle and Library.DockFade ~= false then
				Fade = math.clamp(tonumber(Library.DockFadeTransparency) or 0.6, 0, 0.9);
			end;

			for Index, Parts in ipairs(DockParts) do
				local Dim = Index == 1 and DockHidden;
				local Back = math.max(Fade, Dim and 0.5 or 0);

				ApplyDockGoal(Parts[1], { BackgroundTransparency = Back }, Instant);
				ApplyDockGoal(Parts[3], { BackgroundTransparency = Back }, Instant);
				ApplyDockGoal(Parts[4], { BackgroundTransparency = Back }, Instant);
				ApplyDockGoal(Parts[2], { TextTransparency = math.max(Fade, Dim and 0.35 or 0); TextStrokeTransparency = Fade }, Instant);
			end;
		end;

		local function WakeDock()
			DockVersion = DockVersion + 1;

			local Version = DockVersion;

			if DockIdle then
				DockIdle = false;
				RefreshDockLook(false);
			end;

			if Library.DockFade == false then
				return;
			end;

			task.delay(math.max(tonumber(Library.DockFadeDelay) or 4, 0.5), function()
				if Version ~= DockVersion or DockBusy or Library.Unloaded then
					return;
				end;

				Elevate();
				DockIdle = true;
				RefreshDockLook(false);
			end);
		end;

		ToggleUIButton.InputBegan:Connect(WakeDock);
		LockUIButton.InputBegan:Connect(WakeDock);

		local function SetDockHidden(Hidden, Save)
			ToggleUIOuter.Visible = not Hidden;
			LockUIOuter.Visible = not Hidden;

			for _, Pin in ipairs(DockPins) do
				Pin.Outer.Visible = not Hidden;
			end;

			GripOuter.Size = Hidden and UDim2.fromOffset(30, 30) or UDim2.fromOffset(100, 26);
			GripButton.Text = Hidden and '+' or 'Hide';
			DockHidden = Hidden;
			RefreshDockLook(false);

			if Save then
				UISettings.SideHidden = Hidden;
				SaveUISettings();
			end;

			KeepDockOnScreen();
		end;

		Library.MaxPins = 3;

		function Library.UnpinFromDock(Toggle)
			Elevate();

			if type(Toggle) ~= 'table' then
				Toggle = Toggles[Toggle];
			end;

			for Index, Pin in ipairs(DockPins) do
				if Pin.Toggle == Toggle then
					table.remove(DockPins, Index);

					local Part = table.find(DockParts, Pin.Parts);

					if Part then
						table.remove(DockParts, Part);
					end;

					Pin.Connection:Disconnect();
					Pin.Outer:Destroy();
					Toggle.Pinned = false;

					KeepDockOnScreen();

					return true;
				end;
			end;

			return false;
		end;

		function Library.PinToDock(Toggle, Text)
			Elevate();

			if type(Toggle) ~= 'table' then
				Toggle = Toggles[Toggle];
			end;

			if type(Toggle) ~= 'table' or Toggle.Type ~= 'Toggle' then
				return false;
			end;

			Text = tostring(Text or (Toggle.TextLabel and Toggle.TextLabel.Text) or 'Toggle');

			for _, Pin in ipairs(DockPins) do
				if Pin.Toggle == Toggle then
					Pin.Button.Text = Text;
					return true;
				end;
			end;

			if #DockPins >= (tonumber(Library.MaxPins) or 3) then
				return false;
			end;

			Library.PinOrder = (Library.PinOrder or 10) + 1;

			local Outer, Button, Inner, Fill = CreateDockButton(Text, Library.PinOrder, 32);
			local Pin = { Toggle = Toggle; Outer = Outer; Button = Button; Parts = { Outer, Button, Inner, Fill } };

			Button.Position = UDim2.fromOffset(4, 0);
			Button.Size = UDim2.new(1, -8, 1, 0);
			Button.TextSize = 14;
			Button.TextTruncate = Enum.TextTruncate.AtEnd;
			Outer.Visible = not DockHidden;

			Button.InputBegan:Connect(WakeDock);
			Button.MouseButton1Click:Connect(function()
				Elevate();
				Toggle:Click();
			end);

			Pin.Connection = Toggle:OnChanged(function()
				Elevate();

				local Color = Toggle.Value and 'AccentColor' or 'FontColor';
				local Registered = Library.RegistryMap[Button];

				Button.TextColor3 = Library[Color];

				if Registered then
					Registered.Properties.TextColor3 = Color;
				end;
			end);

			table.insert(DockPins, Pin);
			table.insert(DockParts, Pin.Parts);
			Toggle.Pinned = true;

			RefreshDockLook(true);
			KeepDockOnScreen();

			return true;
		end;

		function Library.ApplySideDock()
			Elevate();

			if UISettings.DockX and UISettings.DockY then
				Dock.Position = UDim2.fromScale(UISettings.DockX, UISettings.DockY);
			else
				Dock.Position = UDim2.fromScale(0.008, 0.45);
			end;
			SetDockHidden(UISettings.SideHidden == true, false);
			WakeDock();
		end;

		local function GetPointer(Input)
			if Input.UserInputType == Enum.UserInputType.Touch then
				return Vector2.new(Input.Position.X, Input.Position.Y);
			end;

			return Vector2.new(Mouse.X, Mouse.Y);
		end;

		local function IsPointerDown(Input)
			if Input.UserInputType == Enum.UserInputType.Touch then
				return Input.UserInputState ~= Enum.UserInputState.End and Input.UserInputState ~= Enum.UserInputState.Cancel;
			end;

			return InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1);
		end;

		GripButton.InputBegan:Connect(function(Input)
			if Input.UserInputType ~= Enum.UserInputType.Touch and Input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return;
			end;

			local Start = GetPointer(Input);
			local DockStart = Dock.AbsolutePosition;
			local Moved = false;

			DockBusy = true;
			WakeDock();

			while IsPointerDown(Input) do
				local Delta = GetPointer(Input) - Start;

				if not Moved and Delta.Magnitude > 8 then
					Moved = true;
					Library.CanDrag = false;
				end;

				if Moved then
					local X, Y = ClampDock(DockStart.X + Delta.X, DockStart.Y + Delta.Y);
					Dock.Position = UDim2.fromOffset(X, Y);
				end;

				RenderStepped:Wait();
			end;

			if Moved then
				local Position = Dock.AbsolutePosition;
				PlaceDock(Position.X, Position.Y);

				local Screen = ScreenGui.AbsoluteSize;
				if Screen.X > 0 and Screen.Y > 0 then
					UISettings.DockX = Dock.Position.X.Scale;
					UISettings.DockY = Dock.Position.Y.Scale;
					SaveUISettings();
				end;

				if not Library.PickerOpen then
					Library.CanDrag = true;
				end;
			else
				SetDockHidden(ToggleUIOuter.Visible, true);
			end;

			DockBusy = false;
			WakeDock();
		end);

		ScreenGui:GetPropertyChangedSignal('AbsoluteSize'):Connect(KeepDockOnScreen);

		Library.ApplySideDock();
	end

	if Config.AutoShow then
		local Resolved = false;

		local function ShowMenu()
			if Resolved then
				return;
			end;

			Resolved = true;
			Library.ResolveMenuState = nil;

			if Library.Unloaded then
				return;
			end;

			Elevate();

			if Library.RememberMenu and UISettings.MenuHidden == true then
				Library.HideNotified = true;

				if Library.IsMobile then
					Library:Notify({ Text = 'Menu is hidden. Tap Toggle UI to show it'; Time = 8; Key = 'MenuHidden' });
				else
					Library:Notify({ Text = ('Menu is hidden. Press %s to show it'):format(UISettings.MenuKeybind or Library:GetMenuKeybindText()); Time = 8; Key = 'MenuHidden' });
				end;

				return;
			end;

			task.spawn(Library.Toggle);
		end;

		if Library.RememberMenu and not UISettingsFile then
			Library.ResolveMenuState = ShowMenu;
			task.delay(3, ShowMenu);
		else
			ShowMenu();
		end;
	end

	if Library.IsMobile then
		local BaseSize = nil;

		local function FitWindow()
			local Screen = ScreenGui.AbsoluteSize;

			if Screen.X <= 0 or Screen.Y <= 0 then
				return;
			end;

			local Base = BaseSize or Outer.AbsoluteSize;
			BaseSize = Base;

			local OldWidth, OldHeight = Outer.AbsoluteSize.X, Outer.AbsoluteSize.Y;
			local Width = math.min(Base.X, Screen.X - 16);
			local Height = math.min(Base.Y, Screen.Y - 16);
			local Anchor = Outer.AnchorPoint;
			local Position = Outer.Position;

			local Left = Position.X.Scale * Screen.X + Position.X.Offset - Anchor.X * OldWidth;
			local Top = Position.Y.Scale * Screen.Y + Position.Y.Offset - Anchor.Y * OldHeight;

			Left = math.clamp(Left, 8, math.max(8, Screen.X - Width - 8));
			Top = math.clamp(Top, 8, math.max(8, Screen.Y - Height - 8));

			Outer.Size = UDim2.fromOffset(Width, Height);
			Outer.Position = UDim2.fromOffset(Left + Anchor.X * Width, Top + Anchor.Y * Height);
		end;

		task.defer(FitWindow);
		Library:GiveSignal(ScreenGui:GetPropertyChangedSignal('AbsoluteSize'):Connect(FitWindow));
	end;

	if not Library.IsMobile and Config.KeybindNotify ~= false then
		Library:Spawn(function()
			local Started = os.clock();

			while not UISettingsFile and os.clock() - Started < 3 do
				task.wait(0.1);
			end;

			task.wait(1);

			if not Library.Unloaded and not Library.HideNotified then
				Library:Notify(('Press %s to hide the menu'):format(Library:GetMenuKeybindText()), 10);
			end;
		end);
	end;

	Window.Holder = Outer;

	Library.Window = Window;
	return Window;
end;

local function OnPlayerChange(Leaving)
	local PlayerList = GetPlayersString(Leaving);

	for _, Value in next, table.clone(Options) do
		if Value.Type == 'Dropdown' and Value.SpecialType == 'Player' then
			Value:SetValues(PlayerList);
		end;
	end;
end;

local function OnTeamChange(Leaving)
	local TeamList = GetTeamsString(Leaving);

	for _, Value in next, table.clone(Options) do
		if Value.Type == 'Dropdown' and Value.SpecialType == 'Team' then
			Value:SetValues(TeamList);
		end;
	end;
end;

Library:GiveSignal(Players.PlayerAdded:Connect(function()
	OnPlayerChange();
end));
Library:GiveSignal(Players.PlayerRemoving:Connect(function(Player)
	OnPlayerChange(Player);
end));
Library:GiveSignal(Teams.ChildAdded:Connect(function(Child)
	if Child:IsA('Team') then
		OnTeamChange();
	end;
end));
Library:GiveSignal(Teams.ChildRemoved:Connect(function(Child)
	if Child:IsA('Team') then
		OnTeamChange(Child);
	end;
end));

local DebugProviders = {};

function Library:AddDebugInfo(Name, Value)
	for _, Item in ipairs(DebugProviders) do
		if Item.Name == Name then
			Item.Value = Value;
			return;
		end;
	end;

	table.insert(DebugProviders, { Name = Name; Value = Value });
end;

function Library:GetDebugInfo()
	Elevate();

	local Lines = {};

	local function Add(Text)
		table.insert(Lines, Text);
	end;

	local function Short(Value)
		local Text = tostring(Value):gsub('[\r\n]+', ' ');

		if #Text > 120 then
			Text = Text:sub(1, 117) .. '...';
		end;

		return Text;
	end;

	local function Try(Func, Fallback)
		local Success, A, B = pcall(Func);

		if Success and A ~= nil then
			return A, B;
		end;

		return Fallback;
	end;

	local Ignore = type(Library.SaveManager) == 'table' and type(Library.SaveManager.Ignore) == 'table' and Library.SaveManager.Ignore or {};

	local function Skip(Idx)
		local Name = tostring(Idx);
		return Ignore[Idx] == true or Name:find('^SaveManager_') ~= nil or Name:find('^ThemeManager_') ~= nil;
	end;

	local function SortedKeys(Source, Filter)
		local Keys = {};

		for Idx, Object in next, Source do
			if type(Object) == 'table' and not Skip(Idx) and Filter(Object) then
				table.insert(Keys, Idx);
			end;
		end;

		table.sort(Keys, function(A, B)
			return tostring(A) < tostring(B);
		end);

		return Keys;
	end;

	local Window = Library.Window;
	local ExecutorName, ExecutorVersion = Try(function()
		return (identifyexecutor or getexecutorname)();
	end, 'Unknown');
	local Screen = ScreenGui.AbsoluteSize;

	Add(Short(Window and Window.Title or 'Linoria'));
	Add('Time: ' .. Try(function() return os.date('%Y-%m-%d %H:%M:%S'); end, '?'));
	Add('Executor: ' .. Short(ExecutorName) .. (ExecutorVersion and ' ' .. Short(ExecutorVersion) or ''));
	Add('Platform: ' .. Short(Try(function() return Library.DevicePlatform.Name; end, 'Unknown')) .. (Library.IsMobile and ' (mobile)' or ''));
	Add('Place: ' .. tostring(game.PlaceId) .. ' | Game: ' .. tostring(game.GameId));
	Add('Screen: ' .. math.floor(Screen.X) .. 'x' .. math.floor(Screen.Y));
	Add('Tab: ' .. Short(Library.ActiveTab));

	if type(Library.SaveManager) == 'table' and Library.SaveManager.CurrentConfig then
		Add('Config: ' .. Short(Library.SaveManager.CurrentConfig) .. (Library.SaveManager.AutoSave and ' (autosave)' or ''));
	end;

	for _, Item in ipairs(DebugProviders) do
		local Value = Item.Value;

		if type(Value) == 'function' then
			Value = Try(Value, '?');
		end;

		Add(Short(Item.Name) .. ': ' .. Short(Value));
	end;

	local Enabled = SortedKeys(Toggles, function(Object)
		return Object.Type == 'Toggle' and Object.Value == true;
	end);

	for Index, Idx in ipairs(Enabled) do
		Enabled[Index] = tostring(Idx);
	end;

	Add('');
	Add('Toggles on (' .. #Enabled .. '): ' .. (#Enabled > 0 and table.concat(Enabled, ', ') or 'none'));

	local Dropdowns = SortedKeys(Options, function(Object)
		return Object.Type == 'Dropdown' or Object.Type == 'Segmented';
	end);

	if #Dropdowns > 0 then
		local Empty = {};

		Add('');
		Add('Dropdowns:');

		for _, Idx in ipairs(Dropdowns) do
			local Value = Options[Idx].Value;

			if type(Value) == 'table' then
				local Picked, Missing = {}, {};
				local Values = type(Options[Idx].Values) == 'table' and Options[Idx].Values or {};

				for _, Item in ipairs(Values) do
					table.insert(Value[Item] and Picked or Missing, tostring(Item));
				end;

				local Total = #Values;
				local Joined = table.concat(Picked, ', ');

				if #Picked == 0 then
					Value = 'none';
				elseif Total > 1 and #Picked == Total then
					Value = 'all (' .. Total .. ')';
				elseif #Missing < #Picked then
					Value = 'all (' .. Total .. ') except ' .. table.concat(Missing, ', ');
				else
					Value = Joined;
				end;
			elseif Value == nil then
				Value = 'none';
			end;

			if Value == 'none' then
				table.insert(Empty, tostring(Idx));
			else
				Add('  ' .. tostring(Idx) .. ' = ' .. (tostring(Value):gsub('[\r\n]+', ' ')));
			end;
		end;

		if #Empty > 0 then
			Add('  none: ' .. table.concat(Empty, ', '));
		end;
	end;

	local Sliders = SortedKeys(Options, function(Object)
		return Object.Type == 'Slider' or Object.Type == 'Stepper';
	end);

	if #Sliders > 0 then
		Add('');
		Add('Sliders:');

		for _, Idx in ipairs(Sliders) do
			Add('  ' .. tostring(Idx) .. ' = ' .. Short(Options[Idx].Value));
		end;
	end;

	Add('');

	if #Library.ErrorLog > 0 then
		Add('Errors (last ' .. #Library.ErrorLog .. '):');

		for _, Item in ipairs(Library.ErrorLog) do
			Add('  [' .. Item.Time .. '] ' .. Short(Item.Text));
		end;
	else
		Add('Errors: none');
	end;

	return HidePlayer(table.concat(Lines, '\n'));
end;

function Library:SaveDebugInfo(Path)
	local Text = Library:GetDebugInfo();

	if not writefile then
		Library:Notify('Your executor cannot save files', 3, nil, 'error');
		return false, Text;
	end;

	if type(Path) ~= 'string' or Path == '' then
		Path = Library.DebugInfoFile;
	end;

	if type(Path) ~= 'string' or Path == '' then
		local Manager = Library.SaveManager;
		local Root = type(Manager) == 'table' and type(Manager.Folder) == 'string' and Manager.Folder:match('^[^/]+');

		Path = (Root and Root .. '/' or '') .. 'debug.txt';
	end;

	EnsureFolder(Path);

	if not pcall(writefile, Path, Text) then
		Library:Notify('Failed to save debug info', 3, nil, 'error');
		return false, Text;
	end;

	Library:Notify('Saved debug info to ' .. Path, 6, nil, 'success');
	return true, Text, Path;
end;

function Library:CopyDebugInfo(Plain)
	local Text = Library:GetDebugInfo();
	local Clipboard = setclipboard or toclipboard;

	if not Clipboard then
		if writefile then
			return Library:SaveDebugInfo();
		end;

		Library:Notify('Your executor cannot copy to the clipboard', 3, nil, 'error');
		return false, Text;
	end;

	local Success = pcall(Clipboard, Plain and Text or '```\n' .. Text .. '\n```');

	if not Success then
		Library:Notify('Failed to copy debug info', 3, nil, 'error');
		return false, Text;
	end;

	Library:Notify('Copied debug info', 3, nil, 'success');
	return true, Text;
end;

getgenv().Library = Library
return Library
