
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	local function resolveGuiParent()
		local coreGui = game:GetService("CoreGui")
		if typeof(gethui) == "function" then
			local ok, uiParent = pcall(gethui)
			if ok and typeof(uiParent) == "Instance" then
				return uiParent
			end
		end
		return coreGui
	end

	local function safeFindFirstChild(parent, childName, recursive)
		if typeof(parent) ~= "Instance" then
			return nil
		end
		local ok, found = pcall(function()
			return parent:FindFirstChild(childName, recursive)
		end)
		if ok then
			return found
		end
		return nil
	end

	local function getUiParents()
		local parents = {}
		local seen = {}
		local function addParent(instance)
			if typeof(instance) ~= "Instance" then
				return
			end
			if seen[instance] then
				return
			end
			seen[instance] = true
			table.insert(parents, instance)
		end

		if typeof(gethui) == "function" then
			local ok, uiParent = pcall(gethui)
			if ok then
				addParent(uiParent)
			end
		end

		addParent(game:GetService("CoreGui"))

		local players = game:GetService("Players")
		local localPlayer = players.LocalPlayer
		if localPlayer then
			addParent(localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 2))
		end

		return parents
	end

	local function attachGui(gui)
		for _, parent in ipairs(getUiParents()) do
			local ok = pcall(function()
				gui.Parent = parent
			end)
			if ok and gui.Parent == parent then
				return true
			end
		end
		return false
	end

	local function findExistingGui(guiName)
		for _, parent in ipairs(getUiParents()) do
			local found = safeFindFirstChild(parent, guiName)
			if found then
				return found
			end
		end
		return nil
	end

	local g = getinfo or debug.getinfo
	local h = {}
	local x, y
	local function noVirtualize(callback)
		if typeof(callback) ~= "function" then
			return callback
		end

		local macroFn = nil
		if typeof(getrenv) == "function" then
			local ok, env = pcall(getrenv)
			if ok and typeof(env) == "table" then
				macroFn = rawget(env, "LPH_NO_VIRTUALIZE")
			end
		end

		if typeof(macroFn) == "function" then
			local ok, wrapped = pcall(macroFn, callback)
			if ok and typeof(wrapped) == "function" then
				return wrapped
			end
		end

		return callback
	end

	local function noUpvalues(callback)
		if typeof(callback) ~= "function" then
			return callback
		end

		local macroFn = nil
		if typeof(getrenv) == "function" then
			local ok, env = pcall(getrenv)
			if ok and typeof(env) == "table" then
				macroFn = rawget(env, "LPH_NO_UPVALUES")
			end
		end

		if typeof(macroFn) == "function" then
			local ok, wrapped = pcall(macroFn, callback)
			if ok and typeof(wrapped) == "function" then
				return wrapped
			end
		end

		return callback
	end
	getgenv().__CRONIX_RUNTIME_TOKEN = (tonumber(getgenv().__CRONIX_RUNTIME_TOKEN) or 0) + 1
	local CRONIX_RUNTIME_TOKEN = getgenv().__CRONIX_RUNTIME_TOKEN
	local PERFORMANCE_MODE = true
	local USE_HOOK_BYPASS = true
	local ENABLE_FLIGHT_CAMERA_SHAKE = true
	local ENABLE_INDEX_REMOTE_HOOK = true
	local REMOTE_RESOLVE_INTERVAL = PERFORMANCE_MODE and 1.25 or 0.35
	local lastRemoteResolveAt = 0

	local function disconnectGlobalConnection(key)
		local env = getgenv()
		local conn = env[key]
		if conn and conn.Disconnect then
			pcall(function()
				conn:Disconnect()
			end)
		end
		env[key] = nil
	end

	-- Prevent connection stacking across loader re-executions.
	disconnectGlobalConnection("__CRONIX_FLOAT_ANIM_CONN")
	disconnectGlobalConnection("__CRONIX_FLIGHT_RESET_CONN")
	disconnectGlobalConnection("__CRONIX_FLIGHT_KEY_CONN")
	disconnectGlobalConnection("__CRONIX_TIMMY_ATTACK_GUARD_CONN")
	pcall(function()
		game:GetService("RunService"):UnbindFromRenderStep("CronixFlightBoostShake")
	end)

	local old_nc
	local old_idx
	local o_info
	local blockWraithDamage = false
	local allowTakeDamageDuringFarm = false
	local UPDATE_SPEED_REMOTE_NAME = "UpdteSpeed"
	local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
	local EventsFolder = ReplicatedStorage:WaitForChild("Events")
	local UpdateSpeed = safeFindFirstChild(EventsFolder, UPDATE_SPEED_REMOTE_NAME) or EventsFolder:WaitForChild(UPDATE_SPEED_REMOTE_NAME)
	local RunMultiplier = safeFindFirstChild(EventsFolder, "RunMultiplier") or EventsFolder:WaitForChild("RunMultiplier")
	local TakeDamageRemote
	local remoteHookState = {
		installed = false,
		namecall = false,
		index = false,
	}
	local BRAND = {
		Obsidian = Color3.fromRGB(8, 9, 12),
		Carbon = Color3.fromRGB(14, 16, 22),
		Gunmetal = Color3.fromRGB(23, 27, 35),
		Slate = Color3.fromRGB(34, 40, 52),
		Gold = Color3.fromRGB(212, 168, 92),
		Champagne = Color3.fromRGB(241, 210, 140),
		Ivory = Color3.fromRGB(247, 236, 206),
		Muted = Color3.fromRGB(170, 160, 132),
		GoldPress = Color3.fromRGB(180, 138, 67),
	}

	local function applyMetalGoldGradient(guiObject, rotation)
		if typeof(guiObject) ~= "Instance" then
			return
		end
		local existing = guiObject:FindFirstChild("CronixMetalGradient")
		if existing then
			existing:Destroy()
		end

		local gradient = Instance.new("UIGradient")
		gradient.Name = "CronixMetalGradient"
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(150, 112, 45)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(245, 214, 142)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(176, 132, 58)),
		})
		gradient.Rotation = rotation or 18
		gradient.Parent = guiObject
	end

	local function applySubtlePanelGradient(guiObject)
		if typeof(guiObject) ~= "Instance" then
			return
		end
		local existing = guiObject:FindFirstChild("CronixPanelGradient")
		if existing then
			existing:Destroy()
		end

		local gradient = Instance.new("UIGradient")
		gradient.Name = "CronixPanelGradient"
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(10, 12, 16)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(18, 21, 28)),
		})
		gradient.Rotation = 90
		gradient.Parent = guiObject
	end

	local function attachHoverGlow(button, preferredHoverColor)
		if typeof(button) ~= "Instance" or not button:IsA("GuiButton") then
			return
		end

		local userInputService = game:GetService("UserInputService")
		if not userInputService.MouseEnabled then
			return
		end

		local existing = button:FindFirstChild("CronixHoverGlow")
		if existing then
			existing:Destroy()
		end

		local tweenService = game:GetService("TweenService")
		local glowStroke = Instance.new("UIStroke")
		glowStroke.Name = "CronixHoverGlow"
		glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		glowStroke.Thickness = 1.2
		glowStroke.Color = BRAND.Champagne
		glowStroke.Transparency = 0.8
		glowStroke.Parent = button

		local baseColor = button.BackgroundColor3
		local function resolveHoverColor()
			if preferredHoverColor then
				return preferredHoverColor
			end
			return Color3.new(
				math.clamp(baseColor.R + 0.06, 0, 1),
				math.clamp(baseColor.G + 0.06, 0, 1),
				math.clamp(baseColor.B + 0.06, 0, 1)
			)
		end

		button.MouseEnter:Connect(function()
			baseColor = button.BackgroundColor3
			tweenService:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundColor3 = resolveHoverColor(),
			}):Play()
			tweenService:Create(glowStroke, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 0.28,
				Thickness = 2,
			}):Play()
		end)

		button.MouseLeave:Connect(function()
			tweenService:Create(button, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundColor3 = baseColor,
			}):Play()
			tweenService:Create(glowStroke, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 0.8,
				Thickness = 1.2,
			}):Play()
		end)
	end

	local function applyCorner(instance, radius)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius or 8)
		corner.Parent = instance
	end

	local function createLabel(parent, text, height, font, textSize, textColor)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 0, height)
		label.BackgroundTransparency = 1
		label.Font = font
		label.Text = text
		label.TextSize = textSize
		label.TextColor3 = textColor
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = 11
		label.Parent = parent
		return label
	end

	local function createButton(parent, text, height, backgroundColor, options)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, 0, 0, height)
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.Text = text
		button.TextSize = 14
		button.TextColor3 = options.colors.ButtonText
		button.BackgroundColor3 = backgroundColor or options.colors.Button
		button.ZIndex = 11
		button.Parent = parent
		applyCorner(button, 8)
		applyMetalGoldGradient(button, 22)
		attachHoverGlow(button, options.brand.Champagne)
		return button
	end

	local function createInput(parent, placeholder, height, options)
		local input = Instance.new("TextBox")
		input.Size = UDim2.new(1, 0, 0, height)
		input.BorderSizePixel = 0
		input.BackgroundColor3 = options.colors.Neutral
		input.ClearTextOnFocus = false
		input.Font = Enum.Font.Gotham
		input.Text = ""
		input.PlaceholderText = placeholder
		input.TextSize = 14
		input.TextColor3 = options.colors.White
		input.PlaceholderColor3 = options.colors.Placeholder
		input.ZIndex = 11
		input.Parent = parent
		applyCorner(input, 8)
		return input
	end

	local function parseSpeed(text)
		local trimmed = string.match(text or "", "^%s*(.-)%s*$")
		local number = tonumber(trimmed)
		return number and math.floor(number + 0.5) or nil
	end

	local function animateButtonPress(button, baseColor, options)
		local downTween = options.tweenService:Create(button, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = options.colors.ButtonPress,
		})
		local upTween = options.tweenService:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = baseColor,
		})
		downTween:Play()
		downTween.Completed:Connect(function()
			upTween:Play()
		end)
	end

	local function createMobileFlightControlButton(parent, yOffset, colors)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, -8, 0, 38)
		button.Position = UDim2.new(0, 4, 0, yOffset)
		button.BackgroundColor3 = colors.Button
		button.BorderSizePixel = 0
		button.Font = Enum.Font.GothamBold
		button.TextSize = 12
		button.TextColor3 = colors.ButtonText
		button.Parent = parent
		applyCorner(button, 8)
		applyMetalGoldGradient(button, 22)
		return button
	end

	local function mountMobileFlightHud(options)
		if options.setRefresh then
			options.setRefresh(nil)
		end

		local old = findExistingGui("Cronix_FlightMobile_UI")
		if not options.touchEnabled then
			if old then
				old:Destroy()
			end
			return
		end

		if old then
			old:Destroy()
		end

		local hud = Instance.new("ScreenGui")
		hud.Name = "Cronix_FlightMobile_UI"
		hud.IgnoreGuiInset = true
		hud.ResetOnSpawn = false
		hud.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if not attachGui(hud) then
			hud:Destroy()
			return
		end

		local panel = Instance.new("Frame")
		panel.Size = UDim2.fromOffset(92, 88)
		panel.Position = UDim2.new(0.70, 0, 0.24, 0)
		panel.BackgroundColor3 = BRAND.Carbon
		panel.BackgroundTransparency = 0.12
		panel.BorderSizePixel = 0
		panel.Parent = hud
		applyCorner(panel, 10)
		applySubtlePanelGradient(panel)

		local panelStroke = Instance.new("UIStroke")
		panelStroke.Thickness = 1.4
		panelStroke.Color = BRAND.Gold
		panelStroke.Parent = panel

		local flyButton = createMobileFlightControlButton(panel, 4, options.colors)
		local boostButton = createMobileFlightControlButton(panel, 46, options.colors)

		local function refresh()
			if not flyButton.Parent or not boostButton.Parent then
				return
			end

			local boostEnabled = options.getMobileBoostEnabled()
			flyButton.Text = options.getFlightEnabled() and "LAND" or "FLY"
			boostButton.Text = boostEnabled and "BOOSTING" or "BOOST"
			boostButton.BackgroundColor3 = boostEnabled and BRAND.Champagne or options.colors.Button
			applyMetalGoldGradient(flyButton, 22)
			applyMetalGoldGradient(boostButton, boostEnabled and 0 or 22)
		end

		if options.setRefresh then
			options.setRefresh(refresh)
		end
		refresh()

		flyButton.Activated:Connect(function()
			options.onToggleFlight()
			refresh()
		end)

		boostButton.Activated:Connect(function()
			options.onToggleBoost()
			refresh()
		end)

		hud.AncestryChanged:Connect(function(_, parent)
			if parent == nil and options.setRefresh then
				options.setRefresh(nil)
			end
		end)

		return hud
	end

	local function createUiPage(contentScroller, pages, pageLayouts, name)
		local page = Instance.new("Frame")
		page.Name = name
		page.Size = UDim2.new(1, -6, 0, 0)
		page.Position = UDim2.new(0, 3, 0, 0)
		page.BackgroundTransparency = 1
		page.AutomaticSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = contentScroller

		local pageLayout = Instance.new("UIListLayout")
		pageLayout.SortOrder = Enum.SortOrder.LayoutOrder
		pageLayout.Padding = UDim.new(0, 8)
		pageLayout.Parent = page

		pages[name] = page
		pageLayouts[name] = pageLayout
		return page
	end

	local function addDiscordFooterToPage(page, options)
		local divider = Instance.new("Frame")
		divider.Size = UDim2.new(1, 0, 0, 1)
		divider.BackgroundColor3 = options.colors.Stroke
		divider.BackgroundTransparency = 0.35
		divider.BorderSizePixel = 0
		divider.Parent = page

		local discordButton = options.createButton(page, "Join my Discord", 30)
		discordButton.MouseButton1Click:Connect(function()
			options.animateButtonPress(discordButton, options.colors.Button)
			if setclipboard then
				setclipboard(options.discordInvite)
				options.toast("Discord", "Invite copied to clipboard", 2)
			else
				options.toast("Discord", options.discordInvite, 4)
			end
		end)

		return discordButton
	end

	local function createComingSoonActionButton(parent, text, toastTitle, options)
		local button = options.createButton(parent, text, 30, options.brand.Slate)
		button.TextColor3 = options.brand.Ivory
		button.AutoButtonColor = false
		button.MouseButton1Click:Connect(function()
			options.toast(toastTitle or text, "Coming soon", 2)
		end)
		return button
	end

	local function createActionButtonWithHandler(parent, text, height, options)
		local button = options.createButton(parent, text, height or 30)
		button.MouseButton1Click:Connect(function()
			options.animateButtonPress(button, options.colors.Button)
			options.onClick()
		end)
		return button
	end

	local function addOptionButtonsToPage(page, entries, options)
		for _, entry in ipairs(entries) do
			local button = options.createButton(page, entry.label, 30)
			button.MouseButton1Click:Connect(function()
				options.animateButtonPress(button, options.colors.Button)
				options.onSelected(entry.value)
			end)
		end
	end

	local function createFlashpointShell(options)
		local ui = Instance.new("ScreenGui")
		ui.Name = options.uiName
		ui.IgnoreGuiInset = true
		ui.ResetOnSpawn = false
		ui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if not attachGui(ui) then
			return nil
		end

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(options.frameWidth, options.frameMaxHeight)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = options.colors.Frame
		frame.BorderSizePixel = 0
		frame.Active = true
		frame.Draggable = true
		frame.ZIndex = 10
		frame.Parent = ui
		applyCorner(frame, 12)
		applySubtlePanelGradient(frame)

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = options.colors.Stroke
		stroke.Parent = frame

		local titleRow = Instance.new("Frame")
		titleRow.Size = UDim2.new(1, -20, 0, 24)
		titleRow.Position = UDim2.new(0, 10, 0, 10)
		titleRow.BackgroundTransparency = 1
		titleRow.Parent = frame

		local title = createLabel(titleRow, options.titleText, 24, Enum.Font.GothamBold, 15, options.colors.Title)
		title.Size = UDim2.new(1, -28, 1, 0)

		local collapseButton = Instance.new("TextButton")
		collapseButton.Size = UDim2.new(0, 24, 0, 24)
		collapseButton.Position = UDim2.new(1, -24, 0, 0)
		collapseButton.BackgroundTransparency = 1
		collapseButton.BorderSizePixel = 0
		collapseButton.Font = Enum.Font.GothamBold
		collapseButton.Text = "-"
		collapseButton.TextSize = 16
		collapseButton.TextColor3 = options.colors.White
		collapseButton.ZIndex = 12
		collapseButton.Parent = titleRow

		local disclaimer = createLabel(frame, options.disclaimerText, 36, Enum.Font.Gotham, 11, options.colors.Section)
		disclaimer.Size = UDim2.new(1, -20, 0, 36)
		disclaimer.Position = UDim2.new(0, 10, 0, 40)
		disclaimer.TextWrapped = true
		disclaimer.TextXAlignment = Enum.TextXAlignment.Center
		disclaimer.TextYAlignment = Enum.TextYAlignment.Top

		local pageNav = Instance.new("Frame")
		pageNav.Size = UDim2.new(1, -20, 0, 30)
		pageNav.Position = UDim2.new(0, 10, 0, 96)
		pageNav.BackgroundTransparency = 1
		pageNav.Parent = frame

		local prevPageButton = options.createButton(pageNav, "<", 30)
		prevPageButton.Size = UDim2.new(0, 54, 0, 30)

		local nextPageButton = options.createButton(pageNav, ">", 30)
		nextPageButton.Size = UDim2.new(0, 54, 0, 30)
		nextPageButton.Position = UDim2.new(1, -54, 0, 0)

		local pageTitleButton = options.createButton(pageNav, "", 30)
		pageTitleButton.Size = UDim2.new(1, -116, 0, 30)
		pageTitleButton.Position = UDim2.new(0, 58, 0, 0)
		pageTitleButton.AutoButtonColor = false

		local contentScroller = Instance.new("ScrollingFrame")
		contentScroller.Size = UDim2.new(1, -20, 0, options.frameMaxHeight - options.contentTop - options.bottomPadding)
		contentScroller.Position = UDim2.new(0, 10, 0, options.contentTop)
		contentScroller.BackgroundTransparency = 1
		contentScroller.BorderSizePixel = 0
		contentScroller.ScrollBarThickness = 4
		contentScroller.ScrollBarImageColor3 = options.colors.Stroke
		contentScroller.CanvasSize = UDim2.fromOffset(0, 0)
		contentScroller.AutomaticCanvasSize = Enum.AutomaticSize.None
		contentScroller.ScrollingDirection = Enum.ScrollingDirection.Y
		contentScroller.Parent = frame

		return {
			ui = ui,
			frame = frame,
			disclaimer = disclaimer,
			pageNav = pageNav,
			prevPageButton = prevPageButton,
			nextPageButton = nextPageButton,
			pageTitleButton = pageTitleButton,
			contentScroller = contentScroller,
			collapseButton = collapseButton,
		}
	end

	local function createPageRegistry(contentScroller)
		local pageNames = { "Main", "Farm", "Trails", "Running" }
		local pages = {}
		local pageLayouts = {}

		local mainPage = createUiPage(contentScroller, pages, pageLayouts, "Main")
		local farmPage = createUiPage(contentScroller, pages, pageLayouts, "Farm")
		local customTrailsPage = createUiPage(contentScroller, pages, pageLayouts, "Trails")
		local runningPage = createUiPage(contentScroller, pages, pageLayouts, "Running")

		return {
			pageNames = pageNames,
			pages = pages,
			pageLayouts = pageLayouts,
			mainPage = mainPage,
			farmPage = farmPage,
			customTrailsPage = customTrailsPage,
			runningPage = runningPage,
		}
	end

	local function tryResolveRemotes(nonBlocking)
		local eventsFolder = safeFindFirstChild(ReplicatedStorage, "Events")
		if not eventsFolder then
			return
		end
		if (not UpdateSpeed) or (not UpdateSpeed.Parent) then
			if nonBlocking then
				UpdateSpeed = safeFindFirstChild(eventsFolder, UPDATE_SPEED_REMOTE_NAME)
			else
				UpdateSpeed = safeFindFirstChild(eventsFolder, UPDATE_SPEED_REMOTE_NAME) or eventsFolder:WaitForChild(UPDATE_SPEED_REMOTE_NAME, 2)
			end
		end
		if (not RunMultiplier) or (not RunMultiplier.Parent) then
			if nonBlocking then
				RunMultiplier = safeFindFirstChild(eventsFolder, "RunMultiplier")
			else
				RunMultiplier = safeFindFirstChild(eventsFolder, "RunMultiplier") or eventsFolder:WaitForChild("RunMultiplier", 2)
			end
		end
		if (not TakeDamageRemote) or (not TakeDamageRemote.Parent) then
			TakeDamageRemote = safeFindFirstChild(eventsFolder, "TakeDamage")
		end
		lastRemoteResolveAt = os.clock()
	end

	local function isClientErrorTelemetry(self, ...)
		if typeof(self) ~= "Instance" then
			return false
		end
		if self.Parent ~= ReplicatedStorage then
			return false
		end
		if not string.match(self.Name or "", "^[0-9a-fA-F%-]+$") then
			return false
		end

		local args = { ... }
		for i = 1, #args do
			local arg = args[i]
			if typeof(arg) == "string" then
				if string.find(arg, "Client Method Error Occured", 1, true) or string.find(arg, "Cached method does not match found method", 1, true) then
					return true
				end
			end
		end
		return false
	end

	local function isTrackedBlockedRemote(self)
		if typeof(self) ~= "Instance" then
			return false
		end
		if not self:IsA("RemoteEvent") and not self:IsA("RemoteFunction") then
			return false
		end

		if (not UpdateSpeed) or (not UpdateSpeed.Parent) or (not RunMultiplier) or (not RunMultiplier.Parent) or (not TakeDamageRemote) or (not TakeDamageRemote.Parent) then
			local now = os.clock()
			if (now - lastRemoteResolveAt) >= REMOTE_RESOLVE_INTERVAL then
				tryResolveRemotes(true)
			end
		end

		if self == UpdateSpeed or self.Name == UPDATE_SPEED_REMOTE_NAME then
			UpdateSpeed = self
			return true
		end

		if self == RunMultiplier or self.Name == "RunMultiplier" then
			RunMultiplier = self
			return true
		end

		if blockWraithDamage and (not allowTakeDamageDuringFarm) and (self == TakeDamageRemote or self.Name == "TakeDamage") then
			if self.Name == "TakeDamage" then
				TakeDamageRemote = self
			end
			return true
		end

		return false
	end

	local function shouldBlockRemote(self, method, ...)
		if typeof(self) ~= "Instance" then
			return false
		end

		method = tostring(method)
		if method ~= "FireServer" and method ~= "InvokeServer" then
			return false
		end

		if isClientErrorTelemetry(self, ...) then
			return true
		end

		return isTrackedBlockedRemote(self)
	end

	local function installRemoteBlockHooks()
		if remoteHookState.installed then
			return
		end

		local prevNamecall
		prevNamecall = hookmetamethod(game, "__namecall", newcclosure(noUpvalues(noVirtualize(function(self, ...)
			local method = getnamecallmethod()
			if shouldBlockRemote(self, method, ...) then
				return nil
			end
			return prevNamecall(self, ...)
		end))))
		old_nc = prevNamecall
		remoteHookState.namecall = true

		if ENABLE_INDEX_REMOTE_HOOK then
			local prevIndex
			prevIndex = hookmetamethod(game, "__index", newcclosure(noUpvalues(noVirtualize(function(self, key)
				if (key == "FireServer" or key == "InvokeServer") and isTrackedBlockedRemote(self) then
					return noUpvalues(noVirtualize(function()
						return nil
					end))
				end
				return prevIndex(self, key)
			end))))
			old_idx = prevIndex
			remoteHookState.index = true
		end

		remoteHookState.installed = remoteHookState.namecall or remoteHookState.index
	end

	local function installDebugInfoHook()
		if o_info or not getrenv or not getrenv().debug or typeof(getrenv().debug.info) ~= "function" then
			return
		end

		pcall(function()
			o_info = hookfunction(getrenv().debug.info, newcclosure(noUpvalues(function(...)
				local a, f = ...
				if x and a == x then
					return coroutine.yield(coroutine.running())
				end
				return o_info(...)
			end)))
		end)
	end

	local function installAdonisHooks()
		if x and y then
			installDebugInfoHook()
			return true
		end

		local installedDetected = false
		local installedKill = false

		pcall(function()
			setthreadidentity(2)
		end)

		local gcList = nil
		pcall(function()
			gcList = getgc(true)
		end)
		if typeof(gcList) == "table" then
			for _, v in pairs(gcList) do
				if typeof(v) == "table" then
					local detectedFn = rawget(v, "Detected")
					local killFn = rawget(v, "Kill")

					if typeof(detectedFn) == "function" and not x then
						x = detectedFn
						local detectedHookInstalled = pcall(function()
							-- Keep this callback free of captured locals to satisfy strict hook upvalue checks.
							hookfunction(x, newcclosure(noUpvalues(function(c, f, n)
								return true
							end)))
						end)
						if detectedHookInstalled then
							installedDetected = true
							table.insert(h, detectedFn)
						end
					end

					if rawget(v, "Variables") and rawget(v, "Process") and typeof(killFn) == "function" and not y then
						y = killFn
						local killHookInstalled = pcall(function()
							-- Keep this callback free of captured locals to satisfy strict hook upvalue checks.
							hookfunction(y, newcclosure(noUpvalues(function(f)
							end)))
						end)
						if killHookInstalled then
							installedKill = true
							table.insert(h, killFn)
						end
					end
				end

				if x and y then
					break
				end
			end
		end

		pcall(function()
			setthreadidentity(7)
		end)

		if installedDetected or installedKill or (x and y) then
			installDebugInfoHook()
		end

		return x ~= nil and y ~= nil
	end

	local function runAdonisPriorityBootstrap(maxAttempts, delaySeconds)
		maxAttempts = maxAttempts or 12
		delaySeconds = delaySeconds or 0.15
		for _ = 1, maxAttempts do
			if installAdonisHooks() then
				return true
			end
			task.wait(delaySeconds)
		end
		return (x ~= nil and y ~= nil)
	end

	-- Run hook bypass only when explicitly enabled (costly under some loaders).
	if USE_HOOK_BYPASS then
		runAdonisPriorityBootstrap(12, 0.15)
	end

	local startupOk, startupErr = xpcall(function()
		if USE_HOOK_BYPASS and not (x and y) then
			runAdonisPriorityBootstrap(8, 0.2)
		end
		tryResolveRemotes(true)
		if USE_HOOK_BYPASS then
			installRemoteBlockHooks()
		end

		pcall(function()
			setthreadidentity(7)
		end)

		if USE_HOOK_BYPASS then
			task.spawn(function()
				-- Keep Adonis hook healthy if game scripts load late.
				while getgenv().__CRONIX_RUNTIME_TOKEN == CRONIX_RUNTIME_TOKEN and not (x and y) do
					task.wait(1.0)
					installAdonisHooks()
				end
			end)
		end

		task.spawn(function()
			while getgenv().__CRONIX_RUNTIME_TOKEN == CRONIX_RUNTIME_TOKEN do
				task.wait(PERFORMANCE_MODE and 1.8 or 1)
				tryResolveRemotes(true)
			end
		end)
	end, function(err)
		return tostring(err)
	end)
	if not startupOk then
	else
		if not old_nc then
		end
		if not x then
		end
		if not y then
		end
	end

	local function showUpdateLogPopup()
		local CoreGuiService = resolveGuiParent()
		if not CoreGuiService then
			return
		end

		local old = findExistingGui("Cronix_UpdateLog_UI") or safeFindFirstChild(CoreGuiService, "Cronix_UpdateLog_UI")
		if old then
			old:Destroy()
		end

		local popupGui = Instance.new("ScreenGui")
		popupGui.Name = "Cronix_UpdateLog_UI"
		popupGui.IgnoreGuiInset = true
		popupGui.ResetOnSpawn = false
		popupGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if not attachGui(popupGui) then
			popupGui:Destroy()
			return
		end

		local holder = Instance.new("Frame")
		holder.Size = UDim2.fromOffset(380, 0)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.BackgroundColor3 = BRAND.Obsidian
		holder.BorderSizePixel = 0
		holder.Parent = popupGui
			holder.AutomaticSize = Enum.AutomaticSize.Y
		applySubtlePanelGradient(holder)

		local holderCorner = Instance.new("UICorner")
		holderCorner.CornerRadius = UDim.new(0, 12)
		holderCorner.Parent = holder

		local holderStroke = Instance.new("UIStroke")
		holderStroke.Thickness = 1.5
		holderStroke.Color = BRAND.Gold
		holderStroke.Parent = holder

		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 12)
		padding.PaddingRight = UDim.new(0, 12)
		padding.PaddingTop = UDim.new(0, 12)
		padding.PaddingBottom = UDim.new(0, 12)
		padding.Parent = holder

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = holder

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 24)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.Text = "Cronix Flashpoint ⚡"
		title.TextSize = 18
		title.TextColor3 = BRAND.Ivory
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.LayoutOrder = 1
		title.Parent = holder

		local log = Instance.new("TextLabel")
		log.Size = UDim2.new(1, 0, 0, 0)
		log.BackgroundTransparency = 1
		log.Font = Enum.Font.Gotham
		log.Text = "Update:\nAdded custom trails\nRemoved custom suits"
		log.TextSize = 14
		log.TextColor3 = BRAND.Muted
		log.TextWrapped = true
		log.TextXAlignment = Enum.TextXAlignment.Left
		log.TextYAlignment = Enum.TextYAlignment.Top
		log.LayoutOrder = 2
		log.Parent = holder
			log.AutomaticSize = Enum.AutomaticSize.Y

		local okayButton = Instance.new("TextButton")
		okayButton.Size = UDim2.new(1, 0, 0, 34)
		okayButton.BackgroundColor3 = BRAND.Gold
		okayButton.BorderSizePixel = 0
		okayButton.Font = Enum.Font.GothamBold
		okayButton.Text = "Okay"
		okayButton.TextSize = 14
		okayButton.TextColor3 = BRAND.Obsidian
		okayButton.LayoutOrder = 3
		okayButton.Parent = holder
		applyMetalGoldGradient(okayButton, 22)
		attachHoverGlow(okayButton, BRAND.Champagne)

		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 8)
		buttonCorner.Parent = okayButton

		local acknowledged = false
		okayButton.MouseButton1Click:Connect(function()
			acknowledged = true
		end)

		while not acknowledged do
			task.wait()
		end

		popupGui:Destroy()
	end

	pcall(showUpdateLogPopup)

	local Players = game:GetService("Players")
	local StarterGui = game:GetService("StarterGui")
	local CoreGui = resolveGuiParent() or game:GetService("CoreGui")
	local Workspace = game:GetService("Workspace")
	local TweenService = game:GetService("TweenService")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Debris = game:GetService("Debris")
	local VirtualUser = game:GetService("VirtualUser")

	local LOCAL_PLAYER = Players.LocalPlayer
	local playerWaitStarted = os.clock()
	while not LOCAL_PLAYER and os.clock() - playerWaitStarted < 15 do
		task.wait()
		LOCAL_PLAYER = Players.LocalPlayer
	end
	if not LOCAL_PLAYER then
		return
	end
	local UI_NAME = "Cronix_Flashpoint_UI"
	local FRAME_WIDTH = 260
	local FRAME_COLLAPSED_HEIGHT = 44
