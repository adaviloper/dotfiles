-- DP-1 drops its hotplug signal briefly when it wakes from DPMS off (started
-- after the 2026-12-04 upgrade: Hyprland 0.57, aquamarine 0.16, NVIDIA 620).
-- During that blip the output falls back to 1920x1080 and Hyprland clamps any
-- floating window that sits outside it, so windows on the right side of the
-- ultrawide end up on the left. The clamped positions stick once DP-1 is back.
--
-- Fix: keep a snapshot of floating window geometry while DP-1 is at its full
-- width, pause snapshots whenever the monitor layout changes, and restore the
-- snapshot once DP-1 is back at full width.

local PRIMARY_MONITOR = "DP-1"
local SNAPSHOT_INTERVAL_MS = 2000
local RESTORE_DELAY_MS = 1000

local snapshot = {}
-- Paused from any monitor change until the restore has run, so a snapshot
-- taken right after reconnect cannot capture the clamped positions.
local paused = false
local restore_timer = nil

local function xy(v)
  if type(v) ~= "table" then return nil end
  local x = v.x or v[1]
  local y = v.y or v[2]
  if x == nil or y == nil then return nil end
  return x, y
end

local function primary_ready()
  for _, m in ipairs(hl.get_monitors()) do
    if m.name == PRIMARY_MONITOR then
      return m.enabled ~= false and m.width == mon_w
    end
  end
  return false
end

local function take_snapshot()
  if paused or not primary_ready() then return end
  local fresh = {}
  for _, w in ipairs(hl.get_windows()) do
    -- fullscreen is 0 (not nil) for normal windows, and 0 is truthy in Lua
    if w.mapped and w.floating and (w.fullscreen or 0) == 0 and w.monitor and w.monitor.name == PRIMARY_MONITOR then
      local x, y = xy(w.at)
      local sw, sh = xy(w.size)
      if x and sw then
        fresh[w.address] = { x = x, y = y, w = sw, h = sh }
      end
    end
  end
  snapshot = fresh
end

local function restore_snapshot()
  for _, w in ipairs(hl.get_windows()) do
    local g = snapshot[w.address]
    if g and w.floating then
      local x, y = xy(w.at)
      local sw, sh = xy(w.size)
      if x ~= g.x or y ~= g.y or sw ~= g.w or sh ~= g.h then
        hl.dispatch(hl.dsp.window.resize({ window = w, x = g.w, y = g.h, relative = false }))
        hl.dispatch(hl.dsp.window.move({ window = w, x = g.x, y = g.y, relative = false }))
      end
    end
  end
end

-- Each monitor event pushes the restore back, so it runs once the blip settles.
local schedule_restore
schedule_restore = function()
  paused = true
  if restore_timer then restore_timer:set_enabled(false) end
  restore_timer = hl.timer(function()
    restore_timer:set_enabled(false)
    restore_timer = nil
    if not primary_ready() then
      schedule_restore() -- still mid-blip; retry until DP-1 is back at full width
      return
    end
    -- Unpause first so an error in restore cannot leave snapshots paused forever
    paused = false
    restore_snapshot()
  end, { timeout = RESTORE_DELAY_MS, type = "oneshot" })
end

hl.timer(take_snapshot, { timeout = SNAPSHOT_INTERVAL_MS, type = "repeat" })

hl.on("monitor.removed", function() schedule_restore() end)
hl.on("monitor.added", function() schedule_restore() end)
hl.on("monitor.layout_changed", function() schedule_restore() end)
