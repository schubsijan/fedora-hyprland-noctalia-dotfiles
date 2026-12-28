-- Fensterabstände (Gaps) nur für den aktiven Workspace ein-/ausschalten
local mainMod = "SUPER"

-- Workspaces ohne Gaps (wird beim Reload zurückgesetzt, genau wie die Workspace-Regeln)
local gapless = {}

hl.bind(("%s + BackSpace"):format(mainMod), function()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then
        return
    end

    local off = not gapless[ws.id]
    gapless[ws.id] = off

    -- Beim Einschalten die globalen Werte aus themes/theme.lua wiederherstellen
    hl.workspace_rule({
        workspace = tostring(ws.id),
        gaps_in = off and 0 or hl.get_config("general.gaps_in"),
        gaps_out = off and 0 or hl.get_config("general.gaps_out"),
    })
end, { description = "Toggle workspace gaps" })

return true
