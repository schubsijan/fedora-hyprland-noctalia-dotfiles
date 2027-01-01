local env = {
    "XDG_CURRENT_DESKTOP,Hyprland",
    "XDG_SESSION_TYPE,wayland",
    "QT_QPA_PLATFORMTHEME,qt6ct",
    "QT_AUTO_SCREEN_SCALE_FACTOR,1",
    "QT_WAYLAND_DISABLE_WINDOWDECORATION,1",
    "ELECTRON_OZONE_PLATFORM_HINT,wayland",
    "LANG,de_DE.UTF-8"
}

local nvidia_optional = {
    "WLR_NO_HARDWARE_CURSORS,1",
    "LIBVA_DRIVER_NAME,nvidia",
    "GBM_BACKEND,nvidia-drm",
    "__GLX_VENDOR_LIBRARY_NAME,nvidia",
    "NVD_BACKEND,direct",
}

local exec_once = {
    "sleep 1 && /usr/libexec/xfce-polkit",
    "gnome-keyring-daemon --start --components=secrets",
    "systemctl --user start --ignore-dependencies xdg-desktop-portal-hyprland.service xdg-desktop-portal.service",
    "noctalia",
    "wl-clip-persist --clipboard regular",
    "sh -c 'sleep 3 && easyeffects --gapplication-service'",
}

local nvidia_exec_once_optional = {
    "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP",
    "systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP",
}

-- NVIDIA-Variablen nur setzen, wenn der proprietäre Treiber läuft und keine zweite GPU da ist.
-- Bei Hybrid-Laptops (Intel/AMD + NVIDIA) zeichnet die integrierte GPU, dort würden sie stören.
local function nvidia_only()
    local driver = io.open("/proc/driver/nvidia/version")
    if not driver then
        return false
    end
    driver:close()
    for i = 0, 9 do
        local file = io.open(("/sys/class/drm/card%d/device/vendor"):format(i))
        if file then
            local vendor = file:read("l")
            file:close()
            if vendor ~= "0x10de" then
                return false
            end
        end
    end
    return true
end
local enable_nvidia_optional = nvidia_only()

for _, item in ipairs(env) do
    local key, value = item:match("^([^,]+),(.+)$")
    if key and value then
        hl.env(key, value)
    end
end

-- ~/.local/bin in den PATH: greetd startet Hyprland nur mit /usr/local/bin:/usr/bin, fish ergänzt
-- es erst in der Shell. Ohne das finden exec_cmd-Binds und Launcher z.B. zotero oder pkg-* nicht.
-- Prüfung verhindert doppelte Einträge bei `hyprctl reload`.
local local_bin = os.getenv("HOME") .. "/.local/bin"
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
if not (":" .. path .. ":"):find(":" .. local_bin .. ":", 1, true) then
    hl.env("PATH", local_bin .. ":" .. path)
end

if enable_nvidia_optional then
    for _, item in ipairs(nvidia_optional) do
        local key, value = item:match("^([^,]+),(.+)$")
        if key and value then
            hl.env(key, value)
        end
    end
end

hl.on("hyprland.start", function()
    for _, cmd in ipairs(exec_once) do
        hl.exec_cmd(cmd)
    end

    if enable_nvidia_optional then
        for _, cmd in ipairs(nvidia_exec_once_optional) do
            hl.exec_cmd(cmd)
        end
    end

    -- Run one final reload after startup commands have had time to initialize.
    hl.exec_cmd([[bash -lc 'sleep 2; hyprctl reload']])
end)

return true
