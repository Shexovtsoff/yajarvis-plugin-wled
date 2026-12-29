-- YaJarvis WLED & Music Sync plugin (Lua 5.4, API 1, min_core 0.11.3)
-- Controls WLED strips via HTTP JSON API and streams real-time sound-reactive
-- frames over UDP DRGB/DNRGB using jarvis.music.spectrum().

local CHAR = {}
for i = 0, 255 do
  CHAR[i] = string.char(i)
end

-- Gamma 2.2 LUT for smoother low-brightness transitions on addressable LEDs
local GAMMA = {}
for i = 0, 255 do
  GAMMA[i] = math.floor(((i / 255) ^ 2.2) * 255 + 0.5)
end

local MODE_ORDER = {
  "eq_center",
  "eq_bars",
  "bass_pulse",
  "wave",
  "vu_meter",
  "sparkle_beat",
  "strobe_beat",
  "aurora_sound",
  "cover_flow",
  "ring_mirror",
}

local MODE_LABELS = {
  eq_center    = "эквалайзер от центра",
  eq_bars      = "спектр по всей длине",
  bass_pulse   = "пульс баса",
  wave         = "бегущая волна",
  vu_meter     = "VU-метр",
  sparkle_beat = "искры на бит",
  strobe_beat  = "стробоскоп",
  aurora_sound = "северное сияние",
  cover_flow   = "перелив обложки",
  ring_mirror  = "зеркало кольца",
}

local PALETTE_ORDER = {
  "cover",
  "rainbow",
  "cyber",
  "fire",
  "ocean",
  "aurora",
  "sunset",
  "custom",
}

local PALETTE_LABELS = {
  cover   = "цвета обложки",
  rainbow = "радуга",
  cyber   = "киберпанк",
  fire    = "огонь",
  ocean   = "океан",
  aurora  = "аврора",
  sunset  = "закат",
  custom  = "свои цвета",
}

-- Color dictionary (Russian normalized stems/words -> RGB)
local COLORS = {
  { keys = { "красн", "red", "алый" }, rgb = { 255, 0, 0 } },
  { keys = { "коралл", "coral" }, rgb = { 255, 95, 70 } },
  { keys = { "оранжев", "orange", "апельсин" }, rgb = { 255, 110, 0 } },
  { keys = { "янтар", "amber" }, rgb = { 255, 140, 15 } },
  { keys = { "золот", "gold" }, rgb = { 255, 185, 20 } },
  { keys = { "желт", "жёлт", "yellow", "лимон" }, rgb = { 255, 230, 0 } },
  { keys = { "лайм", "lime", "салат" }, rgb = { 120, 255, 0 } },
  { keys = { "зелен", "зелён", "green" }, rgb = { 0, 255, 40 } },
  { keys = { "мятн", "mint", "изумруд" }, rgb = { 0, 255, 150 } },
  { keys = { "бирюз", "циан", "cyan", "аква", "aqua", "teal" }, rgb = { 0, 235, 255 } },
  { keys = { "голуб", "небес", "sky" }, rgb = { 40, 175, 255 } },
  { keys = { "синий", "синюю", "синего", "синим", "синя", "сине", "blue" }, rgb = { 0, 70, 255 } },
  { keys = { "индиго", "indigo" }, rgb = { 75, 0, 255 } },
  { keys = { "фиолет", "лавандов", "violet", "purple", "сирен" }, rgb = { 160, 25, 255 } },
  { keys = { "пурпур", "маджент", "magenta" }, rgb = { 255, 0, 190 } },
  { keys = { "розов", "pink", "малинов" }, rgb = { 255, 45, 130 } },
  { keys = { "тепл бел", "тёпл бел", "теплый свет", "тёплый свет", "уютн", "warm white", "warm" }, rgb = { 255, 180, 105 } },
  { keys = { "холодн бел", "холодный свет", "дневн", "cool white", "cold white" }, rgb = { 210, 235, 255 } },
  { keys = { "бел", "white" }, rgb = { 255, 245, 230 } },
  { keys = { "закат", "sunset" }, rgb = { 255, 70, 25 } },
}

-- Russian aliases -> WLED effect name (case-insensitive substring match)
local EFFECT_ALIASES = {
  { keys = { "сплошн", "обычн", "ровн", "статич", "solid" }, match = "solid" },
  { keys = { "миган", "мигающ", "blink" }, match = "blink" },
  { keys = { "дыхан", "дышит", "breathe" }, match = "breathe" },
  { keys = { "радуг", "радуж", "rainbow" }, match = "rainbow" },
  { keys = { "перелив", "colorloop" }, match = "colorloop" },
  { keys = { "затухан", "fade" }, match = "fade" },
  { keys = { "театр", "theater" }, match = "theater" },
  { keys = { "бегущ", "running" }, match = "running" },
  { keys = { "мерцан", "звезд", "звёзд", "twinkle" }, match = "twinklefox" },
  { keys = { "искр", "блеск", "sparkle" }, match = "sparkle" },
  { keys = { "стробоскоп", "strobe" }, match = "strobe" },
  { keys = { "погон", "chase" }, match = "chase rainbow" },
  { keys = { "сияни", "аврор", "северн", "aurora" }, match = "aurora" },
  { keys = { "фейерверк", "салют", "firework" }, match = "fireworks" },
  { keys = { "дожд", "rain" }, match = "rain" },
  { keys = { "огон", "костер", "костёр", "камин", "плам", "fire" }, match = "fire 2012" },
  { keys = { "свеч", "candle" }, match = "candle" },
  { keys = { "молни", "гроз", "lightning" }, match = "lightning" },
  { keys = { "метеор", "комет", "meteor" }, match = "meteor smooth" },
  { keys = { "волн", "ocean", "colorwaves" }, match = "colorwaves" },
  { keys = { "ряб", "ripple" }, match = "ripple" },
  { keys = { "озер", "lake" }, match = "lake" },
  { keys = { "плазм", "plasma" }, match = "plasma" },
  { keys = { "лава", "lava" }, match = "lava" },
  { keys = { "сердц", "пульс", "heartbeat" }, match = "heartbeat" },
  { keys = { "океан", "тихоокеан", "pacifica" }, match = "pacifica" },
  { keys = { "рассвет", "sunrise" }, match = "sunrise" },
  { keys = { "поток", "flow" }, match = "flow" },
  { keys = { "глиттер", "glitter" }, match = "glitter" },
  { keys = { "пятна", "blobs" }, match = "blobs" },
  { keys = { "днк", "спирал", "dna" }, match = "dna spiral" },
  { keys = { "черн дыр", "чёрн дыр", "black hole" }, match = "black hole" },
  { keys = { "сканер", "scanner" }, match = "scanner" },
  { keys = { "маяк", "lighthouse" }, match = "lighthouse" },
  { keys = { "мячик", "шарик", "bouncing" }, match = "bouncing balls" },
  { keys = { "попкорн", "popcorn" }, match = "popcorn" },
  { keys = { "телевизор", "тв", "tv simulator" }, match = "tv simulator" },
  { keys = { "градиент", "gradient" }, match = "gradient" },
  { keys = { "конфетти", "party", "праздник" }, match = "confetti" },
  { keys = { "динамич", "dynamic" }, match = "dynamic smooth" },
  { keys = { "полиц", "сирен", "police" }, match = "scanner dual" },
  { keys = { "рыб", "аквариум", "spaceships" }, match = "spaceships" },
  { keys = { "пчел", "пчёл", "bees" }, match = "crazy bees" },
  { keys = { "тетрис", "tetrix" }, match = "tetrix" },
}

local PALETTE_ALIASES = {
  { keys = { "вечерин", "party" }, match = "party" },
  { keys = { "облак", "cloud" }, match = "cloud" },
  { keys = { "лав", "lava" }, match = "lava" },
  { keys = { "океан", "ocean" }, match = "ocean" },
  { keys = { "лес", "forest" }, match = "forest" },
  { keys = { "радуг", "радуж", "rainbow" }, match = "rainbow" },
  { keys = { "закат", "sunset" }, match = "sunset" },
  { keys = { "огон", "fire" }, match = "fire" },
  { keys = { "лед", "лёд", "icefire" }, match = "icefire" },
  { keys = { "сакур", "sakura" }, match = "sakura" },
  { keys = { "аврор", "сиян", "aurora" }, match = "aurora" },
  { keys = { "пастел", "pastel" }, match = "pastel" },
  { keys = { "пляж", "beach" }, match = "beach" },
  { keys = { "осень", "autumn" }, match = "autumn" },
  { keys = { "конфет", "candy" }, match = "candy" },
  { keys = { "бирюз", "cyane" }, match = "cyane" },
  { keys = { "розов", "pink" }, match = "light pink" },
  { keys = { "маджент", "magenta" }, match = "magenta" },
  { keys = { "оранжев", "orangery" }, match = "orangery" },
  { keys = { "винтаж", "vintage" }, match = "vintage" },
  { keys = { "стандарт", "default", "обычн" }, match = "default" },
}

-- Runtime state
local state = {
  music_timer = nil,
  watch_timer = nil,
  retry_timer = nil,
  music_active = false,
  auto_started = false,
  last_beat_count = -1,
  beat_flash = 0.0,
  hat_flash = 0.0,
  smooth_bands = {},
  peak_bands = {},
  smooth_level = 0.0,
  smooth_bass = 0.0,
  smooth_hats = 0.0,
  peak_level = 0.0,
  wave_r = {},
  wave_g = {},
  wave_b = {},
  sparkles = {},
  phase = 0.0,
  frame_count = 0,
  last_udp_err = nil,
  last_spectrum_avail = nil,
  last_status_ts = 0,
  last_mode_override = nil,
  last_palette_override = nil,
  last_sens_override = nil,
  -- Cached device info
  targets = {},     -- array of { name, host, http_port, udp_port, led_count, segments }
  active_seg_id = nil, -- optional segment id when targeting one WLED segment
  effects = {},     -- array of { id (0-based), name, norm }
  palettes = {},    -- array of { id (0-based), name, norm }
  presets = {},     -- array of numeric preset ids
  wled_info = nil,
  wled_state = nil,
  online_ok = false,
  last_sync_err = nil,
  -- 16x16 matrix state
  matrix_timer = nil,
  matrix_active = false,
  matrix_t0 = 0,
  matrix_dialog = nil,      -- "listening" | "thinking" | "speaking" | nil
  matrix_mood = nil,        -- mood id string or nil
  matrix_mood_until = 0,    -- ms timestamp
  matrix_lamp = nil,        -- "night" | "lava" | "candle" | nil
  matrix_demo_until = 0,    -- ms timestamp
  matrix_lamp_test_idx = 0,
  matrix_custom_anims = {}, -- trigger_id -> parsed animation
  matrix_custom_by_name = {}, -- norm(name) -> parsed animation
  matrix_custom_list = {},    -- ordered array of parsed custom animations
  matrix_custom_idx = 0,
  matrix_custom_active = nil, -- currently playing standalone animation
  matrix_custom_until = 0,    -- ms timestamp (0 = until stopped)
  matrix_anim_errors = 0,
  matrix_anim_started_at = 0,
  matrix_last_key = "",
}

for i = 1, 12 do
  state.smooth_bands[i] = 0.0
  state.peak_bands[i] = 0.0
end

local function clamp(x, lo, hi)
  if x < lo then return lo end
  if x > hi then return hi end
  return x
end

local function trim(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parse_hex_rgb(hex)
  if type(hex) ~= "string" then return 0, 229, 255 end
  local h = hex:gsub("#", ""):gsub("%s+", "")
  if #h == 3 then
    h = h:sub(1, 1):rep(2) .. h:sub(2, 2):rep(2) .. h:sub(3, 3):rep(2)
  end
  if #h ~= 6 then return 0, 229, 255 end
  local r = tonumber(h:sub(1, 2), 16)
  local g = tonumber(h:sub(3, 4), 16)
  local b = tonumber(h:sub(5, 6), 16)
  if not r or not g or not b then return 0, 229, 255 end
  return r, g, b
end

local function hsv_to_rgb(h, s, v)
  h = (h % 1.0) * 6.0
  local i = math.floor(h)
  local f = h - i
  local p = v * (1 - s)
  local q = v * (1 - f * s)
  local t = v * (1 - (1 - f) * s)
  i = i % 6
  if i == 0 then return v * 255, t * 255, p * 255
  elseif i == 1 then return q * 255, v * 255, p * 255
  elseif i == 2 then return p * 255, v * 255, t * 255
  elseif i == 3 then return p * 255, q * 255, v * 255
  elseif i == 4 then return t * 255, p * 255, v * 255
  else return v * 255, p * 255, q * 255 end
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

local function lerp_rgb(c1, c2, t)
  t = clamp(t, 0, 1)
  return lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t), lerp(c1[3], c2[3], t)
end

local function cfg(key, default)
  local s = jarvis.settings or {}
  local v = s[key]
  if v == nil or v == "" then return default end
  return v
end

local function cfg_num(key, default, lo, hi)
  local v = tonumber(cfg(key, default))
  if not v then v = default end
  if lo and v < lo then v = lo end
  if hi and v > hi then v = hi end
  return v
end

local function cfg_bool(key, default)
  local s = jarvis.settings or {}
  local v = s[key]
  if v == nil then return default end
  if type(v) == "boolean" then return v end
  if type(v) == "string" then return v == "true" or v == "1" end
  if type(v) == "number" then return v ~= 0 end
  return default
end

local MODE_MAP = {
  ["эквалайзер от центра"] = "eq_center",
  ["спектр по всей длине"] = "eq_bars",
  ["пульс баса и бочки"] = "bass_pulse",
  ["бегущая волна"] = "wave",
  ["vu-метр с пиком"] = "vu_meter",
  ["искры на бит"] = "sparkle_beat",
  ["клубный стробоскоп"] = "strobe_beat",
  ["северное сияние"] = "aurora_sound",
  ["перелив цветов обложки"] = "cover_flow",
  ["зеркало кольца станции"] = "ring_mirror",
}

local PALETTE_MAP = {
  ["цвета обложки трека"] = "cover",
  ["радуга"] = "rainbow",
  ["киберпанк"] = "cyber",
  ["огонь"] = "fire",
  ["океан"] = "ocean",
  ["аврора"] = "aurora",
  ["закат"] = "sunset",
  ["свои цвета"] = "custom",
}

local function normalize_mode(val)
  local s = tostring(val or "")
  if MODE_LABELS[s] then return s end
  local low = jarvis.norm(s)
  if MODE_MAP[low] then return MODE_MAP[low] end
  -- Fallback lowercase match for exact Russian labels with dashes
  for k, v in pairs(MODE_MAP) do
    if jarvis.norm(k) == low then return v end
  end
  return "eq_center"
end

local function normalize_palette(val)
  local s = tostring(val or "")
  if PALETTE_LABELS[s] then return s end
  local low = jarvis.norm(s)
  if PALETTE_MAP[low] then return PALETTE_MAP[low] end
  return "cover"
end

local function current_mode()
  return state.last_mode_override or normalize_mode(cfg("music_mode", "eq_center"))
end

local function current_palette()
  return state.last_palette_override or normalize_palette(cfg("music_palette", "cover"))
end

local function current_sensitivity()
  if state.last_sens_override then
    return clamp(state.last_sens_override, 0.25, 2.5)
  end
  return cfg_num("music_sensitivity", 120, 25, 250) / 100.0
end

