-- Hyprland Lua config. https://wiki.hypr.land/Configuring/
-- Hyprland 0.55+ loads hyprland.lua instead of hyprland.conf.

------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Monitors/
-- Catch-all for any monitor without its own rule (e.g. an unknown external
-- screen): native resolution, placed next to the others, scale picked from
-- its DPI. The named eDP-1 and ASUS rules below are more specific and win.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- hl.monitor({ output = "", mode = "4096x2160@60", position = "auto", scale = 2 })
-- hl.monitor({ output = "HDMI-A-2", mode = "4096x2160@60", position = "auto", scale = 2 })

-- Docked mode: while the ASUS VG27A (on the DisplayLink dock) is connected,
-- the laptop screen is off and the ASUS runs at its own resolution/scale.
-- SUPER+SHIFT+D turns the laptop screen back on until the next undock.
-- Matched by description because the DisplayLink connector name (DVI-I-N)
-- can change between plugs.
local dockedDesc = "ASUSTek COMPUTER INC VG27A S1LMQS030526"
local runtimeDir = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local laptopOnFlag = runtimeDir .. "/una-laptop-screen-on"
local dockStateFile = runtimeDir .. "/una-dock-state"

local function fileExists(path)
  local f = io.open(path, "r")
  if f then f:close() return true end
  return false
end

local function isDockedMonitor(m)
  return m ~= nil and m.description ~= nil and m.description:find(dockedDesc, 1, true) ~= nil
end

local function dockedMonitorConnected()
  for _, m in ipairs(hl.get_monitors() or {}) do
    if isDockedMonitor(m) then return true end
  end
  return false
end

local function readDockState()
  local f = io.open(dockStateFile, "r")
  if not f then return nil end
  local s = f:read("*l")
  f:close()
  return s
end

local docked = dockedMonitorConnected()
do
  local f = io.open(dockStateFile, "w")
  if f then f:write(docked and "docked" or "undocked") f:close() end
end
if not docked then os.remove(laptopOnFlag) end

-- Scale 1.25 (2048x1152 logical): at 1 the ASUS matches the laptop's physical
-- pixel size, but sits farther away, so everything reads too small.
hl.monitor({ output = "desc:" .. dockedDesc, mode = "preferred", position = "0x0", scale = 1.25 })
if docked and not fileExists(laptopOnFlag) then
  hl.monitor({ output = "eDP-1", disabled = true })
else
  hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 2 })
end

-- Monitor rules are evaluated when the config loads, so reload when the
-- docked monitor comes or goes. The state file stops reload loops: only
-- reload when docked/undocked actually changed.
local function onMonitorChange(event)
  return function(m)
    local nowDocked
    if isDockedMonitor(m) then
      nowDocked = (event == "added")
    elseif m == nil or m.description == nil then
      nowDocked = dockedMonitorConnected()
    else
      return -- some other monitor (e.g. eDP-1 being switched off)
    end
    if (nowDocked and "docked" or "undocked") ~= readDockState() then
      hl.exec_cmd("hyprctl reload")
    end
  end
end
hl.on("monitor.added", onMonitorChange("added"))
hl.on("monitor.removed", onMonitorChange("removed"))

---------------------
---- MY PROGRAMS ----
---------------------

local terminal = "kitty"
local fileManager = "yazi"
local menu = "wofi --show drun"
local runAliases = os.getenv("HOME") .. "/.config/una/bin/run_aliases.sh"
local startPanel = os.getenv("HOME") .. "/.config/una/bin/start_panel"
local brightness = os.getenv("HOME") .. "/.config/una/bin/una-brightness"
local browser = "chromium-browser"
local mainMod = "SUPER"