local TELEPORT_COOLDOWN = 0.25
local SAVE_COOLDOWN = 0.35
local MIN_RECOMMENDED_SPEED = 1
local TIMMY_CLICK_MIN_DELAY = 0.22
local TIMMY_CLICK_MAX_DELAY = 0.35
local TIMMY_NPC_SWITCH_DELAY = 1.1
local TIMMY_STALL_TIMEOUT = 14
local TIMMY_MAX_RUNTIME = 120
local TIMMY_DEAD_IGNORE_TIME = 3
local TIMMY_TARGET_HARD_TIMEOUT = 4
local TIMMY_TARGET_STALL_TIMEOUT = 1.2
local TIMMY_CLICK_ENGAGE_DISTANCE = 18
local TIMMY_MAX_NPC_SCAN = 80
local TIMMY_NO_TARGET_FINISH_DELAY = 5
local TIMMY_CLICK_ENABLED = true
local TIMMY_PRIORITY_ENABLED = false
local TIMMY_TELEPORT = {
	PRIORITY_STEP_DELAY = 0.35,
	MIN_INTERVAL = 0.35,
	MAX_DISTANCE = 650,
	BURST_MAX = 3,
	BURST_WINDOW = 2.5,
}
local FLIGHT_MOVE_ANIMATION_ID = "rbxassetid://89848951291198"
local FLIGHT_IDLE_ANIMATION_ID = "rbxassetid://136144656288854"
local FLIGHT_BOOST_ANIMATION_ID = "rbxassetid://129446219043084"
local FLIGHT_LIFTOFF_VELOCITY = 24
local FLIGHT_SPEED = 400
local FLIGHT_BOOST_SPEED = 4000
local FLIGHT_INITIAL_LIFT_STUDS = 34
local FLIGHT_INITIAL_LIFT_TIME = 0.2
local FLIGHT_INITIAL_FORWARD_STUDS = 90
local FLIGHT_LAUNCH_BURST_SPEED = 700
local FLIGHT_LAUNCH_BURST_TIME = 0.45
local FLIGHT_VERTICAL_AIM_FACTOR = 1.25
local FLIGHT_ACCEL_RESPONSE = 9
local FLIGHT_IDLE_RESPONSE = 5.5
local FLIGHT_ORIENT_RESPONSE = 8
local FLIGHT_MAX_PITCH_DEG = 28
local FLIGHT_MAX_ROLL_DEG = 22
local FLIGHT_LIFT_SOUND_ID = "rbxassetid://110922422800890"
local FLIGHT_POST_LAUNCH_BLEND_TIME = 0.28
local FLIGHT_VFX_MIN_SPEED = 180
local FLIGHT_VFX_RESPONSE = 10
local FLIGHT_SHAKE_POS_AMPLITUDE = 0.32
local FLIGHT_SHAKE_ROT_AMPLITUDE = 0.03
local FLIGHT_SHAKE_BASE_FREQ = 16
local FLIGHT_SHAKE_BOOST_FREQ = 42
local FLIGHT_SHAKE_KICK_DECAY = 3.8
local FLIGHT_SHAKE_RENDER_STEP = "CronixFlightBoostShake"
local DISCORD_INVITE = "https://discord.gg/WJ78gHj94f"
	local FLASHTIME_WARNING = "Do not use absurd numbers or youll be in risk."
	local FLASHTIME_DISCLAIMER = "IMPORTANT: " .. FLASHTIME_WARNING

	local COLORS = {
		Frame = BRAND.Carbon,
		Stroke = BRAND.Gold,
		Button = BRAND.Gold,
		ButtonPress = BRAND.GoldPress,
		ButtonText = BRAND.Obsidian,
		Neutral = BRAND.Gunmetal,
		White = BRAND.Ivory,
		Title = BRAND.Ivory,
		Section = BRAND.Champagne,
		Placeholder = BRAND.Muted,
	}

	local function toast(title, text, duration)
		local toastFn = (type(GLOBAL_ENV) == "table" and GLOBAL_ENV.__CRONIXHUB_TOAST) or nil
		if type(toastFn) == "function" then
			toastFn(title or "Cronix", text or "", BRAND.Gold)
		end
	end

	local function safeDestroyExistingUi()
		local old = findExistingGui(UI_NAME) or safeFindFirstChild(CoreGui, UI_NAME)
		if old then
			old:Destroy()
		end
	end

	pcall(safeDestroyExistingUi)

	local cachedRU
	local cachedAbilities
	local cachedAdminAbuse
	local cachedCharacter
	local cachedHRP
	local cachedTrailType
	local cachedAnimType
	local selectedTrailTypeValue
	local selectedAnimTypeValue
	local timmyRunning = false
	local timmyClicking = false
	local timmyRunToken = 0
	local timmyManualGuardIgnoreUntil = 0
	local deadNpcIgnoreUntil = {}
	getgenv().__CRONIX_TIMMY_LAST_TP = getgenv().__CRONIX_TIMMY_LAST_TP or 0
	local flightEnabled = false
	local flightHotkeyEnabled = false
	local flightLiftTween
	local flightVelocity = Vector3.zero
	local flightCruiseSpeed = FLIGHT_SPEED
	local flightBoostSpeed = FLIGHT_BOOST_SPEED
	local flightLaunchUntil = 0
	local flightPostLaunchBlendUntil = 0
	local flightBurstUntil = 0
	local flightLaunchDirection = Vector3.new(0, 0, -1)
	local flightIsIdle = true
	local flightShakeTime = 0
	local flightShakeAmount = 0
	local flightShakeKick = 0
	local flightBoostWasActive = false
	local mobileBoostEnabled = false
	local refreshMobileFlightButtons
	local flightTrackStateByAnimator = setmetatable({}, { __mode = "k" })
	local moveAnimationAsset = Instance.new("Animation")
	moveAnimationAsset.AnimationId = FLIGHT_MOVE_ANIMATION_ID
	local idleAnimationAsset = Instance.new("Animation")
	idleAnimationAsset.AnimationId = FLIGHT_IDLE_ANIMATION_ID
	local boostAnimationAsset = Instance.new("Animation")
	boostAnimationAsset.AnimationId = FLIGHT_BOOST_ANIMATION_ID

	local function resolveRebirthUpgrades()
		if cachedRU and cachedRU.Parent then
			return cachedRU
		end
		local playerData = safeFindFirstChild(LOCAL_PLAYER, "PlayerData") or LOCAL_PLAYER:WaitForChild("PlayerData", 5)
		if not playerData then return nil end
		cachedRU = safeFindFirstChild(playerData, "RebirthUpgrades") or playerData:WaitForChild("RebirthUpgrades", 5)
		return cachedRU
	end

	local function resolveAdminAbuse()
		if cachedAdminAbuse and cachedAdminAbuse.Parent then return cachedAdminAbuse end
		cachedAdminAbuse = safeFindFirstChild(Workspace, "AdminAbuse") or safeFindFirstChild(Workspace, "AdminAbuse", true)
		return cachedAdminAbuse
	end

	local function resolveAbilities()
		if cachedAbilities and cachedAbilities.Parent then
			return cachedAbilities
		end
		local activePlayer = safeFindFirstChild(Players, LOCAL_PLAYER.Name)
		if not activePlayer then return nil end
		local playerData = safeFindFirstChild(activePlayer, "PlayerData") or activePlayer:WaitForChild("PlayerData", 5)
		if not playerData then return nil end
		cachedAbilities = safeFindFirstChild(playerData, "Abilities") or playerData:WaitForChild("Abilities", 5)
		return cachedAbilities
	end

	local function resolveHRP()
		local character = LOCAL_PLAYER.Character
		if character ~= cachedCharacter then
			cachedCharacter = character
			cachedHRP = nil
			cachedTrailType = nil
			cachedAnimType = nil
		end
		if not character then return nil end
		if cachedHRP and cachedHRP.Parent == character then return cachedHRP end
		cachedHRP = safeFindFirstChild(character, "HumanoidRootPart")
		return cachedHRP
	end

	local function resolveTrailTypeValue()
		if cachedTrailType and cachedTrailType.Parent and cachedTrailType:IsA("StringValue") and cachedTrailType.Name == "TrailType" then
			return cachedTrailType
		end

		local searchRoots = {
			LOCAL_PLAYER.Character,
			safeFindFirstChild(Workspace, LOCAL_PLAYER.Name),
			LOCAL_PLAYER,
			safeFindFirstChild(Players, LOCAL_PLAYER.Name),
		}

		for _, root in ipairs(searchRoots) do
			if typeof(root) == "Instance" then
				local direct = safeFindFirstChild(root, "TrailType")
				if direct and direct:IsA("StringValue") then
					cachedTrailType = direct
					return direct
				end

				local nested = safeFindFirstChild(root, "TrailType", true)
				if nested and nested:IsA("StringValue") then
					cachedTrailType = nested
					return nested
				end
			end
		end

		cachedTrailType = nil
		return nil
	end

	local function applyCustomTrail(trailValue)
		selectedTrailTypeValue = trailValue
		local trailTypeValue = resolveTrailTypeValue()
		if not trailTypeValue then
			toast("Trails", "TrailType not found", 2)
			return
		end

		trailTypeValue.Value = trailValue
	end

	local function resolveAnimTypeValue()
		if cachedAnimType and cachedAnimType.Parent and cachedAnimType:IsA("StringValue") and cachedAnimType.Name == "AnimType" then
			return cachedAnimType
		end

		local searchRoots = {
			LOCAL_PLAYER.Character,
			safeFindFirstChild(Workspace, LOCAL_PLAYER.Name),
			LOCAL_PLAYER,
			safeFindFirstChild(Players, LOCAL_PLAYER.Name),
		}

		for _, root in ipairs(searchRoots) do
			if typeof(root) == "Instance" then
				local direct = safeFindFirstChild(root, "AnimType")
				if direct and direct:IsA("StringValue") then
					cachedAnimType = direct
					return direct
				end

				local nested = safeFindFirstChild(root, "AnimType", true)
				if nested and nested:IsA("StringValue") then
					cachedAnimType = nested
					return nested
				end
			end
		end

		cachedAnimType = nil
		return nil
	end

	local function applyRunningAnim(animValue)
		selectedAnimTypeValue = animValue
		local animTypeValue = resolveAnimTypeValue()
		if not animTypeValue then
			toast("Running", "AnimType not found", 2)
			return
		end

		animTypeValue.Value = animValue
	end

	local function reapplySavedTrailAndAnim()
		if (not selectedTrailTypeValue) and (not selectedAnimTypeValue) then
			return
		end

		task.spawn(function()
			for _ = 1, 28 do
				local pending = false

				if selectedTrailTypeValue then
					local trailTypeValue = resolveTrailTypeValue()
					if trailTypeValue then
						trailTypeValue.Value = selectedTrailTypeValue
					else
						pending = true
					end
				end

				if selectedAnimTypeValue then
					local animTypeValue = resolveAnimTypeValue()
					if animTypeValue then
						animTypeValue.Value = selectedAnimTypeValue
					else
						pending = true
					end
				end

				if not pending then
					break
				end
				task.wait(0.2)
			end
		end)
	end

	local function applyAllRebirthValues(value)
		local rebirthUpgrades = resolveRebirthUpgrades()
		if not rebirthUpgrades then
			toast("Cronix", "RebirthUpgrades NOT FOUND", 2)
			return false, 0
		end

		local updatedCount = 0
		for _, child in rebirthUpgrades:GetChildren() do
			if child:IsA("IntValue") and child.Value ~= value then
				child.Value = value
				updatedCount = updatedCount + 1
			end
		end
		return true, updatedCount
	end

	local function getObjectCFrame(object)
		if object:IsA("Model") then return object:GetPivot() end
		if object:IsA("BasePart") then return object.CFrame end
		return nil
	end

	local function getNpcTargetCFrame(object)
		local direct = getObjectCFrame(object)
		if direct then
			return direct
		end

		if object and object:IsA("Instance") then
			local part = object:FindFirstChildWhichIsA("BasePart", true)
			if part then
				return part.CFrame
			end
		end
		return nil
	end

	local function getPriorityTargetCFrames()
		local cframes = {}
		local seen = {}

		local function addTarget(instance)
			if not instance then
				return
			end

			local cf = getNpcTargetCFrame(instance)
			if cf then
				local key = tostring(cf)
				if not seen[key] then
					seen[key] = true
					table.insert(cframes, cf)
				end
			end
		end

		local targetNames = {
			"HospitalDeliveryGuy",
			"Hospital Delivery Guy",
			"Patient",
		}

		addTarget(safeFindFirstChild(Workspace, "HospitalDeliveryGuy"))
		addTarget(safeFindFirstChild(Workspace, "Hospital Delivery Guy"))
		addTarget(safeFindFirstChild(Workspace, "Patient"))

		for _, name in ipairs(targetNames) do
			addTarget(safeFindFirstChild(Workspace, name, true))
		end

		return cframes, #cframes
	end

	local function getNpcHumanoid(npc)
		if not npc or not npc:IsA("Model") then
			return nil
		end
		return npc:FindFirstChildOfClass("Humanoid")
	end

	local function isNpcAlive(npc)
		if not npc or not npc.Parent then
			return false
		end
		local humanoid = getNpcHumanoid(npc)
		if humanoid then
			return humanoid.Health > 0
		end
		return getNpcTargetCFrame(npc) ~= nil
	end

	local function markNpcDead(npc)
		if npc then
			deadNpcIgnoreUntil[npc] = os.clock() + TIMMY_DEAD_IGNORE_TIME
		end
	end

	local function isNpcTemporarilyIgnored(npc)
		local untilTime = deadNpcIgnoreUntil[npc]
		if not untilTime then
			return false
		end
		if os.clock() > untilTime then
			deadNpcIgnoreUntil[npc] = nil
			return false
		end
		return true
	end

	local function getFilteredNpcTargets(npcFolder)
		local npcs = npcFolder:GetChildren()
		local filtered = {}
		local now = os.clock()
		local scanned = 0

		for trackedNpc, untilTime in pairs(deadNpcIgnoreUntil) do
			if not trackedNpc or not trackedNpc.Parent or now > untilTime then
				deadNpcIgnoreUntil[trackedNpc] = nil
			end
		end

		for _, npc in ipairs(npcs) do
			scanned = scanned + 1
			if scanned > TIMMY_MAX_NPC_SCAN then
				break
			end
			if not isNpcTemporarilyIgnored(npc) then
				if isNpcAlive(npc) then
					if getNpcTargetCFrame(npc) then
						table.insert(filtered, npc)
					end
				else
					markNpcDead(npc)
				end
			end
		end

		return filtered
	end

	local function pickClosestNpcTarget(npcs)
		local count = #npcs
		if count == 0 then
			return nil
		end

		local hrp = resolveHRP()
		if not hrp then
			return npcs[1]
		end

		local bestTarget = nil
		local bestDistance = math.huge
		for _, npc in ipairs(npcs) do
			local cf = getNpcTargetCFrame(npc)
			if cf then
				local distance = (hrp.Position - cf.Position).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					bestTarget = npc
				end
			end
		end

		return bestTarget or npcs[1]
	end

