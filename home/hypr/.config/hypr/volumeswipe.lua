-- Touchpad: 3 Finger hoch/runter = lauter/leiser, folgt fortlaufend der Fingerbewegung
local VOLUME_SWIPE_PX = 20 -- Fingerweg pro Schritt (kleiner = empfindlicher)
local VOLUME_SWIPE_STEP = 2 -- Prozent pro Schritt
local volumeSwipe = 0
hl.gesture({
	fingers = 3,
	direction = "vertical",
	action = {
		start = function()
			volumeSwipe = 0
		end,
		update = function(e)
			volumeSwipe = volumeSwipe - e.delta.y -- nach oben ist delta.y negativ
			local steps = math.floor(math.abs(volumeSwipe) / VOLUME_SWIPE_PX)
			if steps == 0 then
				return
			end
			local up = volumeSwipe > 0
			volumeSwipe = volumeSwipe - (up and steps or -steps) * VOLUME_SWIPE_PX
			hl.dispatch(hl.dsp.exec_cmd(("noctalia msg %s %d%%"):format(up and "volume-up" or "volume-down",
				steps * VOLUME_SWIPE_STEP)))
		end,
	},
})
