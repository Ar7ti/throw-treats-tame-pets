-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (kept the generic UI/reward sounds and the winter track; dropped
-- tower/zombie/case sounds). One key per sound, grouped by feature. SoundController builds a Sound for every
-- "rbxassetid://<digits>" entry; empty ids are skipped (SOON).
--
-- (sound pass): every id below is a free Creator Store audio from a licensed library that any
-- experience may use: Roblox's own UI pack ("Roblox_UI_*", creator Roblox), Pro Sound Effects ("... (SFX)", creator
-- ProSoundEffects) or APM Music (creator APMOfficial). Three older ids the game already shipped with stay (marked).
-- How loud each one plays, its rate limit and its pitch jitter: Config/Audio (keyed by the same names).
local sounds = {
	SFX = {
		-- UI (Common/usePressAnimation: click on press, hover on mouse-over; Shop/_Kit.Window: open / close)
		["UiClick"] = "rbxassetid://15675059323", -- Roblox_UI_Bright_Click
		["UiHover"] = "rbxassetid://15675032796", -- Roblox_UI_Small_Click
		["WindowOpen"] = "rbxassetid://15675028888", -- Roblox_UI_Whoosh_02
		["WindowClose"] = "rbxassetid://15675081158", -- Roblox_UI_Cute_Goodbye
		["ErrorSound"] = "rbxassetid://15675075163", -- Roblox_UI_Delete
		["NotEnoughMoney"] = "rbxassetid://15675062723", -- Roblox_UI_Whistle_Low
		["ToastInfo"] = "rbxassetid://15675032796", -- Roblox_UI_Small_Click (lower, see Config/Audio)

		-- Rewards / economy
		["MoneySound"] = "rbxassetid://307631257", -- coins (shipped before; SELL)
		["CoinCollect"] = "rbxassetid://127645268874265", -- CoinTransfer_01 (Roblox)
		["Purchase"] = "rbxassetid://9040476898", -- Early Bird - Hit1 (APM): shop buy
		["UpgradeBuy"] = "rbxassetid://112485797063762", -- level-up chime (shipped before): slots, dumbbells
		["LevelUp"] = "rbxassetid://1841179528", -- Groove Lab (c) (APM): training level up
		["StarDing"] = "rbxassetid://4612374393", -- sparkle ding (shipped before): success toast, snowflake
		["MaxUpgrade"] = "rbxassetid://2609981431", -- "Magic_Sprinkle" (shipped before): boost, potion
		["Achievement"] = "rbxassetid://103516326607012", -- achievement bell: daily / advent / claim

		-- Throw
		["ThrowCharge"] = "rbxassetid://15675085146", -- Roblox_UI_Indicator: the power meter opens
		["ThrowWhoosh"] = "rbxassetid://15674975792", -- Roblox_UI_Whoosh_03
		["SnowThud"] = "rbxassetid://9119310905", -- Snowball Hits Lands Semi- Deep Snow 8 (ProSoundEffects)
		["SnowThudBig"] = "rbxassetid://9125965296", -- Snow Impact Big Hits Semi- Deep Stomping 7 (ProSoundEffects)

		-- Reveal ladder (Config/Juice.ThrowSounds.Reveal; egg hatch uses the same ladder): rarer = bigger sting
		["RevealCommon"] = "rbxassetid://9116394545", -- Magic Glows Soft Clusters Of Chiming Hits 1 (ProSoundEffects)
		["RevealUncommon"] = "rbxassetid://9116395089", -- Magic Glows Soft Clusters Of Chiming Hits 4 (ProSoundEffects)
		["RevealRare"] = "rbxassetid://15675043410", -- Roblox_UI_Tonal_Stinger
		["RevealEpic"] = "rbxassetid://106345699720712", -- title slam (shipped before)
		["RevealLegendary"] = "rbxassetid://1845399641", -- Ta Dah (APM)
		["RevealMythic"] = "rbxassetid://1845411858", -- Top Prize (APM)
		["RevealSecret"] = "rbxassetid://1844584907", -- Glamour Fanfare 7 (APM)

		-- Pets, gifts, eggs
		["PetPop"] = "rbxassetid://15675055424", -- Roblox_UI_Cute_Pop: a pet comes into the hands
		["PetPlace"] = "rbxassetid://9125965296", -- the snow stomp, small and high: a pet lands on the plot
		["GiftShake"] = "rbxassetid://9113579352", -- Box Slide Cardboard Rub 2 (ProSoundEffects); no bells
		["GiftOpen"] = "rbxassetid://9117204119", -- Paper Bag Scrunching 5 (ProSoundEffects): wrapping tears
		["ReelTick"] = "rbxassetid://15675032796", -- Roblox_UI_Small_Click: a card passes the egg reel marker

		-- Training
		["DumbbellRep"] = "rbxassetid://9116768449", -- Metal Pole Impact With Wrench 9 (ProSoundEffects), soft

		-- Weather / events (Controllers/Weather)
		["EventStart"] = "rbxassetid://15675043410", -- Roblox_UI_Tonal_Stinger: a weather event begins (no bells)
		["AuroraSting"] = "rbxassetid://9116395424", -- Magic Glows Soft Clusters Of Chiming Hits 7 (ProSoundEffects)
		["ServerLuck"] = "rbxassetid://9116395085", -- Magic Glows Soft Clusters Of Chiming Hits 5 (ProSoundEffects)
		["BlizzardWind"] = "rbxassetid://9113286969", -- Barstow Wind Light Blustery Low Howl 2 (ProSoundEffects), loop
		["BreezeWind"] = "rbxassetid://9113286969", -- the same howl, quieter: the Wind event
	},

	-- Playlists (Controllers/Music): Calm plays outside weather events, Event while one runs (crossfade, Config/Audio).
	Music = {
		-- Christmas music, the best-known hits, upbeat (APM Music, free for any experience)
		Winter = {
			["Winter1"] = "rbxassetid://112264709514001", -- shipped before
			["Winter2"] = "rbxassetid://9041772825", -- Christmas Wishes (APM)
			["Winter3"] = "rbxassetid://9041771625", -- Christmas Afternoon (APM)
			["Winter4"] = "rbxassetid://9038476117", -- Last Christmas (APM)
			["Winter5"] = "rbxassetid://1839286187", -- Jingle Bells Rock (APM)
			["Winter6"] = "rbxassetid://1839286932", -- Deck The Halls Pop (APM)
			["Winter7"] = "rbxassetid://1835649208", -- Feliz Navidad (APM)
			["Winter8"] = "rbxassetid://9046750365", -- Mistletoe Magic (APM)
			["Winter9"] = "rbxassetid://9038477351", -- Reindeer Express (APM)
		},
		Event = {
			["Event1"] = "rbxassetid://1838874864", -- Jingle Bells Fantasy (APM)
			["Event2"] = "rbxassetid://1837651833", -- Jangle Bells (APM)
			["Event3"] = "rbxassetid://9041771148", -- Christmas Party (APM)
			["Event4"] = "rbxassetid://1843510925", -- Rocking Jingle Bells (APM)
			["Event5"] = "rbxassetid://1842988035", -- We Wish You A Merry Christmas (Rock) (APM)
			["Event6"] = "rbxassetid://9044548880", -- Carol Of The Bells (Electronic) (APM)
		},
	},
}

return sounds