-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
  -- Chromium (and other portal clients) need graphical-session.target; tty
  -- Hyprland never starts it, so xdg-desktop-portal fails with "dependency".
  hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
  hl.exec_cmd("systemctl --user start hyprland-session.service")
  hl.exec_cmd(startPanel)
  hl.exec_cmd("hyprpaper")
  -- Idle lock (5 min) and lock-before-sleep on lid close; see hypridle.conf
  hl.exec_cmd("hypridle")
  -- Korean input (Hangul); Alt+Space toggles
  hl.exec_cmd("fcitx5 -d --replace")
  -- NetworkManager secret agent: supplies saved Wi-Fi passwords (eduroam)
  -- from GNOME Keyring so those connections autoconnect after login
  hl.exec_cmd("nm-applet --indicator")
  hl.exec_cmd('hyprctl setcursor "Adwaita" 24')
  -- So GTK/portal apps (and Chromium) pick up light mode
  hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-light")
  -- Warn if evdi (DisplayLink) did not build for a newly installed kernel.
  -- Delayed so the panel's notification daemon is up.
  hl.exec_cmd("sh -c 'sleep 10; [ -x /usr/local/sbin/una-evdi-kernel ] && /usr/local/sbin/una-evdi-kernel notify'")
end)

hl.on("hyprland.shutdown", function()
  hl.exec_cmd("systemctl --user stop hyprland-session.service")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
-- fcitx5 input method. GTK apps use Wayland text-input, so no GTK_IM_MODULE.
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("SDL_IM_MODULE", "fcitx")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 5,
    border_size = 1,
    col = {
      active_border = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
      inactive_border = "rgba(595959aa)",
    },
    resize_on_border = false,
    allow_tearing = false,
    layout = "dwindle",
  },

  decoration = {
    rounding = 10,
    rounding_power = 2,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    shadow = {
      enabled = true,
      range = 4,
      render_power = 3,
      color = "rgba(1a1a1aee)",
    },
    blur = {
      enabled = true,
      size = 4,
      passes = 2,
      vibrancy = 0.1696,
    },
  },

  animations = {
    enabled = true,
  },

  dwindle = {
    preserve_split = true,
  },

  master = {
    new_status = "master",
  },

  misc = {
    animate_manual_resizes = true,
    allow_session_lock_restore = true,
    force_default_wallpaper = -1,
    disable_hyprland_logo = false,
    focus_on_activate = true, -- Makes notifications focus the window --
    -- Wake the screen on any input. If DPMS ends up off after resume, nothing
    -- else turns it back on: a black screen with only the touch bar lit.
    key_press_enables_dpms = true,
    mouse_move_enables_dpms = true,
  },

  input = {
    kb_layout = "gb",
    kb_variant = "mac",
    kb_model = "",
    kb_options = "",
    kb_rules = "",
    follow_mouse = 1,
    -- Hyprland range is -1.0 .. 1.0; 1.0 is maximum pointer speed
    sensitivity = 0.5,
    touchpad = {
      natural_scroll = true,
      -- macOS-style: 1-finger click = left, 2 = right, 3 = middle
      clickfinger_behavior = true,
    },
  },

  -- Peglin / game performance
  debug = {
    vfr = true,
  },

  binds = {
    scroll_event_delay = 20,
  },
})

-- Built-in Asahi trackpad shows up as a mouse; set clickfinger on the device too.
hl.device({
  name = "apple-mtp-multi-touch",
  natural_scroll = true,
  clickfinger_behavior = true,
  sensitivity = 0.7,
})

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 5, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5, bezier = "easeOutQuint", style = "slide" })

-- Semi-transparent wofi CSS (rgba) + blur = glass. no_anim avoids open flicker.
hl.layer_rule({
  match = { namespace = "wofi" },
  blur = true,
  ignore_alpha = 0.5,
  no_anim = true,
})

-- slurp's overlay fades out after a selection, and grim captures it mid-fade
-- (black border in screenshots). Drop it instantly instead.
hl.layer_rule({
  match = { namespace = "selection" },
  no_anim = true,
})

-- No blur on wayle-bar-*: themes with a translucent bar (moo, 0.7) should
-- show the wallpaper sharp. Menus share the bar's alpha, so they lose blur too.

