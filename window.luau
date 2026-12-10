-- ADB Idea for Tern. Each operation picks a device (asks only when several are connected), finds the app of
-- the focused pane's Gradle project on it, and runs one adb call. Palette rows sit in group "ADB Commands";
-- ⌃⇧A opens the numbered ADB Operations popup.

local GROUP = "ADB Commands"
local ICON = "terminal"
local LAUNCH = "c=$(cmd package resolve-activity --brief -c android.intent.category.LAUNCHER %s | tail -n 1); "
	.. "case $c in */*) am start -n $c ;; *) monkey -p %s -c android.intent.category.LAUNCHER 1 ;; esac"

type Op = { id: string, title: string, done: string, run: (adb: string, serial: string, pkg: string) -> { string }, expect: string? }

local function launch(pkg: string): string
	return string.format(LAUNCH, pkg, pkg)
end

local function shell(adb: string, serial: string, script: string): { string }
	return { adb, "-s", serial, "shell", script }
end

local OPS: { Op } = {
	{
		id = "uninstall", title = "ADB Uninstall App", done = "Uninstalled", expect = "Success",
		run = function(adb, serial, pkg) return { adb, "-s", serial, "uninstall", pkg } end,
	},
	{
		id = "kill", title = "ADB Kill App", done = "Killed",
		run = function(adb, serial, pkg) return shell(adb, serial, `am force-stop {pkg}`) end,
	},
	{
		id = "start", title = "ADB Start App", done = "Started",
		run = function(adb, serial, pkg) return shell(adb, serial, launch(pkg)) end,
	},
	{
		id = "restart", title = "ADB Restart App", done = "Restarted",
		run = function(adb, serial, pkg) return shell(adb, serial, `am force-stop {pkg}; {launch(pkg)}`) end,
	},
	{
		id = "clear", title = "ADB Clear App Data", done = "Cleared the data of", expect = "Success",
		run = function(adb, serial, pkg) return shell(adb, serial, `pm clear {pkg}`) end,
	},
	{
		id = "clear-restart", title = "ADB Clear App Data and Restart", done = "Cleared and restarted", expect = "Success",
		run = function(adb, serial, pkg)
			return shell(adb, serial, `r=$(pm clear {pkg}); echo "$r"; case $r in *Success*) {launch(pkg)} ;; esac`)
		end,
	},
}

-- ── adb ──

local adb_bin: string? = nil

local function adb_path(): string
	if adb_bin then
		return adb_bin
	end
	local home = tern.getenv("HOME") or ""
	for _, sdk in { tern.getenv("ANDROID_HOME"), tern.getenv("ANDROID_SDK_ROOT"), home .. "/Library/Android/sdk", home .. "/Android/Sdk" } do
		if sdk and tern.fs.exists(sdk .. "/platform-tools/adb") then
			adb_bin = sdk .. "/platform-tools/adb"
			return adb_bin :: string
		end
	end
	adb_bin = "adb"
	return "adb"
end