task.spawn(function()
	while getgenv().__CRONIX_RUNTIME_TOKEN == CRONIX_RUNTIME_TOKEN do
		if TIMMY_CLICK_ENABLED and timmyClicking and timmyRunning then
			pcall(function()
				if mouse1click then
					mouse1click()
				else
					VirtualUser:Button1Down(Vector2.new())
					task.wait(0.01)
					VirtualUser:Button1Up(Vector2.new())
				end
			end)
			task.wait(math.random(math.floor(TIMMY_CLICK_MIN_DELAY * 100), math.floor(TIMMY_CLICK_MAX_DELAY * 100)) / 100)
		else
			task.wait(0.14)
		end
	end
end)

	local function stopTimmy(reason, suppressToast)
		timmyRunToken = timmyRunToken + 1
		timmyClicking = false
		timmyRunning = false
		if not suppressToast then
			toast("Auto Farm", reason or "Stopped", 2)
		end
	end

	local function bindTimmyManualAttackGuard()
		if getgenv().__CRONIX_TIMMY_ATTACK_GUARD_CONN and getgenv().__CRONIX_TIMMY_ATTACK_GUARD_CONN.Disconnect then
			getgenv().__CRONIX_TIMMY_ATTACK_GUARD_CONN:Disconnect()
		end
		getgenv().__CRONIX_TIMMY_ATTACK_GUARD_CONN = UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if not timmyRunning then
				return
			end
			if os.clock() < (timmyManualGuardIgnoreUntil or 0) then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.KeyCode == Enum.KeyCode.F
				or input.KeyCode == Enum.KeyCode.One
				or input.KeyCode == Enum.KeyCode.Two
				or input.KeyCode == Enum.KeyCode.Three then
				stopTimmy("Stopped: manual attack detected")
			end
		end)
	end

	local function runTimmy()
		if timmyRunning then
			return
		end
		local bootCharacter = LOCAL_PLAYER.Character
		local bootHumanoid = bootCharacter and bootCharacter:FindFirstChildOfClass("Humanoid")
		if (not bootCharacter) or (not bootHumanoid) or bootHumanoid.Health <= 0 or (not resolveHRP()) then
			toast("Auto Farm", "Character not ready", 2)
			return
		end
		timmyRunning = true
		timmyClicking = false
		timmyRunToken = timmyRunToken + 1
		timmyManualGuardIgnoreUntil = os.clock() + 0.7
		toast("Auto Farm", "Stable rewrite mode enabled", 2)
		local token = timmyRunToken
		local startedAt = os.clock()

		task.spawn(function()
			local ok, err = xpcall(function()
				local currentTarget = nil
				local currentTargetStartedAt = 0
				local lastDamageAt = 0
				local lastMissionAt = 0
				local lastProgressAt = os.clock()
				local noTargetSince = nil
				local attackRange = 17
				local moveOffset = Vector3.new(0, 4, 7)
				local damageInterval = 0.16
				local loopDelay = 0.1
				local lastTpAt = 0
				local tpInterval = 0.45
				local tpMaxDistance = 800
				local missionUpdateRemote

				local function safeFarmTp(hrp, targetCFrame)
					if not hrp or not targetCFrame then
						return false
					end
					local now = os.clock()
					if now - lastTpAt < tpInterval then
						return false
					end
					local desired = targetCFrame * CFrame.new(0, moveOffset.Y, moveOffset.Z)
					local dist = (desired.Position - hrp.Position).Magnitude
					if dist > tpMaxDistance then
						return false
					end
					local moved = pcall(function()
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero
						hrp.CFrame = desired
					end)
					if moved then
						lastTpAt = now
					end
					return moved
				end

				while token == timmyRunToken do
					timmyClicking = false

					if os.clock() - startedAt > TIMMY_MAX_RUNTIME then
						break
					end

					local character = LOCAL_PLAYER.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					local hrp = character and character:FindFirstChild("HumanoidRootPart")
					if (not character) or (not humanoid) or humanoid.Health <= 0 or (not hrp) then
						break
					end
					humanoid.AutoRotate = true

					if (not TakeDamageRemote) or (not TakeDamageRemote.Parent) then
						tryResolveRemotes()
					end

					local npcFolder = safeFindFirstChild(Workspace, "NPCs")
					if not npcFolder then
						task.wait(0.2)
						continue
					end

					if not missionUpdateRemote or not missionUpdateRemote.Parent then
						local events = safeFindFirstChild(ReplicatedStorage, "Events")
						local missions = events and safeFindFirstChild(events, "Missions")
						missionUpdateRemote = missions and safeFindFirstChild(missions, "NPC_Update")
					end

					if currentTarget and not isNpcAlive(currentTarget) then
						markNpcDead(currentTarget)
						currentTarget = nil
						lastProgressAt = os.clock()
					end

					local now = os.clock()
					if currentTarget and (now - currentTargetStartedAt > TIMMY_TARGET_HARD_TIMEOUT) then
						currentTarget = nil
					end

					if not currentTarget then
						local filteredTargets = getFilteredNpcTargets(npcFolder)
						if #filteredTargets == 0 then
							if not noTargetSince then
								noTargetSince = now
							elseif now - noTargetSince >= TIMMY_NO_TARGET_FINISH_DELAY then
								break
							end
							task.wait(0.2)
							continue
						end
						noTargetSince = nil
						currentTarget = pickClosestNpcTarget(filteredTargets)
						currentTargetStartedAt = now
					end

					local target = currentTarget
					local targetCFrame = target and getNpcTargetCFrame(target)
					if not targetCFrame then
						currentTarget = nil
						task.wait(0.12)
						continue
					end

					local goal = targetCFrame.Position + moveOffset
					local distance = (hrp.Position - targetCFrame.Position).Magnitude
					if distance > attackRange then
						timmyClicking = false
						pcall(function()
							humanoid:MoveTo(goal)
						end)
						if distance > (attackRange + 12) then
							safeFarmTp(hrp, targetCFrame)
						end
					elseif TakeDamageRemote and (now - lastDamageAt) >= damageInterval then
						allowTakeDamageDuringFarm = true
						local dealt = pcall(function()
							TakeDamageRemote:FireServer(15)
						end)
						allowTakeDamageDuringFarm = false
						if dealt then
							lastDamageAt = now
							lastProgressAt = now
						end
						timmyClicking = TIMMY_CLICK_ENABLED
						-- Keep position anchored near target while attacking to avoid drift.
						safeFarmTp(hrp, targetCFrame)
					else
						timmyClicking = TIMMY_CLICK_ENABLED
					end

					local targetHumanoid = getNpcHumanoid(target)
					if targetHumanoid and targetHumanoid.Health <= 0 then
						markNpcDead(target)
						currentTarget = nil
						lastProgressAt = now
						if missionUpdateRemote and (now - lastMissionAt) > 0.25 then
							pcall(function()
								missionUpdateRemote:FireServer("npc_killed", { Class = "Pistol" })
							end)
							lastMissionAt = now
						end
					end

					if os.clock() - lastProgressAt > TIMMY_STALL_TIMEOUT then
						-- Recover by dropping target and rescanning instead of stopping the whole farm.
						currentTarget = nil
						lastProgressAt = os.clock()
					end

					task.wait(loopDelay)
				end
			end, debug.traceback)
			allowTakeDamageDuringFarm = false

			if not ok then
				stopTimmy("Crashed safely", true)
				return
			end

			if token == timmyRunToken then
				stopTimmy("Finished", true)
				toast("Auto Farm", "Finished", 2)
			end
		end)
	end

	local function stopFlightAnimation(character)
		if not character then
			return
		end

		local animateScript = character:FindFirstChild("Animate")
		if animateScript and animateScript.Disabled then
			animateScript.Disabled = false
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end

		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end

		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			local animation = track.Animation
			local animationId = animation and animation.AnimationId or ""
			if animationId == FLIGHT_MOVE_ANIMATION_ID or animationId == FLIGHT_IDLE_ANIMATION_ID or animationId == FLIGHT_BOOST_ANIMATION_ID then
				track:Stop(0.08)
			end
		end

		flightTrackStateByAnimator[animator] = nil
	end

	local function enforceFloatAnimation()
		if not flightEnabled then
			return
		end

		local character = LOCAL_PLAYER.Character
		if not character then
			return
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end

		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end

		local state = flightTrackStateByAnimator[animator]
		if not state then
			state = { move = nil, idle = nil, boost = nil, active = nil }
			flightTrackStateByAnimator[animator] = state
		end

		local boostActive = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			or mobileBoostEnabled
		local desiredKey = boostActive and "boost" or (flightIsIdle and "idle" or "move")
		local desiredTrack = state[desiredKey]
		if not desiredTrack then
			local asset
			if desiredKey == "idle" then
				asset = idleAnimationAsset
			elseif desiredKey == "boost" then
				asset = boostAnimationAsset
			else
				asset = moveAnimationAsset
			end
			desiredTrack = animator:LoadAnimation(asset)
			desiredTrack.Looped = true
			desiredTrack.Priority = Enum.AnimationPriority.Action4
			state[desiredKey] = desiredTrack
		end

		if state.active ~= desiredKey then
			local oldTrack = state.active and state[state.active] or nil
			if oldTrack and oldTrack.IsPlaying then
				oldTrack:Stop(0.1)
			end
			desiredTrack:Play(0.1, 1, 1)
			state.active = desiredKey
		elseif not desiredTrack.IsPlaying then
			desiredTrack:Play(0.08, 1, 1)
		end

		local blend = math.clamp(flightVelocity.Magnitude / math.max(flightBoostSpeed, 1), 0, 1)
		if desiredKey == "idle" then
			desiredTrack:AdjustSpeed(1)
		elseif desiredKey == "boost" then
			desiredTrack:AdjustSpeed(1.15 + (blend * 0.7))
		else
			desiredTrack:AdjustSpeed(0.95 + (blend * 0.85))
		end
	end

	local function getFlightDirection(cameraCFrame, humanoid)
		if not humanoid then
			return Vector3.zero
		end

		local moveDirection = humanoid.MoveDirection
		local moveMagnitude = moveDirection.Magnitude
		if moveMagnitude <= 0.02 then
			return Vector3.zero
		end

		local look = cameraCFrame.LookVector
		local vertical = math.clamp(look.Y * FLIGHT_VERTICAL_AIM_FACTOR, -0.95, 0.95)
		local direction = moveDirection + Vector3.new(0, vertical * moveMagnitude, 0)
		return direction.Magnitude > 0 and direction.Unit or Vector3.zero
	end

	local function updateFlightOrientation(hrp, cameraCFrame, dt)
		local horizontal = Vector3.new(flightVelocity.X, 0, flightVelocity.Z)
		local forward = horizontal.Magnitude > 0.25 and horizontal.Unit or nil
		if not forward then
			local camForward = Vector3.new(cameraCFrame.LookVector.X, 0, cameraCFrame.LookVector.Z)
			if camForward.Magnitude > 0 then
				forward = camForward.Unit
			end
		end
		if not forward or forward.Magnitude <= 0 then
			forward = Vector3.new(0, 0, -1)
		end

		local base = CFrame.lookAt(hrp.Position, hrp.Position + forward, Vector3.new(0, 1, 0))
		local right = base.RightVector
		local localX = right:Dot(flightVelocity)
		local speedBlend = math.clamp(flightVelocity.Magnitude / math.max(flightBoostSpeed, 1), 0, 1)
		local pitch = math.clamp(-flightVelocity.Y / math.max(flightBoostSpeed, 1), -1, 1) * FLIGHT_MAX_PITCH_DEG
		local roll = math.clamp(-localX / math.max(flightBoostSpeed, 1), -1, 1) * FLIGHT_MAX_ROLL_DEG
		local desired = base * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
		local alpha = 1 - math.exp(-FLIGHT_ORIENT_RESPONSE * math.max(dt or 0.016, 0))
		hrp.CFrame = hrp.CFrame:Lerp(desired, math.clamp(alpha + (0.08 * speedBlend), 0, 1))
	end

	local function clearFlightBoostVfx()
		flightShakeAmount = 0
		flightShakeTime = 0
		flightShakeKick = 0
		flightBoostWasActive = false
	end

	local function updateFlightBoostVfx(dt, boost)
		local speedBlend = math.clamp(flightVelocity.Magnitude / math.max(flightBoostSpeed, 1), 0, 1)
		local activeBoost = flightEnabled and boost and (flightVelocity.Magnitude >= FLIGHT_VFX_MIN_SPEED)
		local cruisingFast = flightEnabled and (flightVelocity.Magnitude >= (FLIGHT_VFX_MIN_SPEED * 0.75))
		local targetIntensity
		if activeBoost then
			targetIntensity = 0.34 + (0.48 * speedBlend)
		elseif cruisingFast then
			targetIntensity = 0.08 + (0.16 * speedBlend)
		else
			targetIntensity = 0
		end
		local alpha = 1 - math.exp(-FLIGHT_VFX_RESPONSE * math.max(dt or 0.016, 0))
		flightShakeAmount = flightShakeAmount + ((targetIntensity - flightShakeAmount) * alpha)
		if activeBoost and (not flightBoostWasActive) then
			flightShakeKick = 1
		end
		flightBoostWasActive = activeBoost
		flightShakeKick = math.max(0, flightShakeKick - (FLIGHT_SHAKE_KICK_DECAY * math.max(dt or 0.016, 0)))
	end

	local function bindFlightBoostShake()
		pcall(function()
			RunService:UnbindFromRenderStep(FLIGHT_SHAKE_RENDER_STEP)
		end)
		RunService:BindToRenderStep(FLIGHT_SHAKE_RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
			local cam = Workspace.CurrentCamera
			if not cam then
				return
			end
				local i = math.clamp(flightShakeAmount or 0, 0, 1)
				if i <= 0.001 then
					return
				end
				flightShakeTime = flightShakeTime + (math.max(dt or 0.016, 0) * (FLIGHT_SHAKE_BASE_FREQ + (FLIGHT_SHAKE_BOOST_FREQ * i)))
				local nx = math.noise(flightShakeTime, 0.13, 0)
				local ny = math.noise(0.13, flightShakeTime, 0)
				local nz = math.noise(0, 0.17, flightShakeTime)
				local hx = math.noise(flightShakeTime * 2.35, 0.41, 0)
				local hy = math.noise(0.41, flightShakeTime * 2.1, 0)
				local kick = math.clamp(flightShakeKick or 0, 0, 1)
				local posAmp = FLIGHT_SHAKE_POS_AMPLITUDE * (i + (kick * 0.45))
				local rotAmp = FLIGHT_SHAKE_ROT_AMPLITUDE * (i + (kick * 0.5))
				local x = (nx * 0.68) + (hx * 0.32)
				local y = (ny * 0.72) + (hy * 0.28)
				local z = (nz * 0.75) - (hx * 0.25)
				local forwardKick = -0.1 * kick
				cam.CFrame = cam.CFrame
					* CFrame.new((x * posAmp), (y * posAmp * 0.8), (z * posAmp * 0.45) + forwardKick)
					* CFrame.Angles(y * rotAmp * 0.8, z * rotAmp * 0.92, x * rotAmp * 0.65)
			end)
		end

	local function stopFlight(notifyMessage)
		flightEnabled = false
		flightVelocity = Vector3.zero
		flightCruiseSpeed = FLIGHT_SPEED
		flightBoostSpeed = FLIGHT_BOOST_SPEED
		flightLaunchUntil = 0
		flightPostLaunchBlendUntil = 0
		flightBurstUntil = 0
		flightIsIdle = true
		flightShakeAmount = 0
		mobileBoostEnabled = false

		if flightLiftTween then
			flightLiftTween:Cancel()
			flightLiftTween = nil
		end

		local character = LOCAL_PLAYER.Character
		if character then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.AutoRotate = true
			end

			local hrp = character:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.AssemblyLinearVelocity = Vector3.zero
			end

			stopFlightAnimation(character)
		end
		clearFlightBoostVfx()

		if notifyMessage then
			toast("Flight", notifyMessage, 2)
		end
		if refreshMobileFlightButtons then
			refreshMobileFlightButtons()
		end
	end

	local function startFlight(preserveMomentum)
		local character = LOCAL_PLAYER.Character
		if not character then
			toast("Flight", "Character not ready", 2)
			return false
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not hrp then
			toast("Flight", "Character not ready", 2)
			return false
		end

		local currentVelocity = hrp.AssemblyLinearVelocity
		local horizontalVelocity = Vector3.new(currentVelocity.X, 0, currentVelocity.Z)
		local currentSpeed = horizontalVelocity.Magnitude
		flightCruiseSpeed = math.max(FLIGHT_SPEED, currentSpeed)
		flightBoostSpeed = math.max(FLIGHT_BOOST_SPEED, flightCruiseSpeed * 1.35)

		flightEnabled = true
		flightVelocity = preserveMomentum and currentVelocity or Vector3.zero
		flightIsIdle = false
		humanoid.AutoRotate = false
		local cam = Workspace.CurrentCamera
		local launchForward = Vector3.new(0, 0, -1)
		if currentSpeed > 8 then
			launchForward = horizontalVelocity.Unit
		end
		if cam then
			local cameraForward = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			if cameraForward.Magnitude > 0 then
				cameraForward = cameraForward.Unit
				if currentSpeed > 8 then
					launchForward = (launchForward * 0.65 + cameraForward * 0.35).Unit
				else
					launchForward = cameraForward
				end
			end
		end
		local launchLiftVelocity = preserveMomentum and (FLIGHT_LIFTOFF_VELOCITY * 0.5) or FLIGHT_LIFTOFF_VELOCITY
		local launchForwardVelocity = math.max(120, FLIGHT_INITIAL_FORWARD_STUDS / math.max(FLIGHT_INITIAL_LIFT_TIME, 0.05))
		local launchImpulse = Vector3.new(0, launchLiftVelocity, 0) + (launchForward * launchForwardVelocity)
		if preserveMomentum then
			hrp.AssemblyLinearVelocity = currentVelocity + launchImpulse
		else
			hrp.AssemblyLinearVelocity = launchImpulse
		end
		flightLaunchDirection = launchForward
		flightLaunchUntil = os.clock() + FLIGHT_INITIAL_LIFT_TIME
		flightPostLaunchBlendUntil = flightLaunchUntil + FLIGHT_POST_LAUNCH_BLEND_TIME
		flightLiftTween = nil
		flightBurstUntil = 0
		if FLIGHT_LIFT_SOUND_ID and FLIGHT_LIFT_SOUND_ID ~= "" then
			local liftSound = Instance.new("Sound")
			local played = pcall(function()
				liftSound.SoundId = FLIGHT_LIFT_SOUND_ID
				liftSound.Volume = 1
				liftSound.PlayOnRemove = false
				liftSound.Parent = hrp
				liftSound:Play()
			end)
			if played then
				Debris:AddItem(liftSound, 4)
			else
				liftSound:Destroy()
			end
		end
		enforceFloatAnimation()
		if refreshMobileFlightButtons then
			refreshMobileFlightButtons()
		end
		return true
	end

	local function updateFlightMovement(dt)
		if not flightEnabled then
			return
		end

		local character = LOCAL_PLAYER.Character
		if not character then
			stopFlight()
			return
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not hrp then
			stopFlight()
			return
		end

		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end

		local boost = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			or mobileBoostEnabled
		if ENABLE_FLIGHT_CAMERA_SHAKE then
			updateFlightBoostVfx(dt, boost)
		end
		local moveDirection = getFlightDirection(camera.CFrame, humanoid)
		local speed = boost and flightBoostSpeed or flightCruiseSpeed
		local targetVelocity = moveDirection * speed
		local response = moveDirection.Magnitude > 0 and FLIGHT_ACCEL_RESPONSE or FLIGHT_IDLE_RESPONSE
		local now = os.clock()
		local launchActive = now < flightLaunchUntil
		local postLaunchBlendActive = now < flightPostLaunchBlendUntil
		local burstActive = now < flightBurstUntil
		if launchActive then
			-- Smooth velocity-only takeoff avoids CFrame tween/physics conflicts near ground.
			local launchProgress = math.clamp(1 - ((flightLaunchUntil - now) / math.max(FLIGHT_INITIAL_LIFT_TIME, 0.001)), 0, 1)
			local launchUpSpeed = math.max(55, FLIGHT_INITIAL_LIFT_STUDS / math.max(FLIGHT_INITIAL_LIFT_TIME, 0.05))
			local launchForwardSpeed = math.max(110, FLIGHT_INITIAL_FORWARD_STUDS / math.max(FLIGHT_INITIAL_LIFT_TIME, 0.05))
			local launchTargetVelocity = (flightLaunchDirection * launchForwardSpeed) + Vector3.new(0, launchUpSpeed * (1 - launchProgress), 0)
			local launchAlpha = 1 - math.exp(-(FLIGHT_ACCEL_RESPONSE * 0.85) * math.max(dt or 0.016, 0))
			flightVelocity = hrp.AssemblyLinearVelocity:Lerp(launchTargetVelocity, launchAlpha)
			flightIsIdle = false
			hrp.AssemblyLinearVelocity = flightVelocity
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end
		if burstActive then
			local burstBase = math.max(FLIGHT_LAUNCH_BURST_SPEED, flightCruiseSpeed)
			local burstSpeed = boost and (burstBase * 1.45) or burstBase
			targetVelocity = (flightLaunchDirection * burstSpeed) + Vector3.new(0, math.max(targetVelocity.Y, 0), 0)
			response = FLIGHT_ACCEL_RESPONSE * 1.6
		end
		if postLaunchBlendActive then
			local blendAlpha = math.clamp((now - flightLaunchUntil) / math.max(FLIGHT_POST_LAUNCH_BLEND_TIME, 0.001), 0, 1)
			local liveVelocity = hrp.AssemblyLinearVelocity
			targetVelocity = liveVelocity:Lerp(targetVelocity, blendAlpha)
			response = response * (0.65 + (0.35 * blendAlpha))
		end
		if moveDirection.Magnitude <= 0.01 and not launchActive and not burstActive then
			targetVelocity = Vector3.zero
			response = FLIGHT_ACCEL_RESPONSE * 2
		end
		local alpha = 1 - math.exp(-response * math.max(dt or 0.016, 0))
		flightVelocity = flightVelocity:Lerp(targetVelocity, alpha)
		if flightVelocity.Magnitude < 0.05 then
			flightVelocity = Vector3.zero
		end
		flightIsIdle = (moveDirection.Magnitude <= 0.01) and (not launchActive) and (not burstActive)
		if humanoid.PlatformStand then
			humanoid.PlatformStand = false
		end
		if humanoid.Sit then
			humanoid.Sit = false
		end
		if not launchActive then
			hrp.AssemblyLinearVelocity = flightVelocity
		end
		hrp.AssemblyAngularVelocity = Vector3.zero
		updateFlightOrientation(hrp, camera.CFrame, dt)
	end

	local lastTeleport = 0
	local function teleportToAdminAbuse(targetName, label)
		local now = os.clock()
		if now - lastTeleport < TELEPORT_COOLDOWN then return end
		lastTeleport = now

		local adminAbuse = resolveAdminAbuse()
		if not adminAbuse then
			toast(label or "Admin Abuse", "AdminAbuse NOT FOUND", 2)
			return
		end

		local target = safeFindFirstChild(adminAbuse, targetName)
		if not target then
			local isVortexSuitTarget = targetName == "RiftsRig" or targetName == "RiftRig"
			local notFoundMessage = isVortexSuitTarget and "Vortex suit not found" or (targetName .. " NOT FOUND")
			toast(label or "Admin Abuse", notFoundMessage, 2)
			return
		end

		local targetCFrame = getObjectCFrame(target)
		if not targetCFrame then
			toast(label or "Admin Abuse", "Target has no valid position", 2)
			return
		end

		local hrp = resolveHRP()
		if hrp then
			hrp.CFrame = targetCFrame * CFrame.new(0, 5, 0)
		end
	end

	local ui = {
		style = {
			colors = COLORS,
			brand = BRAND,
			tweenService = TweenService,
		},
		frameMinHeight = 250,
		frameMaxHeight = 460,
		contentTop = 154,
		bottomPadding = 10,
	}
	function ui.createButton(parent, text, height, backgroundColor)
		return createButton(parent, text, height, backgroundColor, ui.style)
	end
	function ui.createInput(parent, placeholder, height)
		return createInput(parent, placeholder, height, ui.style)
	end
	function ui.animateButtonPress(button, baseColor)
		return animateButtonPress(button, baseColor, ui.style)
	end
	local shell = createFlashpointShell({
		uiName = UI_NAME,
		titleText = "Cronix - Flashpoint ⚡",
		disclaimerText = FLASHTIME_DISCLAIMER,
		frameWidth = FRAME_WIDTH,
		frameMaxHeight = ui.frameMaxHeight,
		contentTop = ui.contentTop,
		bottomPadding = ui.bottomPadding,
		colors = COLORS,
		createButton = ui.createButton,
	})
	if not shell then
		return
	end
	local pageRegistry = createPageRegistry(shell.contentScroller)
	shell.currentPageIndex = 1
	shell.uiCollapsed = false

	function refreshLayout()
		if shell.uiCollapsed then
			return
		end

		local pageName = pageRegistry.pageNames[shell.currentPageIndex]
		local layoutRef = pageRegistry.pageLayouts[pageName]
		local contentHeight = layoutRef and layoutRef.AbsoluteContentSize.Y or 0
		local desiredFrameHeight = math.clamp(ui.contentTop + contentHeight + ui.bottomPadding, ui.frameMinHeight, ui.frameMaxHeight)
		local scrollerHeight = desiredFrameHeight - ui.contentTop - ui.bottomPadding

		shell.contentScroller.Size = UDim2.new(1, -20, 0, scrollerHeight)
		shell.contentScroller.CanvasPosition = Vector2.new(0, 0)
		shell.contentScroller.CanvasSize = UDim2.fromOffset(0, math.max(contentHeight + 8, scrollerHeight))

		TweenService:Create(shell.frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(FRAME_WIDTH, desiredFrameHeight),
		}):Play()
	end

	function showPage(index)
		if index < 1 then
			index = #pageRegistry.pageNames
		elseif index > #pageRegistry.pageNames then
			index = 1
		end
		shell.currentPageIndex = index

		local pageName = pageRegistry.pageNames[shell.currentPageIndex]
		for _, name in ipairs(pageRegistry.pageNames) do
			pageRegistry.pages[name].Visible = name == pageName
		end

		shell.pageTitleButton.Text = string.format("%s (%d/%d)", pageName, shell.currentPageIndex, #pageRegistry.pageNames)
		task.spawn(refreshLayout)
	end

	if pageRegistry.pageLayouts["Main"] then
		pageRegistry.pageLayouts["Main"]:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshLayout)
	end
	if pageRegistry.pageLayouts["Farm"] then
		pageRegistry.pageLayouts["Farm"]:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshLayout)
	end
	if pageRegistry.pageLayouts["Trails"] then
		pageRegistry.pageLayouts["Trails"]:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshLayout)
	end
	if pageRegistry.pageLayouts["Running"] then
		pageRegistry.pageLayouts["Running"]:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshLayout)
	end

	function setupMainPageButtons()
		local input = ui.createInput(pageRegistry.mainPage, "Speed value:", 32)
		local lastSave = 0
		createActionButtonWithHandler(pageRegistry.mainPage, "Apply Speed", 32, {
			createButton = ui.createButton,
			animateButtonPress = ui.animateButtonPress,
			colors = COLORS,
			onClick = function()
			local now = os.clock()
			if now - lastSave < SAVE_COOLDOWN then return end
			lastSave = now

			local value = parseSpeed(input.Text)
			if not value then
				toast("Cronix", "Enter a number", 2)
				return
			end

			if value < MIN_RECOMMENDED_SPEED then
				toast("Cronix", "Minimum speed is " .. MIN_RECOMMENDED_SPEED, 3)
				return
			end

			local ok, updatedCount = applyAllRebirthValues(value)
			if ok then
				input.Text = tostring(value)
				toast("Cronix", updatedCount > 0 and "Saved speed: " .. value or "Speed already set", 2)
			end
			end,
		})

		local abilitiesClaimed = false
		createActionButtonWithHandler(pageRegistry.mainPage, "Claim Abilities", 30, {
			createButton = ui.createButton,
			animateButtonPress = ui.animateButtonPress,
			colors = COLORS,
			onClick = function()
			if abilitiesClaimed then
				toast("Claim Abilities", "Abilities already claimed", 2)
				return
			end

			local abilities = resolveAbilities()
			if not abilities then
				toast("Claim Abilities", "Abilities folder not found", 2)
				return
			end

			local updatedCount = 0
			for _, valueObject in abilities:GetChildren() do
				if valueObject:IsA("ValueBase") then
					local currentValue = valueObject.Value
					local targetValue

					if typeof(currentValue) == "number" then
						targetValue = 1
					elseif typeof(currentValue) == "boolean" then
						targetValue = true
					elseif typeof(currentValue) == "string" then
						targetValue = "1"
					end

					if targetValue ~= nil and currentValue ~= targetValue then
						valueObject.Value = targetValue
						updatedCount = updatedCount + 1
					end
				end
			end

			if updatedCount > 0 then
				abilitiesClaimed = true
				toast("Claim Abilities", "Abilities claimed", 2)
			else
				toast("Claim Abilities", "Abilities already claimed", 2)
			end
			end,
		})

		createActionButtonWithHandler(pageRegistry.mainPage, "God Mode", 30, {
			createButton = ui.createButton,
			animateButtonPress = ui.animateButtonPress,
			colors = COLORS,
			onClick = function()
			if blockWraithDamage then
				toast("God Mode", "God mode already enabled", 2)
				return
			end
			blockWraithDamage = true
			toast("God Mode", "Enabled", 2)
			end,
		})

		createActionButtonWithHandler(pageRegistry.mainPage, "Flight", 30, {
			createButton = ui.createButton,
			animateButtonPress = ui.animateButtonPress,
			colors = COLORS,
			onClick = function()
			flightHotkeyEnabled = true
			if flightEnabled then
				stopFlight("Disabled")
			else
				if startFlight(false) then
					toast("Flight", "Flight enabled", 2)
					toast("Flight", "Press Q to fly and land", 3)
				end
			end
			end,
		})

	end
	setupMainPageButtons()
	setupMainPageButtons = nil

	--[[
	do
		local riftButton = ui.createButton(adminAbusePage, "Teleport to vortex rift", 32)
		riftButton.MouseButton1Click:Connect(function()
			ui.animateButtonPress(riftButton, COLORS.Button)
			teleportToAdminAbuse("Rift", "Rift TP")
		end)

		local suitButton = ui.createButton(adminAbusePage, "Teleport to suit", 32)
		suitButton.MouseButton1Click:Connect(function()
			ui.animateButtonPress(suitButton, COLORS.Button)
			teleportToAdminAbuse("RiftsRig", "Vortex Suit TP")
		end)

		local timmyButton = createComingSoonActionButton(farmPage, "Auto Farm (Coming Soon)", "Auto Farm", {
			createButton = ui.createButton,
			toast = toast,
			brand = BRAND,
		})
		timmyButton.MouseButton1Click:Connect(function()
			if timmyRunning then
				stopTimmy("Disabled", true)
			end
		end)
	end

	createComingSoonActionButton(funStuffPage, "Claim Emotes", "Claim Emotes", {
		createButton = ui.createButton,
		toast = toast,
		brand = BRAND,
	})
	createComingSoonActionButton(funStuffPage, "Customize Animations", "Customize Animations", {
		createButton = ui.createButton,
		toast = toast,
		brand = BRAND,
	})
	createComingSoonActionButton(funStuffPage, "See non- Flashtime players", "See non- Flashtime players", {
		createButton = ui.createButton,
		toast = toast,
		brand = BRAND,
	})
	createComingSoonActionButton(funStuffPage, "Claim obtainable Codes", "Claim obtainable Codes", {
		createButton = ui.createButton,
		toast = toast,
		brand = BRAND,
	})
	]]

	addOptionButtonsToPage(pageRegistry.customTrailsPage, {
		{ label = "Aurora", value = "Aurora" },
		{ label = "Borealis", value = "NothernLights" },
		{ label = "Captain Cold", value = "CaptainZero" },
		{ label = "CW", value = "CW" },
		{ label = "DCEU", value = "DCEU" },
		{ label = "Defiled", value = "DEFILED" },
		{ label = "Ember", value = "EMBER" },
		{ label = "Galactic Globe", value = "GalacticGlobe" },
		{ label = "Hellzip", value = "HELLZIP" },
		{ label = "Lantern", value = "LANTERN" },
		{ label = "Lunar Shade", value = "LUNAR" },
		{ label = "Omega", value = "OMEGA" },
		{ label = "Solarflare", value = "SOLARFLARE" },
		{ label = "Uhh...", value = "AI" },
		{ label = "Valentines", value = "Valentines" },
	}, {
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		colors = COLORS,
		onSelected = applyCustomTrail,
	})

	addOptionButtonsToPage(pageRegistry.runningPage, {
		{ label = "Brightburn", value = "StrifeFlight" },
		{ label = "Cosmic", value = "CosmicFloat" },
		{ label = "Cupid", value = "CupidFloat" },
		{ label = "DCEU", value = "DCEU" },
		{ label = "Defiled", value = "defiled" },
		{ label = "JL", value = "JL" },
		{ label = "Lunar Shade", value = "LunarStep" },
		{ label = "Normal", value = "Normal" },
		{ label = "Skating", value = "IceSkater" },
		{ label = "Skating idk", value = "MannySkates" },
		{ label = "Sonic", value = "Sonic" },
		{ label = "Villan", value = "Villain" },
	}, {
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		colors = COLORS,
		onSelected = applyRunningAnim,
	})

	addDiscordFooterToPage(pageRegistry.mainPage, {
		colors = COLORS,
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		toast = toast,
		discordInvite = DISCORD_INVITE,
	})
	addDiscordFooterToPage(pageRegistry.farmPage, {
		colors = COLORS,
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		toast = toast,
		discordInvite = DISCORD_INVITE,
	})
	-- addDiscordFooterToPage(adminAbusePage, {
	-- 	colors = COLORS,
	-- 	createButton = createButton,
	-- 	animateButtonPress = animateButtonPress,
	-- 	toast = toast,
	-- 	discordInvite = DISCORD_INVITE,
	-- })
	-- addDiscordFooterToPage(funStuffPage, {
	-- 	colors = COLORS,
	-- 	createButton = createButton,
	-- 	animateButtonPress = animateButtonPress,
	-- 	toast = toast,
	-- 	discordInvite = DISCORD_INVITE,
	-- })
	addDiscordFooterToPage(pageRegistry.customTrailsPage, {
		colors = COLORS,
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		toast = toast,
		discordInvite = DISCORD_INVITE,
	})
	addDiscordFooterToPage(pageRegistry.runningPage, {
		colors = COLORS,
		createButton = ui.createButton,
		animateButtonPress = ui.animateButtonPress,
		toast = toast,
		discordInvite = DISCORD_INVITE,
	})

	shell.prevPageButton.MouseButton1Click:Connect(function()
		ui.animateButtonPress(shell.prevPageButton, COLORS.Button)
		showPage(shell.currentPageIndex - 1)
	end)

	shell.nextPageButton.MouseButton1Click:Connect(function()
		ui.animateButtonPress(shell.nextPageButton, COLORS.Button)
		showPage(shell.currentPageIndex + 1)
	end)

	function setCollapsed(collapsed)
		shell.uiCollapsed = collapsed
		for _, item in ipairs({ shell.disclaimer, shell.pageNav, shell.contentScroller }) do
			item.Visible = not shell.uiCollapsed
		end
		shell.collapseButton.Text = shell.uiCollapsed and "+" or "-"

		local targetHeight
		if shell.uiCollapsed then
			targetHeight = FRAME_COLLAPSED_HEIGHT
		else
			local pageName = pageRegistry.pageNames[shell.currentPageIndex]
			local layoutRef = pageRegistry.pageLayouts[pageName]
			local contentHeight = layoutRef and layoutRef.AbsoluteContentSize.Y or 0
			targetHeight = math.clamp(ui.contentTop + contentHeight + ui.bottomPadding, ui.frameMinHeight, ui.frameMaxHeight)
		end

		TweenService:Create(shell.frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(FRAME_WIDTH, targetHeight),
		}):Play()
	end

	showPage(1)
	setCollapsed(false)
	mountMobileFlightHud({
		touchEnabled = UserInputService.TouchEnabled,
		colors = COLORS,
		getFlightEnabled = function()
			return flightEnabled
		end,
		getMobileBoostEnabled = function()
			return mobileBoostEnabled
		end,
		onToggleFlight = function()
			flightHotkeyEnabled = true
			if flightEnabled then
				stopFlight("Disabled")
			else
				startFlight(true)
			end
		end,
		onToggleBoost = function()
			mobileBoostEnabled = not mobileBoostEnabled
		end,
		setRefresh = function(callback)
			refreshMobileFlightButtons = callback
		end,
	})
	if ENABLE_FLIGHT_CAMERA_SHAKE then
		bindFlightBoostShake()
	else
		pcall(function()
			RunService:UnbindFromRenderStep(FLIGHT_SHAKE_RENDER_STEP)
		end)
		clearFlightBoostVfx()
	end
	bindTimmyManualAttackGuard()

	shell.collapseButton.MouseButton1Click:Connect(function()
		setCollapsed(not shell.uiCollapsed)
	end)

	if getgenv().__CRONIX_FLOAT_ANIM_CONN and getgenv().__CRONIX_FLOAT_ANIM_CONN.Disconnect then
		getgenv().__CRONIX_FLOAT_ANIM_CONN:Disconnect()
	end
	getgenv().__CRONIX_FLOAT_ANIM_CONN = RunService.Heartbeat:Connect(function(dt)
		if getgenv().__CRONIX_RUNTIME_TOKEN ~= CRONIX_RUNTIME_TOKEN then
			return
		end

		if flightEnabled then
			updateFlightMovement(dt)
			enforceFloatAnimation()
		end

		local now = os.clock()
		if refreshMobileFlightButtons and (now - (getgenv().__CRONIX_MOBILE_REFRESH_T or 0) >= (PERFORMANCE_MODE and 0.22 or 0.1)) then
			getgenv().__CRONIX_MOBILE_REFRESH_T = now
			refreshMobileFlightButtons()
		end
	end)

	if getgenv().__CRONIX_FLIGHT_RESET_CONN and getgenv().__CRONIX_FLIGHT_RESET_CONN.Disconnect then
		getgenv().__CRONIX_FLIGHT_RESET_CONN:Disconnect()
	end
	getgenv().__CRONIX_FLIGHT_RESET_CONN = LOCAL_PLAYER.CharacterAdded:Connect(function(character)
		flightEnabled = false
		mobileBoostEnabled = false
		clearFlightBoostVfx()
		reapplySavedTrailAndAnim()
		if refreshMobileFlightButtons then
			refreshMobileFlightButtons()
		end
		task.delay(0.3, function()
			stopFlightAnimation(character)
		end)
	end)

	if getgenv().__CRONIX_FLIGHT_KEY_CONN and getgenv().__CRONIX_FLIGHT_KEY_CONN.Disconnect then
		getgenv().__CRONIX_FLIGHT_KEY_CONN:Disconnect()
	end
	getgenv().__CRONIX_FLIGHT_KEY_CONN = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode ~= Enum.KeyCode.Q then
			return
		end
		if not flightHotkeyEnabled then
			return
		end

		if flightEnabled then
			stopFlight("Disabled")
		else
			if startFlight(true) then
				toast("Flight", "Enabled. Press Q to fly or land. Hold shift to boost", 2)
			end
		end
		if refreshMobileFlightButtons then
			refreshMobileFlightButtons()
		end
	end)

	toast("Disclaimer", FLASHTIME_WARNING, 5)
