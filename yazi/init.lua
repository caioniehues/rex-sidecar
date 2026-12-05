pcall(function()
	require("git"):setup { order = 1500 }
end)

pcall(function()
	require("no-status"):setup()
end)

-- A flat bar on the hovered row. The default rounded caps take their colour
-- from the terminal background that yazi asks for, and Little Arms draws them
-- as white half-circles.
function Entity:padding() return " " end
function Linemode:padding() return " " end

-- Mouse in the file list. A click opens on release, so that a press can start
-- a drag. A drag that ends on or past the right edge, where the agent pane is,
-- sends the file to the agent as the @ key does.
local press

function Entity:click(event, up)
	if not (event.is_left or event.is_right) then
		return
	end
	ya.emit("reveal", { self._file.url })
	press = { dir = self._file.cha.is_dir, x = event.x, y = event.y, moved = false }
end

local root_drag = Root.drag
function Root:drag(event)
	if not press then
		return root_drag(self, event)
	end
	press.moved = press.moved or event.x ~= press.x or event.y ~= press.y
end

local root_click = Root.click
function Root:click(event, up)
	local p = press
	press = nil
	if up and p then
		if not p.moved then
			ya.emit(p.dir and "enter" or "open", {})
		elseif event.x >= self._area.w - 1 then
			ya.emit("shell", { '"$REX_SIDECAR_SEND" %s', orphan = true })
		end
	end
	return root_click(self, event, up)
end

function Header:cwd()
	local max = self._area.w - self._right_width - 2
	if max <= 0 then
		return ""
	end
	local s = ya.readable_path(tostring(self._current.cwd))
	return ui.Span("‹ " .. ui.truncate(s, { max = max, rtl = true })):style(th.mgr.cwd)
end

function Header:click(event, up)
	if up or not event.is_left then
		return
	end
	ya.emit("leave", {})
end