local function output(r: ProcessResult): string
	return ((r.stdout .. "\n" .. r.stderr):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Runs argv; `cb` gets the result and a fresh cx. A spawn failure (no adb) toasts instead.
local function run(cx: WindowCx, argv: { string }, cb: (r: ProcessResult, cx: WindowCx) -> ())
	local ok, err = pcall(tern.process.run, argv, { timeout_ms = 30000 }, function(r: ProcessResult, cx2: WindowCx?)
		cb(r, cx2 or cx)
	end)
	if not ok then
		cx:toast("error", "ADB: couldn't run adb", tostring(err))
	end
end

-- ── Device ──

type Device = { serial: string, label: string }

local function pick_device(cx: WindowCx, cb: (d: Device, cx: WindowCx) -> ())
	run(cx, { adb_path(), "devices", "-l" }, function(r, cx2)
		if r.status ~= 0 then
			cx2:toast("error", "ADB: adb devices failed", output(r))
			return
		end
		local ready: { Device } = {}
		local other: { string } = {}
		for line in r.stdout:gmatch("[^\n]+") do
			local serial, state, rest = line:match("^(%S+)%s+(%S+)%s*(.*)$")
			if serial and serial ~= "List" and state then
				if state == "device" then
					local model = rest:match("model:(%S+)")
					table.insert(ready, { serial = serial, label = if model then model:gsub("_", " ") else serial })
				else
					table.insert(other, `{serial} ({state})`)
				end
			end
		end
		if #ready == 0 then
			cx2:toast("error", "ADB: no device connected", if #other > 0 then table.concat(other, ", ") else nil)
			return
		end
		if #ready == 1 then
			cb(ready[1], cx2)
			return
		end
		local last = tern.kv.get("device")
		local items = {}
		for _, d in ready do
			local item = { label = d.label, detail = d.serial, current = d.serial == last, device = d }
			table.insert(items, if item.current then 1 else #items + 1, item)
		end
		cx2:pick({ items = items, placeholder = "Which device?", icon = ICON }):next(function(item, _, cx3)
			if item then
				tern.kv.set("device", item.device.serial)
				cb(item.device, cx3 or cx2)
			end
		end)
	end)
end

-- ── App ──

local function read(path: string): string?
	local ok, text = pcall(tern.fs.read, path, 1048576)
	return if ok then text else nil
end

local function is_file(path: string): boolean
	local ok, yes = pcall(tern.fs.exists, path)
	return ok and yes
end

-- The Gradle root (the nearest directory up from `dir` with a settings script), or nil.
local function gradle_root(dir: string): string?
	local d: string? = dir
	while d and d ~= "" do
		if is_file(d .. "/settings.gradle.kts") or is_file(d .. "/settings.gradle") then
			return d
		end
		d = d:match("^(.+)/[^/]+$")
	end
	return nil
end

-- applicationIds of the root's application modules (the root and its direct subdirectories).
local function app_ids(root: string): { string }
	local ids: { string } = {}
	local dirs = { root }
	local ok, names = pcall(tern.fs.list, root)
	if ok then
		for _, name in names do
			if name:sub(1, 1) ~= "." and name ~= "build" then
				table.insert(dirs, root .. "/" .. name)
			end
		end
	end
	for _, dir in dirs do
		local text = read(dir .. "/build.gradle.kts") or read(dir .. "/build.gradle")
		local lower = if text then text:lower() else ""
		if lower:find("android.application", 1, true) or lower:find("androidapplication", 1, true) then
			local id = (text :: string):match("applicationId%s*=?%s*[\"']([%w%._]+)[\"']")
			if id and not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

local function focused_cwd(cx: WindowCx): string
	local pane = cx.session:focused()
	local info = if pane then cx.session:pane(pane) else nil
	return if info and info.cwd then info.cwd else ""
end

local function choose(cx: WindowCx, key: string, pkgs: { string }, placeholder: string, cb: (pkg: string, cx: WindowCx) -> ())
	local items = {}
	for _, p in pkgs do
		table.insert(items, { label = p, pkg = p })
	end
	cx:pick({ items = items, placeholder = placeholder, icon = ICON }):next(function(item, _, cx2)
		if item then
			tern.kv.set(key, item.pkg)
			cb(item.pkg, cx2 or cx)
		end
	end)
end

-- The project's app on `device`: its applicationId, or an installed variant of it (`.debug` suffixes, flavors);
-- asks when several are installed, or picks from the device's own apps outside a Gradle project. A choice is
-- remembered per project; `fresh` asks again.
local function pick_app(cx: WindowCx, device: Device, fresh: boolean, cb: (pkg: string, cx: WindowCx) -> ())
	local root = gradle_root(focused_cwd(cx))
	local ids = if root then app_ids(root) else {}
	local key = "app:" .. (root or "")
	local argv = { adb_path(), "-s", device.serial, "shell", "pm", "list", "packages" }
	if #ids == 0 then
		table.insert(argv, "-3")
	end
	run(cx, argv, function(r, cx2)
		if r.status ~= 0 then
			cx2:toast("error", `ADB: couldn't list apps on {device.label}`, output(r))
			return
		end
		local installed: { [string]: boolean } = {}
		local all: { string } = {}
		for pkg in r.stdout:gmatch("package:([%w%._]+)") do
			installed[pkg] = true
			table.insert(all, pkg)
		end
		table.sort(all)
		local remembered = tern.kv.get(key)
		if not fresh and type(remembered) == "string" and installed[remembered] then
			cb(remembered, cx2)
			return
		end
		if #ids == 0 then
			if #all == 0 then
				cx2:toast("error", `ADB: no apps installed on {device.label}`)
				return
			end
			choose(cx2, key, all, `Which app on {device.label}?`, cb)
			return
		end
		local matches: { string } = {}
		for _, pkg in all do
			for _, id in ids do
				if pkg == id or pkg:sub(1, #id + 1) == id .. "." then
					table.insert(matches, pkg)
					break
				end
			end
		end
		if #matches == 0 then
			cx2:toast("error", `ADB: {table.concat(ids, ", ")} isn't installed on {device.label}`)
		elseif #matches == 1 then
			cb(matches[1], cx2)
		else
			choose(cx2, key, matches, `Which variant on {device.label}?`, cb)
		end
	end)
end

-- ── Operations ──

local function perform(cx: WindowCx, op: Op)
	pick_device(cx, function(device, cx2)
		pick_app(cx2, device, false, function(pkg, cx3)
			run(cx3, op.run(adb_path(), device.serial, pkg), function(r, cx4)
				local out = output(r)
				local failed = r.status ~= 0
					or out:find("Error", 1, true) ~= nil
					or out:find("Failure", 1, true) ~= nil
					or out:find("aborted", 1, true) ~= nil
					or (op.expect ~= nil and out:find(op.expect, 1, true) == nil)
				if failed then
					cx4:toast("error", `ADB: {op.title} failed for {pkg}`, if out ~= "" then out else `exit {r.status}`)
				else
					cx4:toast("success", `{op.done} {pkg}`, device.label)
				end
			end)
		end)
	end)
end

tern.command({
	id = "popup",
	title = "ADB Commands",
	icon = ICON,
	group = GROUP,
	keys = { "ctrl+shift+a" },
	run = function(cx)
		local items = {}
		for i, op in OPS do
			table.insert(items, { label = `{i}. {op.title}`, op = op })
		end
		cx:pick({ items = items, placeholder = "ADB Operations Popup", icon = ICON, action = "run" }):next(function(item, _, cx2)
			if item then
				perform(cx2 or cx, item.op)
			end
		end)
	end,
})

for _, op in OPS do
	tern.command({ id = op.id, title = op.title, icon = ICON, group = GROUP, run = function(cx) perform(cx, op) end })
end

tern.command({
	id = "choose-app",
	title = "ADB Choose App…",
	icon = ICON,
	group = GROUP,
	run = function(cx)
		pick_device(cx, function(device, cx2)
			pick_app(cx2, device, true, function(pkg, cx3)
				cx3:toast("info", `ADB commands now use {pkg}`, device.label)
			end)
		end)
	end,
})
