-- Status bar (bottom-left): show the recursive size for hovered folders.
-- Folder sizes are only known after yazi has calculated them (e.g. via `,z`);
-- until then it falls back to the directory entry size.
function Status:length()
	local h = self._current.hovered
	local len = 0
	if h then
		len = (h.size and h:size()) or (h.cha and h.cha.len) or (h.stat and h.stat.len) or 0
	end
	local style = self:style()
	return ui.Line {
		ui.Span(" " .. ya.readable_size(len) .. " "):style(style.alt),
		ui.Span(th.status.sep_left.close):fg(style.alt:bg()),
	}
end