-- Smart gaps / no gaps when only
hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
hl.window_rule({
  name = "no-gaps-wtv1",
  match = { float = false, workspace = "w[tv1]" },
  border_size = 0,
  rounding = 0,
})
hl.window_rule({
  name = "no-gaps-f1",
  match = { float = false, workspace = "f[1]" },
  border_size = 0,
  rounding = 0,
})

hl.device({
  name = "epic-mouse-v1",
  sensitivity = -0.5,
})

-- Lofree Flow84 is a US ANSI board, not the laptop's UK Mac layout.
-- una(lofree), from ~/.config/xkb/symbols/una: US Mac (backtick left of 1)
-- with Option+[ as a dead umlaut, same as the laptop.
-- The key right of space sends Super_R, not Alt, so make it the Option key.
hl.device({
  name = "flow84-l@lofree",
  kb_layout = "una",
  kb_variant = "lofree",
  kb_options = "lv3:rwin_switch",
})

---------------------
---- KEYBINDINGS ----
---------------------

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exit())
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + SHIFT + space", hl.dsp.exec_cmd(runAliases))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd(startPanel .. " restart"))
-- Through hypridle's lock_cmd (una-lock), so manual locks also log and recover
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("loginctl lock-session"))
-- Docked mode: toggle the laptop screen while the ASUS is connected
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd(
  [[sh -c 'f="${XDG_RUNTIME_DIR:-/tmp}/una-laptop-screen-on"; if [ -e "$f" ]; then rm "$f"; else touch "$f"; fi; hyprctl reload']]))

-- Four-finger horizontal trackpad swipe switches workspaces
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })

-- macOS-style screenshots, copied to the clipboard (not saved to disk)
hl.bind("CTRL + SHIFT + 3", hl.dsp.exec_cmd("hyprshot -m output -m active --clipboard-only"))
hl.bind("CTRL + SHIFT + 4", hl.dsp.exec_cmd("hyprshot -m region --clipboard-only"))

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

for i = 1, 10 do
  local key = i % 10
  hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Last workspace; a second press returns, so 1 → 3 → Super+Tab toggles 1 and 3.
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))

hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Super + horizontal scroll (e.g. a Magic Mouse swipe) switches workspaces.
-- Not bound without Super: the Magic Mouse driver reports one- and two-finger
-- movement as the same scroll, so a plain bind would steal sideways scrolling.
-- One swipe sends a burst of scroll events, so switch once and ignore the
-- rest of the burst.
local swipeCooldownMs = 400
local swipeCoolingDown = false
local function swipeWorkspace(workspace)
  return function()
    if swipeCoolingDown then
      return
    end
    swipeCoolingDown = true
    hl.dispatch(hl.dsp.focus({ workspace = workspace }))
    hl.timer(function()
      swipeCoolingDown = false
    end, { timeout = swipeCooldownMs, type = "oneshot" })
  end
end
hl.bind(mainMod .. " + mouse_right", swipeWorkspace("e+1"))
hl.bind(mainMod .. " + mouse_left", swipeWorkspace("e-1"))

-- 1:1 swipe between workspaces. Direction follows gestures.workspace_swipe_invert
-- (default true, so the view follows the fingers, matching natural_scroll).
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

local resizeInterval = 100
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.resize({ x = -resizeInterval, y = 0, relative = true }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.resize({ x = resizeInterval, y = 0, relative = true }))
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.resize({ x = 0, y = -resizeInterval, relative = true }))
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.resize({ x = 0, y = resizeInterval, relative = true }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
-- Focused monitor: laptop screen via brightnessctl, external via DDC/CI
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(brightness .. " up"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(brightness .. " down"), { locked = true, repeating = true })

hl.bind(mainMod .. " + SHIFT + mouse_down", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"))
hl.bind(mainMod .. " + SHIFT + mouse_up", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))

hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
  name = "suppress-maximize-events",
  match = { class = ".*" },
  suppress_event = "maximize",
})

hl.window_rule({
  name = "fix-xwayland-drags",
  match = {
    class = "^$",
    title = "^$",
    xwayland = true,
    float = true,
    fullscreen = false,
    pin = false,
  },
  no_focus = true,
})