-- Sanitize host string (strip http://, trailing slash, whitespace, optional :port)
local function clean_host(h)
  if type(h) ~= "string" then return "", nil end
  h = trim(h)
  h = h:gsub("^https?://", "")
  h = h:gsub("/.*$", "")
  local host_only, port_str = h:match("^([^:]+):(%d+)$")
  if host_only and port_str then
    return host_only, tonumber(port_str)
  end
  return h, nil
end

local function target_key(t)
  return tostring(t.host) .. ":" .. tostring(t.http_port or 80)
end

local function is_enabled_flag(v)
  if v == nil then return true end
  if type(v) == "boolean" then return v end
  if type(v) == "string" then return v ~= "false" and v ~= "0" end
  if type(v) == "number" then return v ~= 0 end
  return true
end

local function build_targets()
  local list = {}
  local strips = cfg("strips", nil)
  if type(strips) == "table" then
    for i = 1, #strips do
      local row = strips[i]
      if type(row) == "table" and is_enabled_flag(row.enabled) then
        local eh, eh_port = clean_host(row.host)
        if eh ~= "" then
          local ep = math.floor(tonumber(row.http_port) or eh_port or 80)
          if eh_port and (row.http_port == nil or tonumber(row.http_port) == 80) then
            ep = math.floor(eh_port)
          end
          local eup = math.floor(tonumber(row.udp_port) or 0)
          local elc = math.floor(tonumber(row.led_count) or 0)
          list[#list + 1] = {
            name = trim(tostring(row.name or ("Лента " .. i))),
            host = eh,
            http_port = clamp(ep, 1, 65535),
            cfg_udp_port = clamp(eup, 0, 65535),
            cfg_led_count = clamp(elc, 0, 1500),
            udp_port = clamp(eup, 0, 65535),
            led_count = clamp(elc, 0, 1500),
          }
        end
      end
    end
  end
  -- Backward compatibility if migrating from legacy host / extra_hosts settings
  if #list == 0 then
    local main_host, main_url_port = clean_host(cfg("host", ""))
    if main_host ~= "" then
      local hp = math.floor(cfg_num("http_port", main_url_port or 80, 1, 65535))
      if main_url_port and (cfg("http_port", nil) == nil or tonumber(cfg("http_port", 80)) == 80) then
        hp = clamp(math.floor(main_url_port), 1, 65535)
      end
      list[#list + 1] = {
        name = "Основная",
        host = main_host,
        http_port = hp,
        cfg_udp_port = math.floor(cfg_num("udp_port", 0, 0, 65535)),
        cfg_led_count = math.floor(cfg_num("led_count", 0, 0, 1500)),
        udp_port = math.floor(cfg_num("udp_port", 0, 0, 65535)),
        led_count = math.floor(cfg_num("led_count", 0, 0, 1500)),
      }
    end
    local extras = cfg("extra_hosts", nil)
    if type(extras) == "table" then
      for i = 1, #extras do
        local row = extras[i]
        if type(row) == "table" and is_enabled_flag(row.enabled) then
          local eh, eh_port = clean_host(row.host)
          if eh ~= "" then
            local ep = math.floor(tonumber(row.http_port) or eh_port or 80)
            local eup = math.floor(tonumber(row.udp_port) or 0)
            local elc = math.floor(tonumber(row.led_count) or 0)
            list[#list + 1] = {
              name = trim(tostring(row.name or ("Лента " .. i))),
              host = eh,
              http_port = clamp(ep, 1, 65535),
              cfg_udp_port = clamp(eup, 0, 65535),
              cfg_led_count = clamp(elc, 0, 1500),
              udp_port = clamp(eup, 0, 65535),
              led_count = clamp(elc, 0, 1500),
            }
          end
        end
      end
    end
  end
  -- Apply defaults when auto-detect hasn't run yet
  for i = 1, #list do
    local t = list[i]
    if t.udp_port <= 0 then t.udp_port = 21324 end
    if t.led_count <= 0 then t.led_count = 60 end
  end
  state.targets = list
  return list
end

local function base_url(target)
  local port = target.http_port or 80
  if port == 80 then
    return "http://" .. target.host
  end
  return "http://" .. target.host .. ":" .. tostring(port)
end

local function http_json(url, method, body, timeout_ms)
  local ok, res
  if (method == nil or method == "GET") and body == nil then
    ok, res = pcall(jarvis.fetch, url, { timeout_ms = timeout_ms or 4000 })
  else
    local opts = {
      method = method or "POST",
      timeout_ms = timeout_ms or 4000,
    }
    if body ~= nil then
      opts.headers = { ["Content-Type"] = "application/json" }
      opts.body = body
    end
    ok, res = pcall(jarvis.fetch, url, opts)
  end
  if not ok then
    local msg = tostring(res or "ошибка fetch")
    msg = msg:gsub("%s*stack traceback:.*", "")
    return nil, msg
  end
  if type(res) ~= "table" then
    return nil, "пустой ответ fetch"
  end
  local status = tonumber(res.status)
  local is_ok = (res.ok == true) or (status ~= nil and status >= 200 and status < 300)
  if not is_ok then
    return nil, "HTTP " .. tostring(res.status or "?")
  end
  if not res.body or res.body == "" then
    return {}, nil
  end
  local pok, data = pcall(jarvis.json.decode, res.body)
  if not pok then
    return nil, "ошибка JSON: " .. tostring(data)
  end
  return data, nil
end

local function update_status(custom)
  if custom then
    jarvis.status(custom)
    return
  end
  if #state.targets == 0 then
    jarvis.status("Добавьте ленту WLED в списке выше")
    return
  end
  local t = state.targets[1]
  local parts = {}
  if #state.targets > 1 then
    parts[#parts + 1] = tostring(#state.targets) .. " ленты (" .. t.host .. ")"
  else
    parts[#parts + 1] = t.host
  end
  if state.online_ok then
    local lc = t.led_count or 0
    if lc > 0 then
      parts[#parts + 1] = tostring(lc) .. " LED"
    end
    if state.wled_state then
      if state.wled_state.on then
        local pct = math.floor((tonumber(state.wled_state.bri) or 0) * 100 / 255 + 0.5)
        parts[#parts + 1] = "вкл " .. tostring(pct) .. "%"
      else
        parts[#parts + 1] = "выкл"
      end
    end
  elseif state.last_sync_err then
    parts[#parts + 1] = "оффлайн (" .. state.last_sync_err .. ")"
  end
  if state.music_active then
    local mlabel = MODE_LABELS[current_mode()] or current_mode()
    if state.last_spectrum_avail == false then
      parts[#parts + 1] = "светомузыка: " .. mlabel .. " (без FFT на этой модели)"
    else
      parts[#parts + 1] = "светомузыка: " .. mlabel
    end
  elseif state.last_udp_err then
    parts[#parts + 1] = "UDP: " .. tostring(state.last_udp_err)
  end
  jarvis.status(table.concat(parts, " • "))
end

local function save_cache()
  pcall(function()
    local strips_meta = {}
    for i = 1, #state.targets do
      local t = state.targets[i]
      strips_meta[target_key(t)] = {
        led_count = t.led_count,
        udp_port = t.udp_port,
      }
    end
    jarvis.store.set("wled_meta", {
      strips = strips_meta,
      led_count = state.targets[1] and state.targets[1].led_count or nil,
      udp_port = state.targets[1] and state.targets[1].udp_port or nil,
      mode_override = state.last_mode_override,
      palette_override = state.last_palette_override,
      sens_override = state.last_sens_override,
    })
  end)
end

local function load_cache()
  local ok, data = pcall(jarvis.store.get, "wled_meta")
  if ok and type(data) == "table" then
    local sm = type(data.strips) == "table" and data.strips or nil
    for i = 1, #state.targets do
      local t = state.targets[i]
      local entry = sm and sm[target_key(t)] or nil
      if type(entry) == "table" then
        if t.cfg_led_count == 0 and tonumber(entry.led_count) and tonumber(entry.led_count) > 0 then
          t.led_count = math.floor(tonumber(entry.led_count))
        end
        if t.cfg_udp_port == 0 and tonumber(entry.udp_port) and tonumber(entry.udp_port) > 0 then
          t.udp_port = math.floor(tonumber(entry.udp_port))
        end
      elseif i == 1 then
        if t.cfg_led_count == 0 and tonumber(data.led_count) and tonumber(data.led_count) > 0 then
          t.led_count = math.floor(tonumber(data.led_count))
        end
        if t.cfg_udp_port == 0 and tonumber(data.udp_port) and tonumber(data.udp_port) > 0 then
          t.udp_port = math.floor(tonumber(data.udp_port))
        end
      end
    end
    if type(data.mode_override) == "string" and MODE_LABELS[data.mode_override] then
      state.last_mode_override = data.mode_override
    end
    if type(data.palette_override) == "string" and PALETTE_LABELS[data.palette_override] then
      state.last_palette_override = data.palette_override
    end
    if tonumber(data.sens_override) then
      state.last_sens_override = clamp(tonumber(data.sens_override), 0.25, 2.5)
    end
  end
end

local function parse_segments(seg_arr)
  local out = {}
  if type(seg_arr) ~= "table" then return out end
  for i = 1, #seg_arr do
    local s = seg_arr[i]
    if type(s) == "table" and tonumber(s.id) ~= nil then
      local start_i = tonumber(s.start) or 0
      local stop_i = tonumber(s.stop) or 0
      local len = tonumber(s.len) or math.max(0, stop_i - start_i)
      if len > 0 or stop_i > start_i or i == 1 then
        out[#out + 1] = {
          id = math.floor(tonumber(s.id)),
          name = trim(tostring(s.n or "")),
          on = s.on == true,
          bri = tonumber(s.bri) or 255,
          start = start_i,
          stop = stop_i,
          len = len,
          fx = tonumber(s.fx) or 0,
          cct = tonumber(s.cct),
        }
      end
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

local function sync_wled_info()
  if #state.targets == 0 then
    state.online_ok = false
    update_status()
    return false, "не задан IP WLED"
  end
  local any_ok = false
  local last_err = nil
  local main_all = nil
  for i = 1, #state.targets do
    local t = state.targets[i]
    local url = (i == 1) and (base_url(t) .. "/json") or (base_url(t) .. "/json/info")
    local resp, err = http_json(url, "GET", nil, 3500)
    if resp then
      any_ok = true
      local info = (i == 1 and type(resp.info) == "table") and resp.info or resp
      if t.cfg_led_count == 0 and info.leds and tonumber(info.leds.count) then
        t.led_count = clamp(math.floor(tonumber(info.leds.count)), 1, 1500)
      end
      if t.cfg_udp_port == 0 and tonumber(info.udpport) and tonumber(info.udpport) > 0 then
        t.udp_port = clamp(math.floor(tonumber(info.udpport)), 1, 65535)
      end
      if i == 1 then
        state.wled_info = info
        main_all = resp
        if type(resp.state) == "table" then
          t.segments = parse_segments(resp.state.seg)
        end
      else
        local st_resp = http_json(base_url(t) .. "/json/state", "GET", nil, 2500)
        if type(st_resp) == "table" then
          t.segments = parse_segments(st_resp.seg)
        end
      end
    else
      last_err = err
    end
  end

  if any_ok then
    local t = state.targets[1]
    if type(main_all) == "table" then
      if type(main_all.state) == "table" then state.wled_state = main_all.state end
      if type(main_all.effects) == "table" and #main_all.effects > 0 then
        local parsed = {}
        for i = 1, #main_all.effects do
          local name = tostring(main_all.effects[i] or "")
          if name ~= "" and name ~= "RSVD" and name ~= "-" then
            parsed[#parsed + 1] = {
              id = i - 1,
              name = name,
              norm = jarvis.norm(name),
            }
          end
        end
        state.effects = parsed
      end
      if type(main_all.palettes) == "table" and #main_all.palettes > 0 then
        local parsed = {}
        for i = 1, #main_all.palettes do
          local name = tostring(main_all.palettes[i] or "")
          if name ~= "" then
            parsed[#parsed + 1] = {
              id = i - 1,
              name = name,
              norm = jarvis.norm(name),
            }
          end
        end
        state.palettes = parsed
      end
    end

    local ps = http_json(base_url(t) .. "/presets.json", "GET", nil, 2500)
    if type(ps) == "table" then
      local ids = {}
      for k, v in pairs(ps) do
        local id = tonumber(k)
        if id and id > 0 and type(v) == "table" and next(v) ~= nil then
          ids[#ids + 1] = id
        end
      end
      table.sort(ids)
      state.presets = ids
    end

    state.online_ok = true
    state.last_sync_err = nil
    if state.retry_timer then
      pcall(jarvis.timers.cancel, state.retry_timer)
      state.retry_timer = nil
    end
    save_cache()
  else
    state.online_ok = false
    state.last_sync_err = last_err or "оффлайн"
  end
  update_status()
  return any_ok, last_err
end

-- Send a raw JSON payload to active targets (single matched strip or all configured WLED strips)
local function post_state_all(json_body)
  local targets = state.active_targets or state.targets
  if #targets == 0 then
    return false, "Ленты WLED не настроены"
  end
  local ok_count = 0
  local last_err = nil
  for i = 1, #targets do
    local t = targets[i]
    local res, err = http_json(base_url(t) .. "/json/state", "POST", json_body, 2500)
    if res then
      ok_count = ok_count + 1
      if t == state.targets[1] and type(res) == "table" then
        -- Update cached state if WLED returned verbose state
        if type(res.state) == "table" then
          state.wled_state = res.state
        end
      end
    else
      last_err = err
    end
  end
  if ok_count > 0 then
    state.online_ok = true
    state.last_sync_err = nil
    return true, nil
  end
  state.online_ok = false
  state.last_sync_err = last_err or "оффлайн"
  update_status()
  return false, last_err or "нет связи с WLED"
end

local function find_target_by_name(query)
  local q = jarvis.norm(tostring(query or ""))
  if q == "" then return nil end
  for i = 1, #state.targets do
    local t = state.targets[i]
    if jarvis.norm(t.name or "") == q then return t end
  end
  for i = 1, #state.targets do
    local t = state.targets[i]
    local nm = jarvis.norm(t.name or "")
    if #nm >= 2 and (q:find(nm, 1, true) or nm:find(q, 1, true)) then return t end
  end
  return nil
end

local function find_target_in_text(norm_text)
  if #state.targets <= 1 then return nil end
  for i = 1, #state.targets do
    local t = state.targets[i]
    local nm = jarvis.norm(t.name or "")
    if #nm >= 2 and nm ~= "лента" and nm ~= "wled" and nm ~= "подсветка" and nm ~= "гирлянда" then
      if norm_text:find(nm, 1, true) then
        return t
      end
      -- UTF-8 safe stem match for simple Russian inflections (e.g. "телевизора" -> "телевизор")
      local ulen = utf8.len(nm)
      if ulen and ulen >= 5 then
        local stem = nm:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        if stem ~= "" and norm_text:find(stem, 1, true) then
          return t
        end
      end
    end
  end
  return nil
end

local function find_segment(target, query)
  local segs = target and target.segments or nil
  if type(segs) ~= "table" or #segs == 0 then
    if target then
      sync_wled_info()
      segs = target.segments
    end
  end
  if query == nil then return nil end
  local qnum = tonumber(query)
  if qnum ~= nil then
    local qid = math.floor(qnum)
    if type(segs) == "table" then
      for i = 1, #segs do
        if segs[i].id == qid then return segs[i] end
      end
    end
    if qid >= 0 and qid <= 31 then
      return { id = qid, name = "" }
    end
    return nil
  end
  local q = jarvis.norm(tostring(query or ""))
  if q == "" then return nil end
  local num_in = q:match("^сегмент%s*(%d+)$") or q:match("^seg%s*(%d+)$") or q:match("^канал%s*(%d+)$")
  if num_in then
    return find_segment(target, tonumber(num_in))
  end
  if type(segs) == "table" then
    for i = 1, #segs do
      local sn = jarvis.norm(segs[i].name or "")
      if sn ~= "" and sn == q then return segs[i] end
    end
    for i = 1, #segs do
      local sn = jarvis.norm(segs[i].name or "")
      if #sn >= 2 and (q:find(sn, 1, true) or sn:find(q, 1, true)) then return segs[i] end
    end
  end
  return nil
end

local function find_segment_in_text(target, norm_text)
  local num = norm_text:match("сегмент[ауе]?%s+(%d+)") or norm_text:match("канал[ауе]?%s+(%d+)")
  if num then
    local id = tonumber(num)
    if id and id >= 0 and id <= 31 then
      local found = target and find_segment(target, id)
      return found or { id = math.floor(id), name = "" }
    end
  end
  local segs = target and target.segments
  if type(segs) == "table" and #segs > 1 then
    local best, best_len = nil, 0
    for i = 1, #segs do
      local sn = jarvis.norm(segs[i].name or "")
      if #sn >= 3 and norm_text:find(sn, 1, true) and #sn > best_len then
        best, best_len = segs[i], #sn
      end
    end
    return best
  end
  return nil
end

local function with_target(target, fn)
  local prev = state.active_targets
  if target then
    state.active_targets = { target }
  else
    state.active_targets = nil
  end
  local ok, res = pcall(fn)
  state.active_targets = prev
  if not ok then error(res) end
  return res
end

local function with_target_and_seg(target, seg_id, fn)
  local prev_t = state.active_targets
  local prev_s = state.active_seg_id
  state.active_targets = target and { target } or nil
  state.active_seg_id = seg_id
  local ok, res = pcall(fn)
  state.active_targets = prev_t
  state.active_seg_id = prev_s
  if not ok then error(res) end
  return res
end

local function seg_id_prefix()
  if state.active_seg_id ~= nil then
    return '"id":' .. tostring(math.floor(state.active_seg_id)) .. ','
  end
  return ""
end

local function set_power(on)
  local tt = math.floor(cfg_num("transition", 7, 0, 30))
  local body
  if state.active_seg_id ~= nil then
    -- Keep master on when toggling a single segment so other strips stay untouched
    body = string.format('{"on":true,"tt":%d,"seg":[{"id":%d,"on":%s}],"v":true}', tt, math.floor(state.active_seg_id), on and "true" or "false")
  else
    body = string.format('{"on":%s,"tt":%d,"v":true}', on and "true" or "false", tt)
  end
  local ok, err = post_state_all(body)
  if ok and state.active_seg_id == nil and state.wled_state then state.wled_state.on = on end
  update_status()
  return ok, err
end

local function set_brightness_pct(pct)
  pct = clamp(math.floor(pct + 0.5), 1, 100)
  local bri = clamp(math.floor(pct * 255 / 100 + 0.5), 1, 255)
  local tt = math.floor(cfg_num("transition", 7, 0, 30))
  local body
  if state.active_seg_id ~= nil then
    body = string.format('{"on":true,"tt":%d,"seg":[{"id":%d,"on":true,"bri":%d}],"v":true}', tt, math.floor(state.active_seg_id), bri)
  else
    body = string.format('{"on":true,"bri":%d,"tt":%d,"v":true}', bri, tt)
  end
  local ok, err = post_state_all(body)
  if ok and state.active_seg_id == nil then
    if not state.wled_state then state.wled_state = {} end
    state.wled_state.on = true
    state.wled_state.bri = bri
  end
  update_status()
  return ok, err, pct
end

local function set_color_rgb(r, g, b, bri_pct, w_val, cct_pct)
  r = clamp(math.floor(r + 0.5), 0, 255)
  g = clamp(math.floor(g + 0.5), 0, 255)
  b = clamp(math.floor(b + 0.5), 0, 255)
  local seg_fields = {}
  if state.active_seg_id ~= nil then
    seg_fields[#seg_fields + 1] = '"id":' .. tostring(math.floor(state.active_seg_id))
    seg_fields[#seg_fields + 1] = '"on":true'
  end
  local extra = ""
  if bri_pct then
    local bri = clamp(math.floor(bri_pct * 255 / 100 + 0.5), 1, 255)
    if state.active_seg_id ~= nil then
      seg_fields[#seg_fields + 1] = '"bri":' .. tostring(bri)
    else
      extra = ',"bri":' .. tostring(bri)
    end
  end
  if w_val ~= nil then
    local w = clamp(math.floor(w_val + 0.5), 0, 255)
    seg_fields[#seg_fields + 1] = string.format('"col":[[%d,%d,%d,%d]]', r, g, b, w)
  else
    seg_fields[#seg_fields + 1] = string.format('"col":[[%d,%d,%d]]', r, g, b)
  end
  if cct_pct ~= nil then
    local cct = clamp(math.floor(cct_pct * 255 / 100 + 0.5), 0, 255)
    seg_fields[#seg_fields + 1] = '"cct":' .. tostring(cct)
  end
  seg_fields[#seg_fields + 1] = '"fx":0'
  local body = string.format(
    '{"on":true%s,"tt":%d,"seg":[{%s}],"v":true}',
    extra, math.floor(cfg_num("transition", 7, 0, 30)), table.concat(seg_fields, ",")
  )
  local ok, err = post_state_all(body)
  update_status()
  return ok, err
end

local function set_white_cct(white_pct, cct_pct, bri_pct)
  local seg_fields = {}
  if state.active_seg_id ~= nil then
    seg_fields[#seg_fields + 1] = '"id":' .. tostring(math.floor(state.active_seg_id))
  end
  seg_fields[#seg_fields + 1] = '"on":true'
  if bri_pct ~= nil then
    local bri = clamp(math.floor(bri_pct * 255 / 100 + 0.5), 1, 255)
    seg_fields[#seg_fields + 1] = '"bri":' .. tostring(bri)
  end
  if white_pct ~= nil then
    local w = clamp(math.floor(white_pct * 255 / 100 + 0.5), 0, 255)
    seg_fields[#seg_fields + 1] = string.format('"col":[[0,0,0,%d]]', w)
    seg_fields[#seg_fields + 1] = '"fx":0'
  end
  if cct_pct ~= nil then
    local cct = clamp(math.floor(cct_pct * 255 / 100 + 0.5), 0, 255)
    seg_fields[#seg_fields + 1] = '"cct":' .. tostring(cct)
  end
  local body = string.format(
    '{"on":true,"tt":%d,"seg":[{%s}],"v":true}',
    math.floor(cfg_num("transition", 7, 0, 30)),
    table.concat(seg_fields, ",")
  )
  local ok, err = post_state_all(body)
  update_status()
  return ok, err
end

local function set_effect(fx_id, pal_id, sx, ix)
  local seg = {}
  if state.active_seg_id ~= nil then
    seg[#seg + 1] = '"id":' .. tostring(math.floor(state.active_seg_id))
    seg[#seg + 1] = '"on":true'
  end
  seg[#seg + 1] = '"fx":' .. tostring(math.floor(fx_id))
  if pal_id ~= nil then seg[#seg + 1] = '"pal":' .. tostring(math.floor(pal_id)) end
  if sx ~= nil then seg[#seg + 1] = '"sx":' .. tostring(clamp(math.floor(sx), 0, 255)) end
  if ix ~= nil then seg[#seg + 1] = '"ix":' .. tostring(clamp(math.floor(ix), 0, 255)) end
  local body = string.format(
    '{"on":true,"tt":%d,"seg":[{%s}],"v":true}',
    math.floor(cfg_num("transition", 7, 0, 30)),
    table.concat(seg, ",")
  )
  local ok, err = post_state_all(body)
  update_status()
  return ok, err
end

local function set_palette(pal_id)
  local body = string.format(
    '{"on":true,"tt":%d,"seg":[{%s"pal":%d}],"v":true}',
    math.floor(cfg_num("transition", 7, 0, 30)),
    seg_id_prefix(),
    math.floor(pal_id)
  )
  return post_state_all(body)
end

local function set_preset(ps_id)
  local body = string.format('{"on":true,"ps":%d,"v":true}', math.floor(ps_id))
  local ok, err = post_state_all(body)
  update_status()
  return ok, err
end

local function set_nightlight(minutes)
  if not minutes or minutes <= 0 then
    return post_state_all('{"nl":{"on":false}}')
  end
  minutes = clamp(math.floor(minutes), 1, 255)
  return post_state_all(string.format('{"on":true,"nl":{"on":true,"dur":%d,"mode":1,"tbri":0}}', minutes))
end

-- WLED MultiRelay Usermod control (0-based relay index) + native master power fallback note
local function set_relay(relay_idx, mode)
  local idx = clamp(math.floor(tonumber(relay_idx) or 0), 0, 15)
  if mode == "status" then
    local target = (state.active_targets and state.active_targets[1]) or state.targets[1]
    if not target then return false, "Контроллер WLED не настроен", nil end
    local ok, res = pcall(jarvis.fetch, base_url(target) .. "/relays", { timeout_ms = 2500 })
    if not ok then
      return false, tostring(res or "ошибка fetch"):gsub("%s*stack traceback:.*", ""), nil
    end
    if type(res) ~= "table" or not ((res.ok == true) or (tonumber(res.status) and tonumber(res.status) >= 200 and tonumber(res.status) < 300)) then
      return false, "HTTP " .. tostring(type(res) == "table" and res.status or "?") .. " (нужен MultiRelay Usermod в WLED)", nil
    end
    return true, nil, tostring(res.body or "")
  elseif mode == "toggle" then
    local target = (state.active_targets and state.active_targets[1]) or state.targets[1]
    if not target then return false, "Контроллер WLED не настроен", nil end
    local seq = {}
    for i = 0, idx do
      seq[#seq + 1] = (i == idx) and "1" or "0"
    end
    local url = base_url(target) .. "/relays?toggle=" .. table.concat(seq, ",")
    local ok, res = pcall(jarvis.fetch, url, { timeout_ms = 2500 })
    if not ok then
      return false, tostring(res or "ошибка fetch"):gsub("%s*stack traceback:.*", ""), nil
    end
    if type(res) ~= "table" or not ((res.ok == true) or (tonumber(res.status) and tonumber(res.status) >= 200 and tonumber(res.status) < 300)) then
      return false, "HTTP " .. tostring(type(res) == "table" and res.status or "?") .. " (нужен MultiRelay Usermod в WLED)", nil
    end
    return true, nil, tostring(res.body or "")
  else
    local on = mode == "on"
    local body = string.format('{"MultiRelay":{"relay":%d,"on":%s}}', idx, on and "true" or "false")
    local ok, err = post_state_all(body)
    return ok, err, nil
  end
end

local function handle_relay_command(t)
  if not t:find("реле", 1, true) then return nil end
  local only = find_target_in_text(t)
  return with_target(only, function()
    if t:find("статус", 1, true) or t:find("состояни", 1, true) then
      local ok, err, body = set_relay(0, "status")
      return ok and ("Статус реле WLED: " .. (body ~= "" and body or "ок")) or ("Ошибка реле: " .. tostring(err))
    end
    local num = extract_number(t)
    -- In Russian voice commands "реле 1" maps to 0-based index 0; "реле 0" stays 0
    local idx = num and math.max(0, num >= 1 and (num - 1) or 0) or 0
    local label = tostring(idx + 1)
    if t:find("переключ", 1, true) then
      local ok, err = set_relay(idx, "toggle")
      return ok and ("Реле " .. label .. " переключено") or ("Ошибка реле: " .. tostring(err))
    elseif t:find("выключ", 1, true) or t:find("отключ", 1, true) then
      local ok, err = set_relay(idx, "off")
      return ok and ("Реле " .. label .. " выключено") or ("Ошибка реле: " .. tostring(err))
    elseif t:find("включ", 1, true) then
      local ok, err = set_relay(idx, "on")
      return ok and ("Реле " .. label .. " включено") or ("Ошибка реле: " .. tostring(err))
    end
    return nil
  end)
end

local function find_effect_by_name(query)
  local q = jarvis.norm(tostring(query or ""))
  if q == "" then return nil end
  -- Ensure list loaded
  if #state.effects == 0 then sync_wled_info() end
  -- Check exact match first
  for i = 1, #state.effects do
    if state.effects[i].norm == q then return state.effects[i] end
  end
  -- Check alias mapping
  for i = 1, #EFFECT_ALIASES do
    local a = EFFECT_ALIASES[i]
    for j = 1, #a.keys do
      if q:find(a.keys[j], 1, true) then
        local target = jarvis.norm(a.match)
        for k = 1, #state.effects do
          if state.effects[k].norm == target then return state.effects[k] end
        end
        for k = 1, #state.effects do
          if state.effects[k].norm:find(target, 1, true) then return state.effects[k] end
        end
      end
    end
  end
  -- Substring match in WLED effect names
  for i = 1, #state.effects do
    if state.effects[i].norm:find(q, 1, true) then return state.effects[i] end
  end
  return nil
end

local function find_palette_by_name(query)
  local q = jarvis.norm(tostring(query or ""))
  if q == "" then return nil end
  if #state.palettes == 0 then sync_wled_info() end
  for i = 1, #state.palettes do
    if state.palettes[i].norm == q then return state.palettes[i] end
  end
  for i = 1, #PALETTE_ALIASES do
    local a = PALETTE_ALIASES[i]
    for j = 1, #a.keys do
      if q:find(a.keys[j], 1, true) then
        local target = jarvis.norm(a.match)
        for k = 1, #state.palettes do
          if state.palettes[k].norm == target then return state.palettes[k] end
        end
        for k = 1, #state.palettes do
          if state.palettes[k].norm:find(target, 1, true) then return state.palettes[k] end
        end
      end
    end
  end
  for i = 1, #state.palettes do
    if state.palettes[i].norm:find(q, 1, true) then return state.palettes[i] end
  end
  return nil
end

local function find_color(norm_text)
  for i = 1, #COLORS do
    local c = COLORS[i]
    for j = 1, #c.keys do
      if norm_text:find(c.keys[j], 1, true) then
        return c.rgb, c.keys[j]
      end
    end
  end
  return nil, nil
end

-- =========================================================================
-- Music Sync (UDP DRGB / DNRGB) Engine
-- =========================================================================

local function sample_palette(pal_name, pos, cover, phase, c1, c2)
  pos = pos % 1.0
  if pal_name == "cover" then
    if type(cover) == "table" and #cover >= 3 and type(cover[1]) == "table" then
      if pos < 0.5 then
        return lerp_rgb(cover[1], cover[2], pos * 2.0)
      else
        return lerp_rgb(cover[2], cover[3], (pos - 0.5) * 2.0)
      end
    elseif type(cover) == "table" and #cover == 2 and type(cover[1]) == "table" then
      return lerp_rgb(cover[1], cover[2], pos)
    elseif type(cover) == "table" and #cover == 1 and type(cover[1]) == "table" then
      return cover[1][1] or 0, cover[1][2] or 200, cover[1][3] or 255
    end
    -- Fallback colorful gradient when no cover colors
    return hsv_to_rgb((pos * 0.65 + phase * 0.04) % 1.0, 0.92, 1.0)
  elseif pal_name == "rainbow" then
    return hsv_to_rgb((pos + phase * 0.05) % 1.0, 1.0, 1.0)
  elseif pal_name == "cyber" then
    if pos < 0.5 then
      return lerp_rgb({ 0, 240, 255 }, { 155, 40, 255 }, pos * 2.0)
    else
      return lerp_rgb({ 155, 40, 255 }, { 255, 20, 140 }, (pos - 0.5) * 2.0)
    end
  elseif pal_name == "fire" then
    if pos < 0.45 then
      return lerp_rgb({ 255, 10, 0 }, { 255, 110, 0 }, pos / 0.45)
    elseif pos < 0.8 then
      return lerp_rgb({ 255, 110, 0 }, { 255, 220, 20 }, (pos - 0.45) / 0.35)
    else
      return lerp_rgb({ 255, 220, 20 }, { 255, 250, 190 }, (pos - 0.8) / 0.2)
    end
  elseif pal_name == "ocean" then
    if pos < 0.5 then
      return lerp_rgb({ 0, 25, 140 }, { 0, 165, 220 }, pos * 2.0)
    else
      return lerp_rgb({ 0, 165, 220 }, { 80, 255, 215 }, (pos - 0.5) * 2.0)
    end
  elseif pal_name == "aurora" then
    if pos < 0.45 then
      return lerp_rgb({ 0, 255, 120 }, { 0, 190, 255 }, pos / 0.45)
    elseif pos < 0.75 then
      return lerp_rgb({ 0, 190, 255 }, { 145, 50, 255 }, (pos - 0.45) / 0.3)
    else
      return lerp_rgb({ 145, 50, 255 }, { 0, 255, 120 }, (pos - 0.75) / 0.25)
    end
  elseif pal_name == "sunset" then
    if pos < 0.4 then
      return lerp_rgb({ 95, 0, 160 }, { 255, 35, 95 }, pos / 0.4)
    elseif pos < 0.75 then
      return lerp_rgb({ 255, 35, 95 }, { 255, 130, 10 }, (pos - 0.4) / 0.35)
    else
      return lerp_rgb({ 255, 130, 10 }, { 255, 225, 80 }, (pos - 0.75) / 0.25)
    end
  elseif pal_name == "custom" then
    return lerp_rgb(c1, c2, pos)
  end
  return hsv_to_rgb(pos, 1.0, 1.0)
end

local function normalize_cover(raw_cover)
  if type(raw_cover) ~= "table" then return nil end
  local out = {}
  for i = 1, math.min(#raw_cover, 3) do
    local c = raw_cover[i]
    if type(c) == "table" then
      local r = tonumber(c.r) or tonumber(c[1])
      local g = tonumber(c.g) or tonumber(c[2])
      local b = tonumber(c.b) or tonumber(c[3])
      if r and g and b then
        out[#out + 1] = { clamp(r, 0, 255), clamp(g, 0, 255), clamp(b, 0, 255) }
      end
    end
  end
  if #out == 0 then return nil end
  return out
end

local function send_udp_frame(target, r_arr, g_arr, b_arr, count)
  local host = target.host
  local port = target.udp_port or 21324
  local timeout = math.floor(cfg_num("udp_timeout", 2, 1, 10))
  local use_gamma = cfg_bool("gamma", true)
  local bri_scale = cfg_num("music_brightness", 85, 5, 100) / 100.0
  local reverse = cfg_bool("music_reverse", false)
  local mirror = cfg_bool("music_mirror", false)

  local function pixel_rgb(i)
    local idx = i
    if mirror then
      local half = (count + 1) / 2
      if i > half then
        idx = count - i + 1
      end
      idx = clamp(math.floor(idx * 2 - 1), 1, count)
    end
    if reverse then
      idx = count - idx + 1
    end
    local r = clamp(math.floor((r_arr[idx] or 0) * bri_scale + 0.5), 0, 255)
    local g = clamp(math.floor((g_arr[idx] or 0) * bri_scale + 0.5), 0, 255)
    local b = clamp(math.floor((b_arr[idx] or 0) * bri_scale + 0.5), 0, 255)
    if use_gamma then
      r = GAMMA[r]
      g = GAMMA[g]
      b = GAMMA[b]
    end
    return r, g, b
  end

  if count <= 490 then
    -- DRGB (protocol 2): single UDP packet, max 490 LEDs = 1472 bytes
    local buf = { CHAR[2], CHAR[timeout] }
    local n = 2
    for i = 1, count do
      local r, g, b = pixel_rgb(i)
      buf[n + 1] = CHAR[r]
      buf[n + 2] = CHAR[g]
      buf[n + 3] = CHAR[b]
      n = n + 3
    end
    local ok, sent = pcall(jarvis.udp.send, host, port, table.concat(buf))
    if not ok then
      state.last_udp_err = tostring(sent)
      return false
    end
    state.last_udp_err = nil
    return true
  else
    -- DNRGB (protocol 4): chunked packets, 480 LEDs per packet (1444 bytes)
    local offset = 0
    while offset < count do
      local chunk = math.min(480, count - offset)
      local hi = math.floor(offset / 256)
      local lo = offset % 256
      local buf = { CHAR[4], CHAR[timeout], CHAR[hi], CHAR[lo] }
      local n = 4
      for j = 1, chunk do
        local r, g, b = pixel_rgb(offset + j)
        buf[n + 1] = CHAR[r]
        buf[n + 2] = CHAR[g]
        buf[n + 3] = CHAR[b]
        n = n + 3
      end
      local ok, sent = pcall(jarvis.udp.send, host, port, table.concat(buf))
      if not ok then
        state.last_udp_err = tostring(sent)
        return false
      end
      offset = offset + chunk
    end
    state.last_udp_err = nil
    return true
  end
end

local function render_frame(count, spec, dt)
  local mode = current_mode()
  local pal = current_palette()
  local sens = current_sensitivity()
  local smoothing = cfg_num("music_smoothing", 45, 0, 90) / 100.0
  local attack = 0.72
  local decay = 1.0 - smoothing * 0.85

  local r1, g1, b1 = parse_hex_rgb(cfg("music_color1", "#00e5ff"))
  local r2, g2, b2 = parse_hex_rgb(cfg("music_color2", "#ff2a85"))
  local c1 = { r1, g1, b1 }
  local c2 = { r2, g2, b2 }
  local cover = spec and normalize_cover(spec.cover) or nil

  local avail = spec and spec.available == true
  local playing = spec and (spec.playing == true or (type(spec.track) == "table" and spec.track.playing == true))
  state.last_spectrum_avail = avail

  state.phase = state.phase + dt * (playing and 1.2 or 0.45)

  local bands = {}
  local bass, kick, hats, level, tone = 0.0, 0.0, 0.0, 0.0, 0.5
  local is_beat = false

  if avail then
    local raw_bands = type(spec.bands) == "table" and spec.bands or {}
    for i = 1, 12 do
      local v = clamp((tonumber(raw_bands[i]) or 0) * sens, 0, 1)
      local prev = state.smooth_bands[i] or 0
      if v > prev then
        prev = lerp(prev, v, attack)
      else
        prev = prev * (1.0 - decay) + v * decay
      end
      state.smooth_bands[i] = prev
      bands[i] = prev
      if prev > (state.peak_bands[i] or 0) then
        state.peak_bands[i] = prev
      else
        state.peak_bands[i] = math.max(0, (state.peak_bands[i] or 0) - dt * 0.55)
      end
    end
    bass = clamp((tonumber(spec.bass) or bands[1] or 0) * sens, 0, 1)
    kick = clamp((tonumber(spec.kick) or bass) * sens, 0, 1)
    hats = clamp((tonumber(spec.hats) or bands[11] or 0) * sens, 0, 1)
    level = clamp((tonumber(spec.level) or 0) * sens, 0, 1)
    tone = clamp(tonumber(spec.tone) or 0.5, 0, 1)

    local bc = tonumber(spec.beat_count) or 0
    if state.last_beat_count >= 0 and bc ~= state.last_beat_count then
      is_beat = true
      state.beat_flash = 1.0
    elseif spec.beat == true and state.beat_flash < 0.3 then
      is_beat = true
      state.beat_flash = 1.0
    end
    state.last_beat_count = bc
  else
    -- Graceful ambient fallback when hardware doesn't expose FFT spectrum
    -- (e.g. Station Lite): gently breathes with cover colors & ring state.
    local pulse = 0.5 + 0.5 * math.sin(state.phase * 2.2)
    local shimmer = 0.5 + 0.5 * math.sin(state.phase * 3.7 + 1.3)
    if playing then
      level = 0.35 + 0.45 * pulse
      bass = 0.35 + 0.55 * (pulse ^ 2)
      kick = bass
      hats = 0.25 + 0.45 * shimmer
    else
      level = 0.22 + 0.14 * pulse
      bass = 0.18 + 0.18 * pulse
      hats = 0.12 + 0.1 * shimmer
    end
    for i = 1, 12 do
      local w = 0.5 + 0.5 * math.sin(state.phase * (1.8 + i * 0.25) + i * 0.7)
      local v = clamp(level * (0.65 + 0.6 * w), 0, 1)
      bands[i] = v
      state.smooth_bands[i] = v
      state.peak_bands[i] = math.max(v, (state.peak_bands[i] or 0) - dt * 0.4)
    end
  end

  state.beat_flash = math.max(0, state.beat_flash - dt * 4.2)
  state.hat_flash = math.max(0, state.hat_flash - dt * 6.0)
  if hats > 0.55 then state.hat_flash = math.max(state.hat_flash, hats) end

  state.smooth_level = lerp(state.smooth_level, level, level > state.smooth_level and 0.65 or 0.22)
  state.smooth_bass = lerp(state.smooth_bass, bass, bass > state.smooth_bass and 0.7 or 0.2)
  state.smooth_hats = lerp(state.smooth_hats, hats, hats > state.smooth_hats and 0.7 or 0.25)
  if state.smooth_level > state.peak_level then
    state.peak_level = state.smooth_level
  else
    state.peak_level = math.max(0, state.peak_level - dt * 0.38)
  end

  local r_arr, g_arr, b_arr = {}, {}, {}

  -- Helper to sample interpolated 12-band spectrum at normalized u in [0, 1]
  local function band_at(u)
    local pos = clamp(u, 0, 1) * 11.0 + 1.0
    local i0 = math.floor(pos)
    local i1 = math.min(12, i0 + 1)
    local f = pos - i0
    return lerp(bands[i0] or 0, bands[i1] or 0, f)
  end

  if mode == "ring_mirror" and type(spec) == "table" and type(spec.ring) == "table" and #spec.ring > 0 then
    local ring = spec.ring
    local rn = #ring
    for i = 1, count do
      local pos = ((i - 1) / math.max(1, count)) * rn
      local idx = math.floor(pos) % rn + 1
      local px = ring[idx]
      if type(px) == "table" then
        r_arr[i] = tonumber(px.r) or tonumber(px[1]) or 0
        g_arr[i] = tonumber(px.g) or tonumber(px[2]) or 0
        b_arr[i] = tonumber(px.b) or tonumber(px[3]) or 0
      else
        r_arr[i], g_arr[i], b_arr[i] = 0, 0, 0
      end
    end
    return r_arr, g_arr, b_arr
  elseif mode == "ring_mirror" then
    -- Fallback to cover_flow if ring isn't exposed
    mode = "cover_flow"
  end

  if mode == "eq_center" then
    local center = (count + 1) / 2
    local half = math.max(1, count / 2)
    for i = 1, count do
      local dist = math.abs(i - center) / half
      local amp = band_at(dist)
      local br = math.min(1, amp * 1.18 + state.beat_flash * (1 - dist) * 0.35)
      local pr, pg, pb = sample_palette(pal, dist * 0.85 + state.phase * 0.03, cover, state.phase, c1, c2)
      r_arr[i] = pr * br
      g_arr[i] = pg * br
      b_arr[i] = pb * br
    end
  elseif mode == "eq_bars" then
    for i = 1, count do
      local u = (i - 1) / math.max(1, count - 1)
      local bidx = clamp(math.floor(u * 12) + 1, 1, 12)
      local amp = bands[bidx] or 0
      local local_pos = (u * 12) - math.floor(u * 12)
      local gap = (local_pos < 0.08 or local_pos > 0.92) and 0.15 or 1.0
      local pr, pg, pb = sample_palette(pal, u, cover, state.phase, c1, c2)
      local br = clamp(amp * 1.2 * gap, 0, 1)
      r_arr[i] = pr * br
      g_arr[i] = pg * br
      b_arr[i] = pb * br
    end
  elseif mode == "bass_pulse" then
    local center = (count + 1) / 2
    local half = math.max(1, count / 2)
    local reach = clamp(0.18 + state.smooth_bass * 0.9 + state.beat_flash * 0.25, 0.08, 1.0)
    for i = 1, count do
      local dist = math.abs(i - center) / half
      local falloff = clamp(1.0 - (dist / reach), 0, 1)
      falloff = falloff * falloff
      local sparkle = 0
      if dist > 0.55 and state.hat_flash > 0.4 then
        sparkle = (math.random() > 0.92) and state.hat_flash or 0
      end
      local pr, pg, pb = sample_palette(pal, dist * 0.5 + tone * 0.4 + state.phase * 0.04, cover, state.phase, c1, c2)
      local br = clamp(falloff * (0.45 + 0.55 * math.max(state.smooth_bass, state.beat_flash)), 0, 1)
      r_arr[i] = math.min(255, pr * br + 255 * sparkle * 0.7)
      g_arr[i] = math.min(255, pg * br + 255 * sparkle * 0.7)
      b_arr[i] = math.min(255, pb * br + 255 * sparkle * 0.9)
    end
  elseif mode == "wave" then
    -- Push new center color energy out from the middle
    local center_i = math.max(1, math.floor(count / 2))
    local pr, pg, pb = sample_palette(pal, state.phase * 0.14 + tone * 0.6, cover, state.phase, c1, c2)
    local energy = clamp(state.smooth_bass * 0.85 + state.beat_flash * 0.45 + state.smooth_level * 0.35, 0, 1)
    local fade = 0.92 + smoothing * 0.04
    for i = count, center_i + 1, -1 do
      state.wave_r[i] = (state.wave_r[i - 1] or 0) * fade
      state.wave_g[i] = (state.wave_g[i - 1] or 0) * fade
      state.wave_b[i] = (state.wave_b[i - 1] or 0) * fade
    end
    for i = 1, center_i - 1 do
      state.wave_r[i] = (state.wave_r[i + 1] or 0) * fade
      state.wave_g[i] = (state.wave_g[i + 1] or 0) * fade
      state.wave_b[i] = (state.wave_b[i + 1] or 0) * fade
    end
    state.wave_r[center_i] = pr * energy
    state.wave_g[center_i] = pg * energy
    state.wave_b[center_i] = pb * energy
    for i = 1, count do
      r_arr[i] = state.wave_r[i] or 0
      g_arr[i] = state.wave_g[i] or 0
      b_arr[i] = state.wave_b[i] or 0
    end
  elseif mode == "vu_meter" then
    local lit = math.floor(clamp(state.smooth_level, 0, 1) * count + 0.5)
    local peak_pos = clamp(math.floor(state.peak_level * count + 0.5), 1, count)
    for i = 1, count do
      local u = (i - 1) / math.max(1, count - 1)
      if i <= lit then
        if u < 0.55 then
          r_arr[i], g_arr[i], b_arr[i] = 0, 255, 50
        elseif u < 0.8 then
          local t = (u - 0.55) / 0.25
          r_arr[i], g_arr[i], b_arr[i] = lerp_rgb({ 140, 255, 0 }, { 255, 190, 0 }, t)
        else
          local t = (u - 0.8) / 0.2
          r_arr[i], g_arr[i], b_arr[i] = lerp_rgb({ 255, 130, 0 }, { 255, 0, 0 }, t)
        end
      else
        r_arr[i], g_arr[i], b_arr[i] = 0, 0, 0
      end
    end
    if state.peak_level > 0.03 then
      r_arr[peak_pos], g_arr[peak_pos], b_arr[peak_pos] = 255, 255, 255
    end
  elseif mode == "sparkle_beat" then
    -- Fade existing sparkles
    for i = 1, count do
      local s = state.sparkles[i]
      if s then
        local life = s.life - dt * (1.8 + (1 - smoothing) * 2.2)
        if life <= 0 then
          state.sparkles[i] = nil
        else
          s.life = life
          r_arr[i] = s.r * life
          g_arr[i] = s.g * life
          b_arr[i] = s.b * life
        end
      else
        -- Subtle base ambient glow from bass
        local pr, pg, pb = sample_palette(pal, i / count, cover, state.phase, c1, c2)
        local bg = state.smooth_bass * 0.14
        r_arr[i], g_arr[i], b_arr[i] = pr * bg, pg * bg, pb * bg
      end
    end
    -- Spawn new sparkles on beat / hats / loud level
    local spawns = 0
    if is_beat then spawns = math.max(3, math.floor(count * 0.06))
    elseif state.hat_flash > 0.45 then spawns = math.max(1, math.floor(count * 0.025))
    elseif state.smooth_level > 0.25 then spawns = 1 end
    for _ = 1, spawns do
      local pos = math.random(1, count)
      local pr, pg, pb = sample_palette(pal, math.random(), cover, state.phase, c1, c2)
      state.sparkles[pos] = { r = pr, g = pg, b = pb, life = 1.0 }
      r_arr[pos], g_arr[pos], b_arr[pos] = pr, pg, pb
    end
  elseif mode == "strobe_beat" then
    local flash = math.max(state.beat_flash, state.hat_flash * 0.65)
    local pr, pg, pb = sample_palette(pal, state.phase * 0.35 + tone * 0.5, cover, state.phase, c1, c2)
    local base = state.smooth_level * 0.18
    for i = 1, count do
      if flash > 0.25 then
        local mix = (flash > 0.72) and 0.35 or 0.0
        r_arr[i] = lerp(pr * flash, 255, mix)
        g_arr[i] = lerp(pg * flash, 255, mix)
        b_arr[i] = lerp(pb * flash, 255, mix)
      else
        r_arr[i], g_arr[i], b_arr[i] = pr * base, pg * base, pb * base
      end
    end
  elseif mode == "aurora_sound" then
    for i = 1, count do
      local u = (i - 1) / math.max(1, count - 1)
      local w1 = 0.5 + 0.5 * math.sin(u * 9.0 - state.phase * 1.3)
      local w2 = 0.5 + 0.5 * math.sin(u * 15.0 + state.phase * 0.9 + 1.8)
      local mix = w1 * 0.6 + w2 * 0.4
      local pr, pg, pb = sample_palette(pal == "cover" and "aurora" or pal, u * 0.7 + mix * 0.3 + state.phase * 0.05, cover, state.phase, c1, c2)
      local br = clamp(0.18 + mix * (0.38 + state.smooth_level * 0.55) + state.beat_flash * 0.22, 0, 1)
      r_arr[i] = pr * br
      g_arr[i] = pg * br
      b_arr[i] = pb * br
    end
  else
    -- cover_flow: smooth flowing gradient from album cover (or chosen palette)
    for i = 1, count do
      local u = (i - 1) / math.max(1, count - 1)
      local wave = 0.5 + 0.5 * math.sin(u * 6.283 - state.phase * 0.85)
      local pr, pg, pb = sample_palette(pal, (u * 0.8 + state.phase * 0.08) % 1.0, cover, state.phase, c1, c2)
      local br = clamp(0.28 + wave * 0.4 + state.smooth_level * 0.32 + state.beat_flash * 0.2, 0, 1)
      r_arr[i] = pr * br
      g_arr[i] = pg * br
      b_arr[i] = pb * br
    end
  end

  return r_arr, g_arr, b_arr
end

local function stop_music(reason)
  if state.music_timer then
    pcall(jarvis.timers.cancel, state.music_timer)
    state.music_timer = nil
  end
  state.music_active = false
  state.auto_started = false
  state.last_udp_err = nil
  state.sparkles = {}
  state.wave_r, state.wave_g, state.wave_b = {}, {}, {}
  update_status(reason)
end

-- =========================================================================
-- 16x16 Matrix Engine (animated moods, dialog faces & lamps via UDP DRGB)
-- =========================================================================

local MATRIX_W, MATRIX_H = 16, 16
local MATRIX_N = 256

local MATRIX_MOOD_ORDER = {
  "happy", "love", "laugh", "kind", "surprised", "angry", "sad", "meh", "sleepy",
}

local MATRIX_MOODS = {
  happy = true,
  kind = true,
  meh = true,
  sad = true,
  surprised = true,
  love = true,
  laugh = true,
  sleepy = true,
  angry = true,
}

local MATRIX_TRIGGER_MAP = {
  ["своя (по имени / команде)"] = "custom",
  ["радость (happy)"] = "happy",
  ["любовь (love)"] = "love",
  ["смех (laugh)"] = "laugh",
  ["доброта (kind)"] = "kind",
  ["удивление (surprised)"] = "surprised",
  ["злость (angry)"] = "angry",
  ["грусть (sad)"] = "sad",
  ["безразличие (meh)"] = "meh",
  ["сонливость (sleepy)"] = "sleepy",
  ["слушаю (listening)"] = "listening",
  ["думаю (thinking)"] = "thinking",
  ["говорю (speaking)"] = "speaking",
  ["ожидание (idle)"] = "idle",
  ["ночник (night)"] = "night",
  ["лава-лампа (lava)"] = "lava",
  ["свеча (candle)"] = "candle",
}

local function normalize_matrix_trigger(raw)
  local s = trim(tostring(raw or ""))
  if s == "" then return "" end
  local low = jarvis.norm(s)
  if MATRIX_TRIGGER_MAP[low] then return MATRIX_TRIGGER_MAP[low] end
  for k, v in pairs(MATRIX_TRIGGER_MAP) do
    if jarvis.norm(k) == low or low == v then return v end
  end
  local paren = s:match("%(([%a_]+)%)")
  if paren then return paren:lower() end
  return low
end

local function parse_pixel_rgb(val)
  if type(val) ~= "string" then return nil end
  local h = val:gsub("#", ""):gsub("%s+", "")
  if h == "" or h == "." or h == "0" then return nil end
  if #h == 3 then
    h = h:sub(1, 1):rep(2) .. h:sub(2, 2):rep(2) .. h:sub(3, 3):rep(2)
  end
  if #h ~= 6 then return nil end
  local r = tonumber(h:sub(1, 2), 16)
  local g = tonumber(h:sub(3, 4), 16)
  local b = tonumber(h:sub(5, 6), 16)
  if not r or not g or not b then return nil end
  return r, g, b
end

local function parse_custom_animation(raw, default_fps, default_loop)
  if type(raw) ~= "string" then return nil end
  local txt = trim(raw)
  if txt == "" then return nil end
  local ok, doc = pcall(jarvis.json.decode, txt)
  if not ok or type(doc) ~= "table" then return nil end
  local fps = clamp(tonumber(doc.fps) or tonumber(default_fps) or 6, 1, 30)
  local default_ms = math.floor(1000 / fps + 0.5)
  local loop = default_loop ~= false
  if doc.loop ~= nil then loop = doc.loop == true end
  local palette = {}
  if type(doc.palette) == "table" then
    for k, v in pairs(doc.palette) do
      local r, g, b = parse_pixel_rgb(v)
      if r then palette[tostring(k)] = { r, g, b } end
    end
  end
  local src_frames = doc.frames
  if type(src_frames) ~= "table" or #src_frames == 0 then
    -- Allow single frame directly as doc.p or doc.rows
    if type(doc.p) == "table" or type(doc.rows) == "table" then
      src_frames = { doc }
    else
      return nil
    end
  end
  local frames = {}
  local total_ms = 0
  for fi = 1, #src_frames do
    local fr = src_frames[fi]
    local ms = default_ms
    local px = {}
    if type(fr) == "table" then
      if tonumber(fr.ms) and tonumber(fr.ms) > 0 then
        ms = clamp(math.floor(tonumber(fr.ms)), 33, 60000)
      end
      local rows = fr.rows
      if not rows and type(fr[1]) == "string" and #fr == MATRIX_H then
        rows = fr
      end
      if type(rows) == "table" then
        for ry = 1, math.min(MATRIX_H, #rows) do
          local row = tostring(rows[ry] or "")
          for rx = 1, math.min(MATRIX_W, #row) do
            local ch = row:sub(rx, rx)
            local col = palette[ch]
            if col then
              px[#px + 1] = { (ry - 1) * MATRIX_W + rx, col[1], col[2], col[3] }
            end
          end
        end
      elseif type(fr.p) == "table" then
        for pi = 1, #fr.p do
          local item = fr.p[pi]
          if type(item) == "table" then
            local x, y = tonumber(item[1]), tonumber(item[2])
            if x and y and x >= 0 and x < MATRIX_W and y >= 0 and y < MATRIX_H then
              local r, g, b
              if type(item[3]) == "string" then
                r, g, b = parse_pixel_rgb(item[3])
              elseif tonumber(item[3]) and tonumber(item[4]) and tonumber(item[5]) then
                r, g, b = clamp(tonumber(item[3]), 0, 255), clamp(tonumber(item[4]), 0, 255), clamp(tonumber(item[5]), 0, 255)
              end
              if r then
                px[#px + 1] = { math.floor(y) * MATRIX_W + math.floor(x) + 1, r, g, b }
              end
            end
          end
        end
      elseif type(fr.px) == "table" or (#fr == MATRIX_N) then
        local arr = type(fr.px) == "table" and fr.px or fr
        for idx = 1, math.min(MATRIX_N, #arr) do
          local r, g, b = parse_pixel_rgb(arr[idx])
          if r then
            px[#px + 1] = { idx, r, g, b }
          end
        end
      end
    end
    frames[#frames + 1] = { ms = ms, px = px }
    total_ms = total_ms + ms
  end
  if #frames == 0 or total_ms <= 0 then return nil end
  return {
    fps = fps,
    loop = loop,
    frames = frames,
    total_ms = total_ms,
  }
end

local function rebuild_matrix_animations()
  state.matrix_custom_anims = {}
  state.matrix_custom_by_name = {}
  state.matrix_custom_list = {}
  state.matrix_anim_errors = 0
  local rows = cfg("matrix_animations", nil)
  if type(rows) ~= "table" then return end
  for i = 1, #rows do
    local row = rows[i]
    if type(row) == "table" then
      local enabled = row.enabled
      if enabled == nil then enabled = true end
      if type(enabled) == "string" then enabled = enabled == "true" or enabled == "1" end
      if enabled then
        local trig = normalize_matrix_trigger(row.trigger)
        local nm = trim(tostring(row.name or ""))
        local anim = parse_custom_animation(row.data, row.fps, row.loop)
        if anim then
          anim.name = nm ~= "" and nm or trig
          anim.trigger = trig
          state.matrix_custom_list[#state.matrix_custom_list + 1] = anim
          if trig ~= "" and not state.matrix_custom_anims[trig] then
            state.matrix_custom_anims[trig] = anim
          end
          if nm ~= "" then
            state.matrix_custom_by_name[jarvis.norm(nm)] = anim
          end
        elseif trim(tostring(row.data or "")) ~= "" then
          state.matrix_anim_errors = state.matrix_anim_errors + 1
        end
      end
    end
  end
end

local function render_custom_animation(cr, cg, cb, anim, elapsed_ms)
  local pos = elapsed_ms
  if anim.loop then
    pos = pos % anim.total_ms
  elseif pos >= anim.total_ms then
    pos = anim.total_ms - 1
  end
  if pos < 0 then pos = 0 end
  local acc = 0
  local chosen = anim.frames[#anim.frames]
  for i = 1, #anim.frames do
    local fr = anim.frames[i]
    acc = acc + fr.ms
    if pos < acc then
      chosen = fr
      break
    end
  end
  local px = chosen.px
  for i = 1, #px do
    local e = px[i]
    local idx = e[1]
    cr[idx], cg[idx], cb[idx] = e[2], e[3], e[4]
  end
end

local function is_matrix_target(t)
  if not t then return false end
  local wanted = trim(tostring(cfg("matrix_strip", "") or ""))
  if wanted ~= "" then
    return jarvis.norm(t.name or "") == jarvis.norm(wanted)
  end
  return t.led_count == MATRIX_N
end

local function matrix_targets()
  local out = {}
  for i = 1, #state.targets do
    local t = state.targets[i]
    if is_matrix_target(t) then
      out[#out + 1] = t
    end
  end
  return out
end

local function matrix_xy_to_idx(x, y, wiring, flip_y)
  local ry = flip_y and (MATRIX_H - 1 - y) or y
  local rx = x
  if wiring == "Змейка (сначала вправо)" then
    if ry % 2 == 1 then rx = MATRIX_W - 1 - x end
  elseif wiring == "Змейка (сначала влево)" then
    if ry % 2 == 0 then rx = MATRIX_W - 1 - x end
  elseif wiring == "Построчно (справа налево)" then
    rx = MATRIX_W - 1 - x
  end
  return ry * MATRIX_W + rx + 1
end

local function new_canvas()
  local r, g, b = {}, {}, {}
  for i = 1, MATRIX_N do
    r[i], g[i], b[i] = 0, 0, 0
  end
  return r, g, b
end

local function c_px(cr, cg, cb, x, y, r, g, b)
  x = math.floor(x + 0.5)
  y = math.floor(y + 0.5)
  if x < 0 or x >= MATRIX_W or y < 0 or y >= MATRIX_H then return end
  local idx = y * MATRIX_W + x + 1
  cr[idx] = clamp(r, 0, 255)
  cg[idx] = clamp(g, 0, 255)
  cb[idx] = clamp(b, 0, 255)
end

local function c_add(cr, cg, cb, x, y, r, g, b)
  x = math.floor(x + 0.5)
  y = math.floor(y + 0.5)
  if x < 0 or x >= MATRIX_W or y < 0 or y >= MATRIX_H then return end
  local idx = y * MATRIX_W + x + 1
  cr[idx] = clamp(cr[idx] + r, 0, 255)
  cg[idx] = clamp(cg[idx] + g, 0, 255)
  cb[idx] = clamp(cb[idx] + b, 0, 255)
end

local function c_rect(cr, cg, cb, x0, y0, x1, y1, r, g, b)
  for y = y0, y1 do
    for x = x0, x1 do
      c_px(cr, cg, cb, x, y, r, g, b)
    end
  end
end

local function c_circle(cr, cg, cb, cx, cy, rad, r, g, b)
  local r2 = rad * rad
  for y = math.max(0, math.floor(cy - rad)), math.min(15, math.ceil(cy + rad)) do
    for x = math.max(0, math.floor(cx - rad)), math.min(15, math.ceil(cx + rad)) do
      local dx, dy = x - cx, y - cy
      if dx * dx + dy * dy <= r2 then
        c_px(cr, cg, cb, x, y, r, g, b)
      end
    end
  end
end

local function c_bmp(cr, cg, cb, ox, oy, rows, r, g, b)
  for ry = 1, #rows do
    local s = rows[ry]
    for rx = 1, #s do
      if s:sub(rx, rx) ~= "." and s:sub(rx, rx) ~= " " then
        c_px(cr, cg, cb, ox + rx - 1, oy + ry - 1, r, g, b)
      end
    end
  end
end

local function c_eye_pair(cr, cg, cb, ey, h, dx, r, g, b)
  dx = math.floor(dx + 0.5)
  local y0 = math.floor(ey - h / 2 + 0.5)
  local y1 = y0 + math.max(1, math.floor(h + 0.5)) - 1
  c_rect(cr, cg, cb, 2 + dx, y0, 5 + dx, y1, r, g, b)
  c_rect(cr, cg, cb, 10 + dx, y0, 13 + dx, y1, r, g, b)
end

local function send_matrix_frame(target, cr, cg, cb)
  local host = target.host
  local port = target.udp_port or 21324
  local timeout = math.floor(cfg_num("udp_timeout", 2, 1, 10))
  local use_gamma = cfg_bool("gamma", true)
  local bri = cfg_num("matrix_brightness", 70, 5, 100) / 100.0
  local wiring = tostring(cfg("matrix_wiring", "Змейка (сначала вправо)") or "Змейка (сначала вправо)")
  local flip_y = cfg_bool("matrix_flip_y", false)
  local count = math.min(MATRIX_N, target.led_count or MATRIX_N)
  local mapped_r, mapped_g, mapped_b = {}, {}, {}
  for y = 0, MATRIX_H - 1 do
    for x = 0, MATRIX_W - 1 do
      local src = y * MATRIX_W + x + 1
      local dst = matrix_xy_to_idx(x, y, wiring, flip_y)
      mapped_r[dst] = cr[src]
      mapped_g[dst] = cg[src]
      mapped_b[dst] = cb[src]
    end
  end
  local buf = { CHAR[2], CHAR[timeout] }
  local n = 2
  for i = 1, count do
    local r = clamp(math.floor((mapped_r[i] or 0) * bri + 0.5), 0, 255)
    local g = clamp(math.floor((mapped_g[i] or 0) * bri + 0.5), 0, 255)
    local b = clamp(math.floor((mapped_b[i] or 0) * bri + 0.5), 0, 255)
    if use_gamma then
      r, g, b = GAMMA[r], GAMMA[g], GAMMA[b]
    end
    buf[n + 1] = CHAR[r]
    buf[n + 2] = CHAR[g]
    buf[n + 3] = CHAR[b]
    n = n + 3
  end
  local ok, sent = pcall(jarvis.udp.send, host, port, table.concat(buf))
  if not ok then
    state.last_udp_err = tostring(sent)
    return false
  end
  state.last_udp_err = nil
  return true
end

local BMP_HEART = {
  ".#.#.",
  "#####",
  "#####",
  ".###.",
  "..#..",
}

local BMP_Z = {
  "###",
  "..#",
  ".#.",
  "#..",
  "###",
}

local function render_matrix_mood(cr, cg, cb, mood, t)
  local blink = (t % 3.2) > 3.02
  if mood == "happy" then
    local bob = math.sin(t * 5.0) * 0.6
    c_bmp(cr, cg, cb, 2, 4 + math.floor(bob + 0.5), { ".###.", "#...#" }, 40, 240, 170)
    c_bmp(cr, cg, cb, 9, 4 + math.floor(bob + 0.5), { ".###.", "#...#" }, 40, 240, 170)
    c_rect(cr, cg, cb, 1, 7, 2, 8, 255, 90, 120)
    c_rect(cr, cg, cb, 13, 7, 14, 8, 255, 90, 120)
    c_bmp(cr, cg, cb, 3, 10, { "#........#", ".#......#.", "..######.." }, 255, 220, 80)
  elseif mood == "love" then
    local pulse = math.sin(t * 6.5) > 0 and 0 or 1
    c_bmp(cr, cg, cb, 1, 3 + pulse, BMP_HEART, 255, 40, 95)
    c_bmp(cr, cg, cb, 10, 3 + (1 - pulse), BMP_HEART, 255, 60, 120)
    c_bmp(cr, cg, cb, 4, 10, { "#......#", ".#....#.", "..####.." }, 255, 130, 170)
  elseif mood == "laugh" then
    local hop = math.floor(math.abs(math.sin(t * 9.0)) * 1.4)
    c_bmp(cr, cg, cb, 2, 3 - hop, { "#..", ".#.", "#.." }, 255, 225, 60)
    c_bmp(cr, cg, cb, 11, 3 - hop, { "..#", ".#.", "..#" }, 255, 225, 60)
    c_bmp(cr, cg, cb, 3, 9 - hop, { "##########", "#........#", ".########.", "..######.." }, 255, 120, 40)
    c_rect(cr, cg, cb, 5, 10 - hop, 10, 10 - hop, 255, 235, 200)
  elseif mood == "angry" then
    local drop = math.sin(t * 8.0) > 0.3 and 1 or 0
    for i = 0, 4 do
      c_px(cr, cg, cb, 1 + i, 2 + drop + math.floor(i / 2), 255, 40, 20)
      c_px(cr, cg, cb, 14 - i, 2 + drop + math.floor(i / 2), 255, 40, 20)
    end
    c_eye_pair(cr, cg, cb, 6, 3, 0, 255, 65, 30)
    c_bmp(cr, cg, cb, 3, 11, { "..######..", ".#......#.", "#........#" }, 255, 60, 30)
  elseif mood == "sad" then
    c_eye_pair(cr, cg, cb, 5, blink and 1 or 3, 0, 70, 150, 255)
    c_bmp(cr, cg, cb, 2, 3, { "..###", "##..." }, 90, 170, 255)
    c_bmp(cr, cg, cb, 9, 3, { "###..", "...##" }, 90, 170, 255)
    c_bmp(cr, cg, cb, 3, 11, { "..######..", ".#......#." }, 80, 160, 255)
    local tear_y = 7 + math.floor((t * 3.5) % 8)
    c_rect(cr, cg, cb, 12, tear_y, 12, math.min(15, tear_y + 1), 60, 230, 255)
  elseif mood == "surprised" then
    local p = 2.0 + math.sin(t * 6.0) * 0.45
    c_circle(cr, cg, cb, 4, 5, p, 255, 225, 80)
    c_circle(cr, cg, cb, 11, 5, p, 255, 225, 80)
    c_px(cr, cg, cb, 4, 5, 20, 20, 40)
    c_px(cr, cg, cb, 11, 5, 20, 20, 40)
    c_circle(cr, cg, cb, 7.5, 11.5, 1.6 + math.sin(t * 5.0) * 0.3, 255, 150, 60)
  elseif mood == "kind" then
    local glow = 0.75 + 0.25 * math.sin(t * 2.5)
    c_bmp(cr, cg, cb, 2, 4, { ".###.", "#...#" }, 255 * glow, 210 * glow, 95 * glow)
    c_bmp(cr, cg, cb, 9, 4, { ".###.", "#...#" }, 255 * glow, 210 * glow, 95 * glow)
    c_rect(cr, cg, cb, 1, 7, 2, 8, 255, 120, 140)
    c_rect(cr, cg, cb, 13, 7, 14, 8, 255, 120, 140)
    c_bmp(cr, cg, cb, 4, 10, { "#......#", ".######." }, 255, 210, 100)
  elseif mood == "meh" then
    local glance = math.sin(t * 1.4) > 0.55 and 1 or (math.sin(t * 1.4) < -0.55 and -1 or 0)
    c_rect(cr, cg, cb, 2 + glance, 5, 5 + glance, 6, 150, 180, 210)
    c_rect(cr, cg, cb, 10 + glance, 5, 13 + glance, 6, 150, 180, 210)
    c_rect(cr, cg, cb, 4, 11, 11, 11, 140, 165, 195)
  elseif mood == "sleepy" then
    local breathe = math.sin(t * 1.6) * 0.5
    c_rect(cr, cg, cb, 2, 6 + math.floor(breathe + 0.5), 5, 6 + math.floor(breathe + 0.5), 110, 130, 240)
    c_rect(cr, cg, cb, 10, 6 + math.floor(breathe + 0.5), 13, 6 + math.floor(breathe + 0.5), 110, 130, 240)
    c_rect(cr, cg, cb, 6, 11, 9, 11, 90, 110, 210)
    local zy = 8 - math.floor((t * 2.2) % 8)
    c_bmp(cr, cg, cb, 12, zy, BMP_Z, 120, 180, 255)
  end
end

local function render_matrix_dialog(cr, cg, cb, mode, t)
  local blink = (t % 3.8) > 3.64
  if mode == "listening" then
    local p = 0.55 + 0.45 * math.sin(t * 7.0)
    for i = 0, 15 do
      c_px(cr, cg, cb, i, 0, 0, 190 * p, 255 * p)
      c_px(cr, cg, cb, i, 15, 0, 190 * p, 255 * p)
    end
    c_eye_pair(cr, cg, cb, 7, blink and 1 or 5, 0, 40, 235, 255)
    c_rect(cr, cg, cb, 6, 12, 9, 12, 40, 200, 255)
  elseif mode == "thinking" then
    local look = math.sin(t * 2.6) * 1.3
    c_eye_pair(cr, cg, cb, 5, blink and 1 or 4, look, 100, 180, 255)
    for k = 0, 2 do
      local ph = (t * 4.5 - k * 0.9) % 3.0
      local lift = ph < 1.0 and math.floor(math.sin(ph * math.pi) * 2.0) or 0
      c_rect(cr, cg, cb, 4 + k * 3, 12 - lift, 5 + k * 3, 13 - lift, 255, 195, 65)
    end
  elseif mode == "speaking" then
    c_eye_pair(cr, cg, cb, 5, blink and 1 or 4, 0, 60, 240, 200)
    for x = 3, 12 do
      local h = 1 + math.floor(math.abs(math.sin(t * 11.0 + x * 0.75)) * 3.0)
      local y0 = 11 - math.floor(h / 2)
      local y1 = math.min(14, y0 + h - 1)
      c_rect(cr, cg, cb, x, y0, x, y1, 30, 225, 255)
    end
  else
    -- Calm idle eyes with subtle random-like glance
    local glance = math.sin(t * 0.55) > 0.7 and 1 or (math.sin(t * 0.55) < -0.7 and -1 or 0)
    c_eye_pair(cr, cg, cb, 7, blink and 1 or 4, glance, 25, 155, 210)
  end
end

local function render_matrix_lamp(cr, cg, cb, lamp, t)
  if lamp == "night" then
    local breathe = 0.8 + 0.2 * math.sin(t * 0.9)
    for y = 0, 15 do
      for x = 0, 15 do
        local d = math.sqrt((x - 7.5)^2 + (y - 7.5)^2) / 10.6
        local v = clamp((1.0 - d * 0.55) * breathe, 0, 1)
        c_px(cr, cg, cb, x, y, 255 * v, 145 * v, 42 * v)
      end
    end
  elseif lamp == "lava" then
    local bx1, by1 = 7.5 + math.sin(t * 0.7) * 4.2, 7.5 + math.cos(t * 0.55) * 5.2
    local bx2, by2 = 7.5 + math.cos(t * 0.5) * 4.5, 7.5 + math.sin(t * 0.65) * 4.8
    local bx3, by3 = 7.5 + math.sin(t * 0.9 + 1.8) * 3.5, 7.5 + math.sin(t * 0.4 + 0.6) * 5.5
    for y = 0, 15 do
      for x = 0, 15 do
        local f = 10.0 / ((x - bx1)^2 + (y - by1)^2 + 4.0)
                + 9.0  / ((x - bx2)^2 + (y - by2)^2 + 4.5)
                + 7.5  / ((x - bx3)^2 + (y - by3)^2 + 4.0)
        if f > 0.7 then
          local k = clamp((f - 0.7) * 1.4, 0, 1)
          c_px(cr, cg, cb, x, y, lerp(190, 255, k), lerp(20, 175, k), lerp(35, 30, k))
        else
          local bg = clamp(f * 0.35, 0, 0.25)
          c_px(cr, cg, cb, x, y, 110 * bg, 10 * bg, 70 * bg)
        end
      end
    end
  elseif lamp == "candle" then
    local sway = math.sin(t * 4.3) * 0.9 + math.sin(t * 9.7) * 0.4
    local flick = 0.84 + 0.16 * math.sin(t * 13.0) * math.cos(t * 7.1)
    for y = 0, 15 do
      for x = 0, 15 do
        local dy = (15 - y)
        local cx = 7.5 + sway * (dy / 14.0)
        local width = math.max(1.0, 4.8 - dy * 0.26)
        local d = math.abs(x - cx) / width
        local v = clamp((1.0 - d * d) * (1.0 - dy / 17.5) * flick, 0, 1)
        if v > 0.05 then
          c_px(cr, cg, cb, x, y, 255 * v, (v * v * 210), (v * v * v * 90))
        end
      end
    end
  end
end

local function matrix_desired_state()
  if not cfg_bool("matrix_enabled", false) then return nil, nil end
  local now = jarvis.now()
  if state.matrix_mood and now < state.matrix_mood_until then
    return "mood", state.matrix_mood
  end
  if state.matrix_mood and now >= state.matrix_mood_until then
    state.matrix_mood = nil
  end
  if state.matrix_demo_until > 0 then
    if now < state.matrix_demo_until then
      local idx = (math.floor((state.matrix_demo_until - now) / 2500)) % #MATRIX_MOOD_ORDER
      local m = MATRIX_MOOD_ORDER[#MATRIX_MOOD_ORDER - idx]
      return "mood", m
    end
    state.matrix_demo_until = 0
  end
  if state.matrix_custom_active then
    if state.matrix_custom_until == 0 or now < state.matrix_custom_until then
      return "custom", state.matrix_custom_active.name or "custom"
    end
    state.matrix_custom_active = nil
    state.matrix_custom_until = 0
  end
  if state.matrix_dialog and cfg_bool("matrix_follow_dialog", true) then
    return "dialog", state.matrix_dialog
  end
  if state.matrix_lamp and cfg_bool("matrix_follow_lamp", true) then
    return "lamp", state.matrix_lamp
  end
  local idle_mode = tostring(cfg("matrix_idle_mode", "Выкл (отдать WLED)") or "")
  if idle_mode == "Спокойные глаза" then
    return "dialog", "idle"
  elseif idle_mode ~= "" and idle_mode ~= "Выкл (отдать WLED)" then
    local anim = state.matrix_custom_by_name[jarvis.norm(idle_mode)]
    if anim then
      return "idle_custom", anim.name or idle_mode
    end
  end
  return nil, nil
end

local function stop_matrix()
  if state.matrix_timer then
    pcall(jarvis.timers.cancel, state.matrix_timer)
    state.matrix_timer = nil
  end
  state.matrix_active = false
end

local function matrix_tick()
  local kind, val = matrix_desired_state()
  if not kind then
    stop_matrix()
    return
  end
  local targets = matrix_targets()
  if #targets == 0 then
    stop_matrix()
    return
  end
  local now = jarvis.now()
  local key = tostring(kind) .. ":" .. tostring(val)
  if key ~= state.matrix_last_key then
    state.matrix_last_key = key
    state.matrix_anim_started_at = now
  end
  local elapsed_ms = now - state.matrix_anim_started_at
  local t = (now - state.matrix_t0) / 1000.0
  local cr, cg, cb = new_canvas()
  local custom = (kind == "custom" and state.matrix_custom_active)
    or (kind == "idle_custom" and state.matrix_custom_by_name[jarvis.norm(tostring(val or ""))])
    or state.matrix_custom_anims[val]
  if custom then
    render_custom_animation(cr, cg, cb, custom, elapsed_ms)
  elseif kind == "mood" then
    render_matrix_mood(cr, cg, cb, val, t)
  elseif kind == "dialog" then
    render_matrix_dialog(cr, cg, cb, val, t)
  elseif kind == "lamp" then
    render_matrix_lamp(cr, cg, cb, val, t)
  end
  for i = 1, #targets do
    send_matrix_frame(targets[i], cr, cg, cb)
  end
end

local function sync_matrix_timer()
  local kind = matrix_desired_state()
  local targets = matrix_targets()
  if not kind or #targets == 0 then
    stop_matrix()
    return
  end
  if not state.matrix_timer then
    state.matrix_t0 = jarvis.now()
    state.matrix_active = true
    state.matrix_timer = jarvis.timers.every(33, matrix_tick)
  end
  matrix_tick()
end

local function show_matrix_mood(mood, seconds)
  if not MATRIX_MOODS[mood] then return false end
  state.matrix_mood = mood
  state.matrix_mood_until = jarvis.now() + clamp(tonumber(seconds) or 5, 1, 30) * 1000
  sync_matrix_timer()
  return true
end

local function start_matrix_demo()
  state.matrix_demo_until = jarvis.now() + (#MATRIX_MOOD_ORDER * 2500)
  state.matrix_mood = nil
  sync_matrix_timer()
end

local function play_custom_animation(anim, seconds)
  if not anim then return false end
  state.matrix_mood = nil
  state.matrix_demo_until = 0
  state.matrix_custom_active = anim
  local sec = tonumber(seconds)
  state.matrix_custom_until = (sec and sec > 0) and (jarvis.now() + clamp(sec, 1, 3600) * 1000) or 0
  state.matrix_last_key = ""
  sync_matrix_timer()
  return true
end

local function handle_matrix_command(t)
  if not cfg_bool("matrix_enabled", false) then return nil end
  local is_stop = (t:find("выключ", 1, true) or t:find("стоп", 1, true) or t:find("останов", 1, true) or t:find("убер", 1, true))
    and (t:find("анимац", 1, true) or t:find("матриц", 1, true))
  if is_stop then
    state.matrix_custom_active = nil
    state.matrix_custom_until = 0
    state.matrix_demo_until = 0
    state.matrix_mood = nil
    state.matrix_lamp = nil
    stop_matrix()
    return "Анимация на матрице остановлена."
  end
  local wants_play = t:find("покаж", 1, true) or t:find("включ", 1, true) or t:find("запуст", 1, true)
    or t:find("анимац", 1, true) or t:find("матриц", 1, true)
  if not wants_play then return nil end
  local best, best_len = nil, 0
  for key, anim in pairs(state.matrix_custom_by_name) do
    if #key >= 3 and t:find(key, 1, true) and #key > best_len then
      best, best_len = anim, #key
    end
  end
  if not best then return nil end
  if #matrix_targets() == 0 then
    return "Не найдена матрица на 256 диодов."
  end
  play_custom_animation(best, nil)
  return "Показываю анимацию «" .. tostring(best.name) .. "»."
end

local function music_tick()
  if not state.music_active then return end
  if #state.targets == 0 then
    stop_music("Укажите IP WLED")
    return
  end
  local interval = cfg_num("music_interval_ms", 40, 33, 120)
  local dt = interval / 1000.0
  local ok, spec = pcall(jarvis.music.spectrum)
  if not ok then
    spec = nil
  end

  -- Check auto-stop when auto-started and playback ended (keep running while mix has audio)
  if state.auto_started and spec and not spec.playing then
    local track_playing = type(spec.track) == "table" and spec.track.playing == true
    local mix_audio = spec.available == true and (tonumber(spec.level) or 0) > 0.02
    if not track_playing and not mix_audio then
      stop_music()
      return
    end
  end

  local max_leds = 0
  for i = 1, #state.targets do
    if state.targets[i].led_count > max_leds then
      max_leds = state.targets[i].led_count
    end
  end
  if max_leds <= 0 then max_leds = 60 end

  local r_arr, g_arr, b_arr = render_frame(max_leds, spec, dt)
  for i = 1, #state.targets do
    local t = state.targets[i]
    if not (state.matrix_active and is_matrix_target(t)) then
      send_udp_frame(t, r_arr, g_arr, b_arr, t.led_count)
    end
  end

  state.frame_count = state.frame_count + 1
  local now = jarvis.now()
  if now - state.last_status_ts > 2500 then
    state.last_status_ts = now
    update_status()
  end
end

local function start_music(is_auto)
  if #state.targets == 0 then
    return false, "IP адрес WLED не задан"
  end
  if cfg_bool("restore_after_music", true) and not is_auto then
    pcall(function() post_state_all('{"on":true}') end)
  end
  if state.music_timer then
    pcall(jarvis.timers.cancel, state.music_timer)
    state.music_timer = nil
  end
  state.music_active = true
  state.auto_started = is_auto == true
  state.last_beat_count = -1
  state.last_udp_err = nil
  state.last_status_ts = 0

  local interval = math.floor(cfg_num("music_interval_ms", 40, 33, 120))
  local id = jarvis.timers.every(interval, music_tick)
  state.music_timer = id
  music_tick()
  update_status()
  return true, nil
end

local function ensure_watcher()
  if state.watch_timer then
    pcall(jarvis.timers.cancel, state.watch_timer)
    state.watch_timer = nil
  end
  if not cfg_bool("music_auto", false) then return end
  state.watch_timer = jarvis.timers.every(1200, function()
    if not cfg_bool("music_auto", false) then return end
    local ok, spec = pcall(jarvis.music.spectrum)
    if not ok or type(spec) ~= "table" then return end
    local playing = spec.playing == true
      or (type(spec.track) == "table" and spec.track.playing == true)
      or (spec.available == true and (tonumber(spec.level) or 0) > 0.03)
    if playing and not state.music_active then
      start_music(true)
    elseif not playing and state.music_active and state.auto_started then
      stop_music()
    end
  end)
end

local function cycle_music_mode(step)
  step = step or 1
  local cur = current_mode()
  local idx = 1
  for i = 1, #MODE_ORDER do
    if MODE_ORDER[i] == cur then idx = i; break end
  end
  local next_idx = ((idx - 1 + step) % #MODE_ORDER) + 1
  local next_mode = MODE_ORDER[next_idx]
  state.last_mode_override = next_mode
  save_cache()
  if not state.music_active then
    start_music(false)
  else
    update_status()
  end
  return next_mode
end

local function cycle_music_palette(step)
  step = step or 1
  local cur = current_palette()
  local idx = 1
  for i = 1, #PALETTE_ORDER do
    if PALETTE_ORDER[i] == cur then idx = i; break end
  end
  local next_idx = ((idx - 1 + step) % #PALETTE_ORDER) + 1
  local next_pal = PALETTE_ORDER[next_idx]
  state.last_palette_override = next_pal
  save_cache()
  if not state.music_active then
    start_music(false)
  else
    update_status()
  end
  return next_pal
end

-- =========================================================================
-- Russian Voice Command Parsing
-- =========================================================================

local function extract_number(text)
  local n = text:match("(%d+)")
  if n then return tonumber(n) end
  local words = {
    { "ноль", 0 }, { "один", 1 }, { "перв", 1 }, { "два", 2 }, { "втор", 2 },
    { "три", 3 }, { "трет", 3 }, { "четыр", 4 }, { "пят", 5 }, { "шест", 6 },
    { "сем", 7 }, { "восем", 8 }, { "девят", 9 }, { "десят", 10 },
    { "пятнадцат", 15 }, { "двадцат", 20 }, { "тридцат", 30 }, { "сорок", 40 },
    { "пятьдесят", 50 }, { "полтин", 50 }, { "шестьдесят", 60 }, { "семьдесят", 70 },
    { "восемьдесят", 80 }, { "девяносто", 90 }, { "сто", 100 },
    { "полчас", 30 }, { "час", 60 },
  }
  for i = 1, #words do
    if text:find(words[i][1], 1, true) then
      return words[i][2]
    end
  end
  return nil
end

local function mentions_strip(t)
  return t:find("лент", 1, true)
    or t:find("wled", 1, true)
    or t:find("влед", 1, true)
    or t:find("подсветк", 1, true)
    or t:find("гирлянд", 1, true)
    or t:find("диод", 1, true)
    or t:find("светомузык", 1, true)
    or t:find("цветомузык", 1, true)
end

local function handle_music_command(t)
  local is_music = t:find("светомузык", 1, true) or t:find("цветомузык", 1, true) or t:find("музык", 1, true) and mentions_strip(t)
  if not is_music then return nil end

  if t:find("выключ", 1, true) or t:find("останов", 1, true) or t:find("стоп", 1, true) or t:find("отключ", 1, true) then
    stop_music()
    return "Светомузыка выключена"
  end

  if t:find("предыдущ", 1, true) or t:find("назад", 1, true) or t:find("прошл", 1, true) then
    local m = cycle_music_mode(-1)
    return "Режим светомузыки: " .. (MODE_LABELS[m] or m)
  end

  if t:find("следующ", 1, true) and t:find("палитр", 1, true) or t:find("смени палитр", 1, true) or t:find("поменяй палитр", 1, true) then
    local p = cycle_music_palette(1)
    return "Палитра светомузыки: " .. (PALETTE_LABELS[p] or p)
  end

  if t:find("следующ", 1, true) or t:find("поменяй режим", 1, true) or t:find("смени режим", 1, true) then
    local m = cycle_music_mode(1)
    return "Режим светомузыки: " .. (MODE_LABELS[m] or m)
  end

  if t:find("чувствительн", 1, true) then
    local cur = current_sensitivity()
    if t:find("больше", 1, true) or t:find("выше", 1, true) or t:find("прибав", 1, true) then
      cur = clamp(cur + 0.25, 0.25, 2.5)
    elseif t:find("меньше", 1, true) or t:find("ниже", 1, true) or t:find("убав", 1, true) then
      cur = clamp(cur - 0.25, 0.25, 2.5)
    else
      local pct = extract_number(t)
      if pct then cur = clamp(pct / 100.0, 0.25, 2.5) end
    end
    state.last_sens_override = cur
    save_cache()
    return "Чувствительность светомузыки " .. tostring(math.floor(cur * 100 + 0.5)) .. " процентов"
  end

  -- Mode selection
  local picked_mode = nil
  if t:find("эквалайзер", 1, true) then picked_mode = "eq_center"
  elseif t:find("спектр", 1, true) or t:find("столбик", 1, true) then picked_mode = "eq_bars"
  elseif t:find("бас", 1, true) or t:find("пульс", 1, true) or t:find("бочк", 1, true) then picked_mode = "bass_pulse"
  elseif t:find("волн", 1, true) then picked_mode = "wave"
  elseif t:find("vu", 1, true) or t:find("шкал", 1, true) or t:find("индикатор", 1, true) then picked_mode = "vu_meter"
  elseif t:find("искр", 1, true) or t:find("салют", 1, true) then picked_mode = "sparkle_beat"
  elseif t:find("стробоскоп", 1, true) or t:find("клуб", 1, true) then picked_mode = "strobe_beat"
  elseif t:find("сиян", 1, true) or t:find("аврор", 1, true) then picked_mode = "aurora_sound"
  elseif t:find("обложк", 1, true) or t:find("перелив", 1, true) then picked_mode = "cover_flow"
  elseif t:find("кольц", 1, true) or t:find("зеркал", 1, true) then picked_mode = "ring_mirror"
  end

  if picked_mode then
    state.last_mode_override = picked_mode
  end

  -- Palette selection for music mode
  if t:find("палитр", 1, true) or t:find("радуг", 1, true) or t:find("кибер", 1, true) or t:find("огон", 1, true) or t:find("океан", 1, true) or t:find("закат", 1, true) then
    if t:find("обложк", 1, true) then state.last_palette_override = "cover"
    elseif t:find("радуг", 1, true) then state.last_palette_override = "rainbow"
    elseif t:find("кибер", 1, true) then state.last_palette_override = "cyber"
    elseif t:find("огон", 1, true) then state.last_palette_override = "fire"
    elseif t:find("океан", 1, true) then state.last_palette_override = "ocean"
    elseif t:find("аврор", 1, true) then state.last_palette_override = "aurora"
    elseif t:find("закат", 1, true) then state.last_palette_override = "sunset"
    end
  end

  save_cache()
  local ok, err = start_music(false)
  if not ok then
    return "Не удалось запустить светомузыку: " .. tostring(err)
  end
  local mlabel = MODE_LABELS[current_mode()] or current_mode()
  local note = ""
  local sok, spec = pcall(jarvis.music.spectrum)
  if sok and type(spec) == "table" and spec.available == false then
    note = ", без спектра на этой модели"
  end
  return "Светомузыка включена, режим " .. mlabel .. note
end

local function handle_command(raw_text)
  local t = jarvis.norm(tostring(raw_text or ""))
  if t == "" then return nil end

  -- 1. Music sync commands (don't require saying "ленту" if "светомузыка" is mentioned)
  local mr = handle_music_command(t)
  if mr then return mr end

  -- 1b. Standalone 16x16 matrix animations by custom name
  local xr = handle_matrix_command(t)
  if xr then return xr end

  -- 1c. WLED MultiRelay commands (works when "реле" is mentioned)
  local rr = handle_relay_command(t)
  if rr then return rr end

  -- 2. All other commands must mention the strip / WLED / backlight / garland
  if not mentions_strip(t) then
    return nil
  end

  local only = find_target_in_text(t)
  local seg_target = only or state.targets[1]
  local seg = seg_target and find_segment_in_text(seg_target, t) or nil
  local seg_id = seg and seg.id or nil
  return with_target_and_seg(only, seg_id, function()

  -- Status / check
  if t:find("статус", 1, true) or t:find("состояни", 1, true) or t:find("проверь", 1, true) then
    local ok, err = sync_wled_info()
    if not ok then return "Лента WLED не отвечает: " .. tostring(err) end
    local on_txt = (state.wled_state and state.wled_state.on) and "включена" or "выключена"
    local bri = state.wled_state and math.floor((tonumber(state.wled_state.bri) or 0) * 100 / 255 + 0.5) or 0
    local lc = state.targets[1] and state.targets[1].led_count or 0
    local mtxt = state.music_active and (", светомузыка: " .. (MODE_LABELS[current_mode()] or current_mode())) or ""
    return string.format("Лента %s, яркость %d процентов, %d светодиодов%s", on_txt, bri, lc, mtxt)
  end

  -- Sleep timer / nightlight
  if t:find("через", 1, true) and t:find("выключ", 1, true) or t:find("ночник", 1, true) then
    if t:find("отмен", 1, true) then
      local ok, err = set_nightlight(0)
      return ok and "Таймер ленты отменён" or ("Ошибка: " .. tostring(err))
    end
    local num = extract_number(t)
    if num then
      if t:find("час", 1, true) and not t:find("полчас", 1, true) and num <= 4 then
        num = num * 60
      end
      local ok, err = set_nightlight(num)
      return ok and ("Выключу ленту через " .. tostring(num) .. " минут") or ("Ошибка: " .. tostring(err))
    end
  end

  -- Preset
  if t:find("пресет", 1, true) then
    local num = extract_number(t)
    if num and num >= 1 then
      if state.music_active then stop_music() end
      local ok, err = set_preset(num)
      return ok and ("Включил пресет " .. tostring(num)) or ("Не удалось включить пресет: " .. tostring(err))
    end
  end

  -- Brightness
  if t:find("ярк", 1, true) or t:find("поярче", 1, true) or t:find("потемн", 1, true) or t:find("потише", 1, true) or t:find("тускл", 1, true) then
    if t:find("макс", 1, true) or t:find("полн", 1, true) then
      local ok, err = set_brightness_pct(100)
      return ok and "Яркость ленты сто процентов" or ("Ошибка: " .. tostring(err))
    elseif t:find("мин", 1, true) then
      local ok, err = set_brightness_pct(10)
      return ok and "Минимальная яркость ленты" or ("Ошибка: " .. tostring(err))
    end
    local pct = extract_number(t)
    if pct then
      local ok, err, applied = set_brightness_pct(pct)
      return ok and ("Яркость ленты " .. tostring(applied) .. " процентов") or ("Ошибка: " .. tostring(err))
    end
    -- Relative brightness
    local cur = state.wled_state and tonumber(state.wled_state.bri) or 128
    local cur_pct = math.floor(cur * 100 / 255 + 0.5)
    if t:find("поярче", 1, true) or t:find("больше", 1, true) or t:find("прибав", 1, true) or t:find("выше", 1, true) then
      local ok, err, applied = set_brightness_pct(cur_pct + 20)
      return ok and ("Яркость ленты " .. tostring(applied) .. " процентов") or ("Ошибка: " .. tostring(err))
    elseif t:find("потемн", 1, true) or t:find("потише", 1, true) or t:find("меньше", 1, true) or t:find("убав", 1, true) or t:find("тускл", 1, true) or t:find("ниже", 1, true) then
      local ok, err, applied = set_brightness_pct(cur_pct - 20)
      return ok and ("Яркость ленты " .. tostring(applied) .. " процентов") or ("Ошибка: " .. tostring(err))
    end
  end

  -- Effect speed / intensity
  if t:find("быстрее", 1, true) or t:find("медленнее", 1, true) or t:find("скорост", 1, true) then
    local seg = state.wled_state and state.wled_state.seg and state.wled_state.seg[1]
    local sx = seg and tonumber(seg.sx) or 128
    local num = extract_number(t)
    if num then
      sx = clamp(math.floor(num * 255 / 100 + 0.5), 0, 255)
    elseif t:find("быстрее", 1, true) then
      sx = clamp(sx + 40, 0, 255)
    else
      sx = clamp(sx - 40, 0, 255)
    end
    local ok, err = post_state_all(string.format('{"seg":[{"sx":%d}]}', sx))
    return ok and "Готово, скорость обновлена" or ("Ошибка: " .. tostring(err))
  end

  -- Power off
  if t:find("выключ", 1, true) or t:find("погас", 1, true) or t:find("отключ", 1, true) or t:find("убери", 1, true) then
    if state.music_active then stop_music() end
    local ok, err = set_power(false)
    return ok and "Лента выключена" or ("Не удалось выключить ленту: " .. tostring(err))
  end

  -- Effect (check before plain color so "огонь" / "радуга" / "сияние" pick effect!)
  if t:find("эффект", 1, true) or t:find("режим", 1, true) then
    local fx = find_effect_by_name(t)
    if fx then
      if state.music_active then stop_music() end
      local pal = find_palette_by_name(t)
      local ok, err = set_effect(fx.id, pal and pal.id or nil)
      return ok and ("Эффект " .. fx.name) or ("Ошибка: " .. tostring(err))
    end
  end

  -- Palette
  if t:find("палитр", 1, true) then
    local pal = find_palette_by_name(t)
    if pal then
      if state.music_active then stop_music() end
      local ok, err = set_palette(pal.id)
      return ok and ("Палитра " .. pal.name) or ("Ошибка: " .. tostring(err))
    end
  end

  -- Implicit known effect name (e.g. "включи радугу на ленте")
  local fx_hint = find_effect_by_name(t)
  if fx_hint and fx_hint.id ~= 0 then
    -- Only treat as effect if text actually matches an alias or effect name (avoid stealing pure color words)
    local is_alias = false
    for i = 1, #EFFECT_ALIASES do
      local a = EFFECT_ALIASES[i]
      for j = 1, #a.keys do
        if t:find(a.keys[j], 1, true) then is_alias = true; break end
      end
      if is_alias then break end
    end
    if is_alias then
      if state.music_active then stop_music() end
      local ok, err = set_effect(fx_hint.id)
      return ok and ("Включил эффект " .. fx_hint.name) or ("Ошибка: " .. tostring(err))
    end
  end

  -- Solid color
  local rgb = find_color(t)
  if rgb then
    if state.music_active then stop_music() end
    local pct = extract_number(t)
    local ok, err = set_color_rgb(rgb[1], rgb[2], rgb[3], pct)
    return ok and "Цвет ленты обновлён" or ("Ошибка: " .. tostring(err))
  end

  -- Simple power on
  if t:find("включ", 1, true) or t:find("зажг", 1, true) then
    local ok, err = set_power(true)
    return ok and "Лента включена" or ("Не удалось включить ленту: " .. tostring(err))
  end

  return nil
  end)
end

-- =========================================================================
-- AI Tools
-- =========================================================================

local TOOLS = {
  {
    name = "wled_power",
    description = "Включить или выключить светодиодную ленту WLED (одну по имени или все сразу).",
    parameters = {
      type = "object",
      properties = {
        on = { type = "boolean", description = "true — включить, false — выключить" },
        strip = { type = "string", description = "Название ленты из списка (необязательно; если пусто — все ленты)" },
      },
      required = { "on" },
    },
    handler = function(args)
      local on = args and args.on == true
      local only = args and args.strip and find_target_by_name(args.strip) or nil
      if args and args.strip and args.strip ~= "" and not only then
        return "Лента не найдена: " .. tostring(args.strip)
      end
      if not on and not only and state.music_active then stop_music() end
      return with_target(only, function()
        local ok, err = set_power(on)
        if not ok then return "Ошибка WLED: " .. tostring(err) end
        local who = only and ("«" .. only.name .. "» ") or ""
        return on and ("Лента WLED " .. who .. "включена") or ("Лента WLED " .. who .. "выключена")
      end)
    end,
  },
  {
    name = "wled_set",
    description = "Настроить яркость и/или цвет светодиодной ленты WLED (сплошной цвет RGB или HEX).",
    parameters = {
      type = "object",
      properties = {
        brightness = { type = "number", description = "Яркость от 1 до 100 процентов" },
        color = { type = "string", description = "Название цвета (например красный, тёплый белый, бирюзовый) или HEX (#ff8800)" },
        r = { type = "number", description = "Красный 0..255" },
        g = { type = "number", description = "Зелёный 0..255" },
        b = { type = "number", description = "Синий 0..255" },
        strip = { type = "string", description = "Название ленты из списка (необязательно; если пусто — все ленты)" },
      },
    },
    handler = function(args)
      args = args or {}
      local only = args.strip and args.strip ~= "" and find_target_by_name(args.strip) or nil
      if args.strip and args.strip ~= "" and not only then
        return "Лента не найдена: " .. tostring(args.strip)
      end
      if not only and state.music_active then stop_music() end
      return with_target(only, function()
        local bri = tonumber(args.brightness)
        if args.r and args.g and args.b then
          local ok, err = set_color_rgb(tonumber(args.r), tonumber(args.g), tonumber(args.b), bri)
          return ok and "Цвет ленты установлен" or ("Ошибка: " .. tostring(err))
        elseif type(args.color) == "string" and args.color ~= "" then
          if args.color:match("^#?%x%x%x%x%x%x$") then
            local r, g, b = parse_hex_rgb(args.color)
            local ok, err = set_color_rgb(r, g, b, bri)
            return ok and "Цвет ленты установлен" or ("Ошибка: " .. tostring(err))
          end
          local rgb = find_color(jarvis.norm(args.color))
          if rgb then
            local ok, err = set_color_rgb(rgb[1], rgb[2], rgb[3], bri)
            return ok and ("Цвет ленты: " .. args.color) or ("Ошибка: " .. tostring(err))
          end
        end
        if bri then
          local ok, err, applied = set_brightness_pct(bri)
          return ok and ("Яркость ленты: " .. tostring(applied) .. "%") or ("Ошибка: " .. tostring(err))
        end
        return "Укажите яркость или цвет"
      end)
    end,
  },
  {
    name = "wled_effect",
    description = "Включить эффект WLED по названию (на русском или английском) или по ID, при желании с палитрой, скоростью и интенсивностью.",
    parameters = {
      type = "object",
      properties = {
        effect = { type = "string", description = "Название эффекта (например радуга, огонь, северное сияние, метеор, свеча, Fire 2012, Aurora)" },
        effect_id = { type = "number", description = "Числовой ID эффекта WLED" },
        palette = { type = "string", description = "Название палитры (например закат, океан, радуга, Sunset)" },
        speed = { type = "number", description = "Скорость 0..100%" },
        intensity = { type = "number", description = "Интенсивность 0..100%" },
        strip = { type = "string", description = "Название ленты из списка (необязательно; если пусто — все ленты)" },
      },
    },
    handler = function(args)
      args = args or {}
      local only = args.strip and args.strip ~= "" and find_target_by_name(args.strip) or nil
      if args.strip and args.strip ~= "" and not only then
        return "Лента не найдена: " .. tostring(args.strip)
      end
      if not only and state.music_active then stop_music() end
      return with_target(only, function()
        local fx_id = tonumber(args.effect_id)
        local fx_name = fx_id and ("ID " .. tostring(fx_id)) or nil
        if not fx_id and type(args.effect) == "string" then
          local fx = find_effect_by_name(args.effect)
          if not fx then return "Эффект не найден: " .. args.effect end
          fx_id = fx.id
          fx_name = fx.name
        end
        if not fx_id then return "Укажите название или ID эффекта" end
        local pal_id = nil
        if type(args.palette) == "string" and args.palette ~= "" then
          local pal = find_palette_by_name(args.palette)
          if pal then pal_id = pal.id end
        end
        local sx = tonumber(args.speed) and math.floor(clamp(tonumber(args.speed), 0, 100) * 255 / 100 + 0.5) or nil
        local ix = tonumber(args.intensity) and math.floor(clamp(tonumber(args.intensity), 0, 100) * 255 / 100 + 0.5) or nil
        local ok, err = set_effect(fx_id, pal_id, sx, ix)
        return ok and ("Включён эффект WLED: " .. fx_name) or ("Ошибка: " .. tostring(err))
      end)
    end,
  },
  {
    name = "wled_preset",
    description = "Активировать сохранённый пресет WLED по номеру.",
    parameters = {
      type = "object",
      properties = {
        id = { type = "number", description = "Номер пресета (1..250)" },
        strip = { type = "string", description = "Название ленты из списка (необязательно; если пусто — все ленты)" },
      },
      required = { "id" },
    },
    handler = function(args)
      local id = args and tonumber(args.id)
      if not id or id < 1 then return "Неверный номер пресета" end
      local only = args and args.strip and args.strip ~= "" and find_target_by_name(args.strip) or nil
      if args and args.strip and args.strip ~= "" and not only then
        return "Лента не найдена: " .. tostring(args.strip)
      end
      if not only and state.music_active then stop_music() end
      return with_target(only, function()
        local ok, err = set_preset(id)
        return ok and ("Включён пресет WLED #" .. tostring(id)) or ("Ошибка: " .. tostring(err))
      end)
    end,
  },
  {
    name = "wled_music_sync",
    description = "Включить или выключить режим живой светомузыки на ленте WLED по UDP DRGB/DNRGB.",
    parameters = {
      type = "object",
      properties = {
        enabled = { type = "boolean", description = "true — запустить светомузыку, false — остановить" },
        mode = {
          type = "string",
          description = "Режим: eq_center, eq_bars, bass_pulse, wave, vu_meter, sparkle_beat, strobe_beat, aurora_sound, cover_flow, ring_mirror",
        },
        palette = {
          type = "string",
          description = "Палитра: cover, rainbow, cyber, fire, ocean, aurora, sunset, custom",
        },
        sensitivity = { type = "number", description = "Чувствительность 25..250%" },
      },
      required = { "enabled" },
    },
    handler = function(args)
      args = args or {}
      if not args.enabled then
        stop_music()
        return "Светомузыка остановлена"
      end
      if type(args.mode) == "string" and MODE_LABELS[args.mode] then
        state.last_mode_override = args.mode
      end
      if type(args.palette) == "string" and PALETTE_LABELS[args.palette] then
        state.last_palette_override = args.palette
      end
      if tonumber(args.sensitivity) then
        state.last_sens_override = clamp(tonumber(args.sensitivity) / 100.0, 0.25, 2.5)
      end
      save_cache()
      local ok, err = start_music(false)
      if not ok then return "Ошибка запуска светомузыки: " .. tostring(err) end
      local m = MODE_LABELS[current_mode()] or current_mode()
      local note = state.last_spectrum_avail == false and " (на этой модели спектр недоступен — работает плавный режим по обложке)" or ""
      return "Светомузыка включена: " .. m .. note
    end,
  },
  {
    name = "wled_nightlight",
    description = "Установить или отменить таймер плавного выключения (ночник) WLED.",
    parameters = {
      type = "object",
      properties = {
        minutes = { type = "number", description = "Через сколько минут выключить (0 — отменить таймер)" },
        strip = { type = "string", description = "Название ленты из списка (необязательно; если пусто — все ленты)" },
      },
      required = { "minutes" },
    },
    handler = function(args)
      local m = args and tonumber(args.minutes) or 0
      local only = args and args.strip and args.strip ~= "" and find_target_by_name(args.strip) or nil
      if args and args.strip and args.strip ~= "" and not only then
        return "Лента не найдена: " .. tostring(args.strip)
      end
      return with_target(only, function()
        local ok, err = set_nightlight(m)
        if not ok then return "Ошибка: " .. tostring(err) end
        return m > 0 and ("Таймер WLED установлен на " .. tostring(math.floor(m)) .. " мин") or "Таймер WLED отменён"
      end)
    end,
  },
  {
    name = "wled_status",
    description = "Получить текущее состояние лент WLED (список, питание, яркость, светодиоды, версия, режим светомузыки, доступность спектра).",
    parameters = { type = "object", properties = {} },
    handler = function()
      local ok, err = sync_wled_info()
      if not ok then return "WLED недоступен: " .. tostring(err) end
      local sok, spec = pcall(jarvis.music.spectrum)
      local strips_list = {}
      for i = 1, #state.targets do
        local t = state.targets[i]
        strips_list[#strips_list + 1] = {
          name = t.name,
          host = t.host,
          http_port = t.http_port,
          leds = t.led_count,
          udp_port = t.udp_port,
          segments = t.segments or {},
        }
      end
      local info = {
        strips = strips_list,
        host = state.targets[1] and state.targets[1].host or "",
        name = state.wled_info and state.wled_info.name or "WLED",
        version = state.wled_info and state.wled_info.ver or "?",
        leds = state.targets[1] and state.targets[1].led_count or 0,
        udp_port = state.targets[1] and state.targets[1].udp_port or 21324,
        on = state.wled_state and state.wled_state.on or false,
        brightness_pct = state.wled_state and math.floor((tonumber(state.wled_state.bri) or 0) * 100 / 255 + 0.5) or 0,
        effects_count = #state.effects,
        palettes_count = #state.palettes,
        presets = state.presets,
        music_active = state.music_active,
        music_mode = current_mode(),
        music_palette = current_palette(),
        spectrum_available = sok and type(spec) == "table" and spec.available == true or false,
        track_playing = sok and type(spec) == "table" and (spec.playing == true or (type(spec.track) == "table" and spec.track.playing == true)) or false,
        udp_error = state.last_udp_err,
      }
      return jarvis.json.encode(info)
    end,
  },
  {
    name = "wled_mood",
    description = "Показать эмоцию, лампу или демо на WLED-матрице 16×16.",
    parameters = {
      type = "object",
      properties = {
        mood = {
          type = "string",
          description = "Режим: angry, kind, meh, happy, sad, surprised, love, laugh, sleepy, night, lava, candle, demo или off",
        },
        seconds = { type = "number", description = "Длительность в секундах для эмоции (2–30, по умолчанию 6)" },
      },
      required = { "mood" },
    },
    handler = function(args)
      local m = jarvis.norm(tostring(args and args.mood or ""))
      local secs = clamp(tonumber(args and args.seconds) or 6, 2, 30)
      if not cfg_bool("matrix_enabled", false) then
        return "Режим матрицы 16×16 выключен в настройках плагина WLED."
      end
      if #matrix_targets() == 0 then
        return "Не найдена лента-матрица на 256 диодов (укажите matrix_strip или led_count = 256)."
      end
      if m == "off" or m == "stop" or m == "выкл" then
        state.matrix_custom_active = nil
        state.matrix_custom_until = 0
        state.matrix_mood = nil
        state.matrix_lamp = nil
        state.matrix_demo_until = 0
        sync_matrix_timer()
        return "Матрица передана обратно WLED."
      elseif m == "demo" or m == "демо" then
        start_matrix_demo()
        return "Запущено демо эмоций на матрице 16×16."
      elseif m == "night" or m == "lava" or m == "candle" then
        state.matrix_custom_active = nil
        state.matrix_lamp = m
        sync_matrix_timer()
        return "Включён режим лампы на матрице: " .. m
      elseif state.matrix_custom_by_name[m] then
        local custom = state.matrix_custom_by_name[m]
        play_custom_animation(custom, args and tonumber(args.seconds) or 0)
        return "Показана своя анимация «" .. tostring(custom.name) .. "»."
      elseif MATRIX_MOODS[m] then
        show_matrix_mood(m, secs)
        return "Показана эмоция на матрице: " .. m
      end
      return "Неизвестный режим матрицы: " .. tostring(m)
    end,
  },
  {
    name = "wled_segment",
    description = "Управление отдельными сегментами (несколько ARGB/белых/CCT лент на одном контроллере WLED): список сегментов, вкл/выкл, яркость, цвет, белый канал W и температура CCT.",
    parameters = {
      type = "object",
      properties = {
        action = { type = "string", description = "list — список сегментов; on / off — вкл/выкл; set — яркость/цвет/белый/CCT/эффект" },
        strip = { type = "string", description = "Имя контроллера WLED (необязательно; по умолчанию первый)" },
        segment = { type = "string", description = "Номер сегмента (0..31) или его имя из WLED" },
        brightness = { type = "number", description = "Яркость сегмента 1..100%" },
        color = { type = "string", description = "Цвет RGB (название или #rrggbb)" },
        white = { type = "number", description = "Отдельный белый канал W (0..100%) для RGBW/белых лент" },
        cct = { type = "number", description = "Цветовая температура (0 — тёплый, 50 — нейтральный, 100 — холодный)" },
        effect = { type = "string", description = "Название или номер эффекта (необязательно)" },
        palette = { type = "string", description = "Название или номер палитры (необязательно)" },
      },
      required = { "action" },
    },
    handler = function(args)
      args = args or {}
      local act = jarvis.norm(tostring(args.action or "list"))
      local target = (args.strip and args.strip ~= "") and find_target_by_name(args.strip) or state.targets[1]
      if not target then
        return "Контроллер WLED не найден."
      end
      if act == "list" or act == "список" then
        sync_wled_info()
        return jarvis.json.encode({
          strip = target.name,
          host = target.host,
          segments = target.segments or {},
        })
      end
      local seg = find_segment(target, args.segment)
      if not seg then
        return "Сегмент не найден: " .. tostring(args.segment or "не указан")
      end
      local label = (seg.name and seg.name ~= "") and ("«" .. seg.name .. "» (seg " .. tostring(seg.id) .. ")") or ("seg " .. tostring(seg.id))
      return with_target_and_seg(target, seg.id, function()
        if act == "on" or act == "вкл" then
          local ok, err = set_power(true)
          return ok and ("Сегмент " .. label .. " включён.") or ("Ошибка: " .. tostring(err))
        elseif act == "off" or act == "выкл" then
          local ok, err = set_power(false)
          return ok and ("Сегмент " .. label .. " выключен.") or ("Ошибка: " .. tostring(err))
        elseif act == "set" or act == "настроить" then
          local parts = {}
          if args.white ~= nil or args.cct ~= nil then
            local ok, err = set_white_cct(tonumber(args.white), tonumber(args.cct), tonumber(args.brightness))
            if not ok then return "Ошибка: " .. tostring(err) end
            if args.white ~= nil then parts[#parts + 1] = "белый " .. tostring(math.floor(tonumber(args.white))) .. "%" end
            if args.cct ~= nil then parts[#parts + 1] = "CCT " .. tostring(math.floor(tonumber(args.cct))) .. "%" end
            if args.brightness ~= nil then parts[#parts + 1] = "яркость " .. tostring(math.floor(tonumber(args.brightness))) .. "%" end
          elseif args.color and tostring(args.color) ~= "" then
            local rgb = find_color(jarvis.norm(tostring(args.color)))
            if not rgb then
              local c = tostring(args.color)
              if c:sub(1, 1) == "#" then
                local r, g, b = parse_pixel_rgb(c)
                if r then rgb = { r, g, b } end
              end
            end
            if not rgb then return "Не понял цвет: " .. tostring(args.color) end
            local ok, err = set_color_rgb(rgb[1], rgb[2], rgb[3], tonumber(args.brightness))
            if not ok then return "Ошибка: " .. tostring(err) end
            parts[#parts + 1] = "цвет " .. tostring(args.color)
          elseif args.effect and tostring(args.effect) ~= "" then
            local fx_id = tonumber(args.effect)
            if not fx_id then
              local fx = find_effect_by_name(tostring(args.effect))
              if not fx then return "Эффект не найден: " .. tostring(args.effect) end
              fx_id = fx.id
            end
            local pal_id = tonumber(args.palette)
            local ok, err = set_effect(fx_id, pal_id)
            if not ok then return "Ошибка: " .. tostring(err) end
            parts[#parts + 1] = "эффект " .. tostring(args.effect)
          elseif args.brightness ~= nil then
            local ok, err, pct = set_brightness_pct(tonumber(args.brightness))
            if not ok then return "Ошибка: " .. tostring(err) end
            parts[#parts + 1] = "яркость " .. tostring(pct) .. "%"
          else
            return "Не указаны параметры (brightness, color, white, cct или effect)."
          end
          return "Сегмент " .. label .. ": " .. table.concat(parts, ", ")
        end
        return "Неизвестное действие для wled_segment: " .. tostring(act)
      end)
    end,
  },
  {
    name = "wled_relay",
    description = "Управление реле WLED: штатное реле питания переключается вместе с wled_power, а независимые каналы MultiRelay Usermod — через этот инструмент.",
    parameters = {
      type = "object",
      properties = {
        action = { type = "string", description = "on / off / toggle / status" },
        relay = { type = "number", description = "Индекс реле MultiRelay (0..15, по умолчанию 0)" },
        strip = { type = "string", description = "Имя контроллера WLED (необязательно; по умолчанию первый)" },
      },
      required = { "action" },
    },
    handler = function(args)
      args = args or {}
      local act = jarvis.norm(tostring(args.action or "status"))
      if act == "вкл" then act = "on"
      elseif act == "выкл" then act = "off"
      elseif act == "переключить" then act = "toggle"
      elseif act == "статус" then act = "status"
      end
      if act ~= "on" and act ~= "off" and act ~= "toggle" and act ~= "status" then
        return "Неизвестное действие для wled_relay: " .. tostring(act)
      end
      local only = args.strip and args.strip ~= "" and find_target_by_name(args.strip) or nil
      if args.strip and args.strip ~= "" and not only then
        return "Контроллер не найден: " .. tostring(args.strip)
      end
      local idx = clamp(math.floor(tonumber(args.relay) or 0), 0, 15)
      return with_target(only, function()
        local ok, err, body = set_relay(idx, act)
        if not ok then return "Ошибка реле: " .. tostring(err) end
        if act == "status" then return "Статус реле WLED: " .. (body ~= "" and body or "ок") end
        if act == "toggle" then return "Реле " .. tostring(idx) .. " переключено." end
        return act == "on" and ("Реле " .. tostring(idx) .. " включено.") or ("Реле " .. tostring(idx) .. " выключено.")
      end)
    end,
  },
}

-- =========================================================================
-- Plugin Lifecycle
-- =========================================================================

local function cancel_retry()
  if state.retry_timer then
    pcall(jarvis.timers.cancel, state.retry_timer)
    state.retry_timer = nil
  end
end

local function ensure_retry()
  if state.online_ok then
    cancel_retry()
    return
  end
  if state.retry_timer then return end
  state.retry_timer = jarvis.timers.every(8000, function()
    if state.online_ok or #state.targets == 0 then
      cancel_retry()
      return
    end
    sync_wled_info()
  end)
end

local function apply_settings()
  build_targets()
  rebuild_matrix_animations()
  if state.matrix_custom_active then
    local cur_key = jarvis.norm(state.matrix_custom_active.name or "")
    local refreshed = state.matrix_custom_by_name[cur_key]
    state.matrix_custom_active = refreshed
    if not refreshed then state.matrix_custom_until = 0 end
  end
  load_cache()
  ensure_watcher()
  if cfg_bool("music_enabled", false) then
    if not state.music_active then
      start_music(false)
    else
      -- Restart timer to pick up new interval
      start_music(state.auto_started)
    end
  elseif state.music_active and not state.auto_started then
    stop_music()
  end
  sync_matrix_timer()
  update_status()
end

return {
  init = function()
    build_targets()
    rebuild_matrix_animations()
    load_cache()
    -- Sync metadata slightly after start; auto-retry if Wi-Fi isn't ready yet
    jarvis.timers.after(600, function()
      local ok = sync_wled_info()
      if not ok then ensure_retry() end
      if cfg_bool("music_enabled", false) then
        start_music(false)
      end
      ensure_watcher()
      sync_matrix_timer()
    end)
    -- Report spectrum availability clearly on startup
    local ok, spec = pcall(jarvis.music.spectrum)
    if ok and type(spec) == "table" then
      state.last_spectrum_avail = spec.available == true
    end
    update_status()
  end,

  configure = function(_settings)
    -- User changed settings in panel: clear runtime overrides so panel values win
    state.last_mode_override = nil
    state.last_palette_override = nil
    state.last_sens_override = nil
    state.online_ok = false
    apply_settings()
    jarvis.timers.after(200, function()
      local ok = sync_wled_info()
      if not ok then ensure_retry() else cancel_retry() end
      sync_matrix_timer()
    end)
  end,

  command = function(text, _ctx)
    return handle_command(text)
  end,

  page_render = function(req)
    local opts = { "Выкл (отдать WLED)", "Спокойные глаза" }
    local seen = {
      ["выкл (отдать wled)"] = true,
      ["спокойные глаза"] = true,
    }
    local rows = type(req) == "table" and type(req.values) == "table" and req.values.matrix_animations or nil
    if type(rows) ~= "table" then
      rows = cfg("matrix_animations", nil)
    end
    if type(rows) == "table" then
      for i = 1, #rows do
        local row = rows[i]
        if type(row) == "table" then
          local enabled = row.enabled
          if enabled == nil then enabled = true end
          if type(enabled) == "string" then enabled = enabled == "true" or enabled == "1" end
          local nm = trim(tostring(row.name or ""))
          if enabled and nm ~= "" then
            local k = jarvis.norm(nm)
            if not seen[k] then
              seen[k] = true
              opts[#opts + 1] = nm
            end
          end
        end
      end
    end
    return {
      fields = {
        matrix_idle_mode = {
          options = opts,
        },
      },
    }
  end,

  on_event = function(ev)
    if type(ev) ~= "table" or not cfg_bool("matrix_enabled", false) then return end
    local et = tostring(ev.type or "")
    if et == "led.mood" then
      if cfg_bool("matrix_follow_mood", true) then
        local m = tostring(ev.mood or "")
        if MATRIX_MOODS[m] then
          show_matrix_mood(m, tonumber(ev.duration_s) or 5)
        end
      end
    elseif et == "led.lamp" then
      if cfg_bool("matrix_follow_lamp", true) then
        local lamp = ev.lamp
        if ev.on == true and (lamp == "night" or lamp == "lava" or lamp == "candle") then
          state.matrix_lamp = lamp
        else
          state.matrix_lamp = nil
        end
        sync_matrix_timer()
      end
    elseif cfg_bool("matrix_follow_dialog", true) then
      if et == "dialog.listening" then
        state.matrix_dialog = "listening"
        sync_matrix_timer()
      elseif et == "dialog.thinking" then
        state.matrix_dialog = "thinking"
        sync_matrix_timer()
      elseif et == "dialog.speaking_start" then
        state.matrix_dialog = "speaking"
        sync_matrix_timer()
      elseif et == "dialog.speaking_end" or et == "dialog.ended" then
        state.matrix_dialog = nil
        sync_matrix_timer()
      end
    end
  end,

  panel_action = function(req)
    local action = type(req) == "table" and (req.action or req.id) or tostring(req or "")
    if action == "toggle-power" then
      local cur_on = state.wled_state and state.wled_state.on == true
      if cur_on and state.music_active then stop_music() end
      local ok, err = set_power(not cur_on)
      return { message = ok and (not cur_on and "Лента включена." or "Лента выключена.") or ("Ошибка: " .. tostring(err)) }
    elseif action == "music-toggle" then
      if state.music_active then
        stop_music()
        return { message = "Светомузыка остановлена." }
      end
      local ok, err = start_music(false)
      if not ok then return { message = "Ошибка: " .. tostring(err) } end
      local sok, spec = pcall(jarvis.music.spectrum)
      local note = (sok and type(spec) == "table" and spec.available == false)
        and " (спектр на этой модели недоступен — плавный режим по обложке)"
        or ""
      return { message = "Светомузыка запущена: " .. (MODE_LABELS[current_mode()] or current_mode()) .. note }
    elseif action == "prev-mode" then
      local m = cycle_music_mode(-1)
      return { message = "Режим светомузыки: " .. (MODE_LABELS[m] or m) }
    elseif action == "next-mode" then
      local m = cycle_music_mode(1)
      return { message = "Режим светомузыки: " .. (MODE_LABELS[m] or m) }
    elseif action == "next-palette" then
      local p = cycle_music_palette(1)
      return { message = "Палитра светомузыки: " .. (PALETTE_LABELS[p] or p) }
    elseif action == "matrix-demo" then
      if not cfg_bool("matrix_enabled", false) then
        return { message = "Сначала включите «Режим матрицы 16×16» в настройках." }
      end
      if #matrix_targets() == 0 then
        return { message = "Не найдена матрица на 256 диодов (задайте matrix_strip или led_count = 256)." }
      end
      if state.matrix_demo_until > jarvis.now() then
        state.matrix_demo_until = 0
        sync_matrix_timer()
        return { message = "Тест эмоций остановлен." }
      end
      start_matrix_demo()
      return { message = "Запущен цикл всех 9 эмоций на матрице 16×16." }
    elseif action == "matrix-lamp" then
      if not cfg_bool("matrix_enabled", false) then
        return { message = "Сначала включите «Режим матрицы 16×16» в настройках." }
      end
      if #matrix_targets() == 0 then
        return { message = "Не найдена матрица на 256 диодов (задайте matrix_strip или led_count = 256)." }
      end
      local seq = { "lava", "candle", "night", nil }
      state.matrix_lamp_test_idx = (state.matrix_lamp_test_idx % #seq) + 1
      state.matrix_lamp = seq[state.matrix_lamp_test_idx]
      sync_matrix_timer()
      return { message = state.matrix_lamp and ("Лампа на матрице: " .. state.matrix_lamp) or "Лампа на матрице выключена." }
    elseif action == "matrix-play-custom" then
      if not cfg_bool("matrix_enabled", false) then
        return { message = "Сначала включите «Режим матрицы 16×16» в настройках." }
      end
      if #matrix_targets() == 0 then
        return { message = "Не найдена матрица на 256 диодов (задайте matrix_strip или led_count = 256)." }
      end
      if #state.matrix_custom_list == 0 then
        return { message = "Нет включённых своих анимаций в таблице «Свои анимации»." }
      end
      state.matrix_custom_idx = (state.matrix_custom_idx % #state.matrix_custom_list) + 1
      local anim = state.matrix_custom_list[state.matrix_custom_idx]
      play_custom_animation(anim, 0)
      return { message = "Играет анимация: " .. tostring(anim.name) }
    elseif action == "matrix-stop" then
      state.matrix_custom_active = nil
      state.matrix_custom_until = 0
      state.matrix_demo_until = 0
      state.matrix_mood = nil
      state.matrix_lamp = nil
      state.matrix_dialog = nil
      state.matrix_lamp_test_idx = 0
      stop_matrix()
      return { message = "Тест матрицы остановлен (управление возвращено WLED)." }
    elseif action == "sync-info" then
      local ok, err = sync_wled_info()
      if not ok then return { message = "Ошибка связи с WLED: " .. tostring(err) } end
      local sok, spec = pcall(jarvis.music.spectrum)
      local sp_txt = (sok and type(spec) == "table" and spec.available == true) and "доступен" or "недоступен"
      return {
        message = string.format(
          "WLED %s • %d LED • %d эффектов • %d палитр • спектр: %s",
          state.wled_info and state.wled_info.ver or "?",
          state.targets[1] and state.targets[1].led_count or 0,
          #state.effects,
          #state.palettes,
          sp_txt
        ),
      }
    end
    return { message = "Неизвестное действие: " .. tostring(action) }
  end,

  tools = TOOLS,

  on_uninstall = function()
    stop_music()
    stop_matrix()
    cancel_retry()
    if state.watch_timer then
      pcall(jarvis.timers.cancel, state.watch_timer)
      state.watch_timer = nil
    end
  end,
}
