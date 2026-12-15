.pragma library

var DEFAULT_COLORS = ["#ed625d", "#42b6c6", "#f79f88", "#b2dfe6", "#03232d"]

var PRESETS = [
  {
    id: "coral-teal",
    name: "Coral & Teal",
    colors: ["#ed625d", "#42b6c6", "#f79f88", "#b2dfe6", "#03232d"],
    chaos: 0.50,
    grain: 0.50,
    seed: 42
  },
  {
    id: "midnight-aurora",
    name: "Midnight Aurora",
    colors: ["#081426", "#134e6f", "#2ec4b6", "#7b2cbf", "#0b0f1a"],
    chaos: 0.58,
    grain: 0.42,
    seed: 108
  },
  {
    id: "peach-horizon",
    name: "Peach Horizon",
    colors: ["#ff6b6b", "#ffb56b", "#ffe5b4", "#c06c84", "#2b193d"],
    chaos: 0.42,
    grain: 0.48,
    seed: 217
  },
  {
    id: "nordic-frost",
    name: "Nordic Frost",
    colors: ["#1b263b", "#415a77", "#778da9", "#a9d6e5", "#0d1b2a"],
    chaos: 0.36,
    grain: 0.40,
    seed: 314
  },
  {
    id: "velvet-dusk",
    name: "Velvet Dusk",
    colors: ["#140c1c", "#4a1942", "#893168", "#e86a92", "#f7b267"],
    chaos: 0.62,
    grain: 0.52,
    seed: 512
  },
  {
    id: "emerald-mist",
    name: "Emerald Mist",
    colors: ["#05201c", "#0f5132", "#20a39e", "#9ef0c8", "#071a18"],
    chaos: 0.48,
    grain: 0.45,
    seed: 641
  },
  {
    id: "solar-flare",
    name: "Solar Flare",
    colors: ["#1a090d", "#9e1b32", "#eb5e28", "#f7b801", "#ffd166"],
    chaos: 0.66,
    grain: 0.55,
    seed: 733
  },
  {
    id: "cyber-lavender",
    name: "Cyber Lavender",
    colors: ["#120d26", "#3d2c8d", "#916bbf", "#f28482", "#78dce8"],
    chaos: 0.54,
    grain: 0.44,
    seed: 809
  },
  {
    id: "moss-gold",
    name: "Moss & Gold",
    colors: ["#111a14", "#2d4739", "#5c7a52", "#d4a373", "#faedcd"],
    chaos: 0.45,
    grain: 0.56,
    seed: 915
  },
  {
    id: "rose-quartz",
    name: "Rose Quartz",
    colors: ["#2b1e2e", "#7a4988", "#d883a3", "#f6c6d0", "#9ad1d4"],
    chaos: 0.38,
    grain: 0.46,
    seed: 1024
  },
  {
    id: "abyssal-ink",
    name: "Abyssal Ink",
    colors: ["#05070e", "#0f1e3a", "#1e3a5f", "#3a86ff", "#09111f"],
    chaos: 0.44,
    grain: 0.38,
    seed: 1188
  },
  {
    id: "terracotta-sea",
    name: "Terracotta Sea",
    colors: ["#1c2541", "#3a506b", "#5bc0be", "#e07a5f", "#f2cc8f"],
    chaos: 0.52,
    grain: 0.54,
    seed: 1337
  }
]

var SCHEDULE_OPTIONS = [
  { value: "off", label: "Off" },
  { value: "login", label: "On login" },
  { value: "15m", label: "Every 15 min" },
  { value: "30m", label: "Every 30 min" },
  { value: "1h", label: "Every hour" },
  { value: "3h", label: "Every 3 hours" },
  { value: "6h", label: "Every 6 hours" },
  { value: "24h", label: "Daily" }
]

var ROTATE_SOURCE_OPTIONS = [
  { value: "random", label: "Random" },
  { value: "theme", label: "Theme" },
  { value: "favorites", label: "Favorites" },
  { value: "presets", label: "Presets" }
]

var MONITOR_MODE_OPTIONS = [
  { value: "all", label: "All (same)" },
  { value: "per-screen", label: "Unique / screen" },
  { value: "specific", label: "Specific" }
]

function scheduleIntervalMs(mode) {
  switch (String(mode || "off")) {
    case "15m": return 15 * 60 * 1000
    case "30m": return 30 * 60 * 1000
    case "1h":  return 60 * 60 * 1000
    case "3h":  return 3 * 60 * 60 * 1000
    case "6h":  return 6 * 60 * 60 * 1000
    case "24h": return 24 * 60 * 60 * 1000
    default:    return 0
  }
}

function clamp(v, lo, hi) {
  var n = Number(v)
  if (isNaN(n)) return lo
  return Math.max(lo, Math.min(hi, n))
}

function normalizeHex(input, fallback) {
  var fb = fallback || "#42b6c6"
  if (typeof input !== "string") return fb
  var s = input.trim().replace(/^#/, "")
  if (/^[0-9a-fA-F]{3}$/.test(s)) {
    s = s[0] + s[0] + s[1] + s[1] + s[2] + s[2]
  }
  if (/^[0-9a-fA-F]{6}$/.test(s)) {
    return "#" + s.toLowerCase()
  }
  return fb
}

function toArray(list) {
  if (!list || typeof list === "string") return []
  if (Array.isArray(list)) return list.slice()
  var len = Number(list.length)
  if (!isNaN(len) && len > 0) {
    var out = []
    for (var i = 0; i < len; i++) out.push(list[i])
    return out
  }
  return []
}

function normalizeColors(list) {
  var items = toArray(list)
  var out = []
  for (var i = 0; i < items.length && out.length < 6; i++) {
    var h = normalizeHex(String(items[i] || ""), "")
    if (h !== "") out.push(h)
  }
  while (out.length < 2) {
    out.push(DEFAULT_COLORS[out.length % DEFAULT_COLORS.length])
  }
  return out
}

function normalizeGradient(g) {
  var src = g || {}
  var colors = normalizeColors(src.colors || DEFAULT_COLORS)
  var seed = Math.round(Number(src.seed))
  if (isNaN(seed) || seed < 1) seed = 42
  seed = ((seed % 99999) + 99999) % 99999
  if (seed === 0) seed = 1
  return {
    id: src.id ? String(src.id) : "",
    name: src.name ? String(src.name) : "Custom",
    colors: colors,
    chaos: Math.round(clamp(src.chaos !== undefined ? src.chaos : 0.5, 0, 1) * 100) / 100,
    grain: Math.round(clamp(src.grain !== undefined ? src.grain : 0.5, 0, 1) * 100) / 100,
    seed: seed
  }
}

function cloneGradient(g) {
  var n = normalizeGradient(g)
  return {
    id: n.id,
    name: n.name,
    colors: n.colors.slice(),
    chaos: n.chaos,
    grain: n.grain,
    seed: n.seed
  }
}

function gradientsEqual(a, b) {
  if (!a || !b) return false
  if (a.chaos !== b.chaos || a.grain !== b.grain || a.seed !== b.seed) return false
  if (!a.colors || !b.colors || a.colors.length !== b.colors.length) return false
  for (var i = 0; i < a.colors.length; i++) {
    if (String(a.colors[i]).toLowerCase() !== String(b.colors[i]).toLowerCase()) return false
  }
  return true
}

function defaultGradient() {
  return cloneGradient(PRESETS[0])
}

function randomSeed() {
  return Math.floor(Math.random() * 99998) + 1
}

// --- Color math (HSL <-> Hex) ---

function hexToRgb(hex) {
  var h = normalizeHex(hex, "#42b6c6").slice(1)
  return {
    r: parseInt(h.slice(0, 2), 16),
    g: parseInt(h.slice(2, 4), 16),
    b: parseInt(h.slice(4, 6), 16)
  }
}

function rgbToHex(r, g, b) {
  function c(v) {
    var s = Math.round(clamp(v, 0, 255)).toString(16)
    return s.length === 1 ? "0" + s : s
  }
  return "#" + c(r) + c(g) + c(b)
}

function hexToHsl(hex) {
  var rgb = hexToRgb(hex)
  var r = rgb.r / 255
  var g = rgb.g / 255
  var b = rgb.b / 255
  var max = Math.max(r, g, b)
  var min = Math.min(r, g, b)
  var h = 0
  var s = 0
  var l = (max + min) / 2

  if (max !== min) {
    var d = max - min
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
    if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6
    else if (max === g) h = ((b - r) / d + 2) / 6
    else h = ((r - g) / d + 4) / 6
  }
  return {
    h: Math.round(h * 360),
    s: Math.round(s * 100),
    l: Math.round(l * 100)
  }
}

function hslToHex(h, s, l) {
  var hh = (((Number(h) || 0) % 360) + 360) % 360 / 360
  var ss = clamp(s, 0, 100) / 100
  var ll = clamp(l, 0, 100) / 100

  function hue2rgb(p, q, t) {
    if (t < 0) t += 1
    if (t > 1) t -= 1
    if (t < 1 / 6) return p + (q - p) * 6 * t
    if (t < 1 / 2) return q
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6
    return p
  }

  var r, g, b
  if (ss === 0) {
    r = g = b = ll
  } else {
    var q = ll < 0.5 ? ll * (1 + ss) : ll + ss - ll * ss
    var p = 2 * ll - q
    r = hue2rgb(p, q, hh + 1 / 3)
    g = hue2rgb(p, q, hh)
    b = hue2rgb(p, q, hh - 1 / 3)
  }
  return rgbToHex(r * 255, g * 255, b * 255)
}

function randRange(min, max) {
  return min + Math.random() * (max - min)
}

function shuffleArray(arr) {
  var copy = toArray(arr)
  for (var i = copy.length - 1; i > 0; i--) {
    var j = Math.floor(Math.random() * (i + 1))
    var tmp = copy[i]
    copy[i] = copy[j]
    copy[j] = tmp
  }
  return copy
}

// Generates lush, harmonious editorial color palettes
function generateRandomGradient(keepParamsFrom) {
  var baseHue = Math.floor(Math.random() * 360)
  var scheme = Math.floor(Math.random() * 5)
  var colors = []

  if (scheme === 0) {
    // Editorial coral/teal split-complementary
    var comp = (baseHue + 175 + randRange(-20, 20)) % 360
    colors = [
      hslToHex(baseHue, randRange(65, 86), randRange(54, 66)),
      hslToHex(comp, randRange(52, 74), randRange(46, 58)),
      hslToHex((baseHue + 18) % 360, randRange(70, 90), randRange(70, 82)),
      hslToHex(comp, randRange(40, 62), randRange(72, 84)),
      hslToHex((comp + 12) % 360, randRange(55, 82), randRange(8, 16))
    ]
  } else if (scheme === 1) {
    // Deep moody aurora (dark anchor + 3 glowing accents)
    var h2 = (baseHue + randRange(35, 75)) % 360
    var h3 = (baseHue + randRange(130, 195)) % 360
    colors = [
      hslToHex(baseHue, randRange(42, 68), randRange(7, 13)),
      hslToHex(baseHue, randRange(50, 75), randRange(22, 34)),
      hslToHex(h2, randRange(62, 85), randRange(46, 60)),
      hslToHex(h3, randRange(65, 88), randRange(56, 70)),
      hslToHex((baseHue + 15) % 360, randRange(35, 58), randRange(10, 17))
    ]
  } else if (scheme === 2) {
    // Warm sunset / pastel bloom
    colors = [
      hslToHex(baseHue, randRange(70, 90), randRange(58, 68)),
      hslToHex((baseHue + 28) % 360, randRange(75, 92), randRange(66, 76)),
      hslToHex((baseHue + 55) % 360, randRange(65, 88), randRange(76, 86)),
      hslToHex((baseHue + 325) % 360, randRange(42, 65), randRange(44, 56)),
      hslToHex((baseHue + 285) % 360, randRange(40, 62), randRange(14, 24))
    ]
  } else if (scheme === 3) {
    // Analogous silk (4 colors + deep shadow)
    colors = [
      hslToHex(baseHue, randRange(48, 72), randRange(12, 20)),
      hslToHex((baseHue + 22) % 360, randRange(55, 78), randRange(36, 48)),
      hslToHex((baseHue + 46) % 360, randRange(60, 84), randRange(56, 68)),
      hslToHex((baseHue + 70) % 360, randRange(55, 82), randRange(72, 84))
    ]
  } else {
    // Triadic vivid editorial
    colors = [
      hslToHex(baseHue, randRange(55, 78), randRange(14, 22)),
      hslToHex(baseHue, randRange(66, 88), randRange(50, 62)),
      hslToHex((baseHue + 115) % 360, randRange(58, 82), randRange(54, 66)),
      hslToHex((baseHue + 235) % 360, randRange(60, 84), randRange(62, 74)),
      hslToHex((baseHue + 15) % 360, randRange(48, 72), randRange(76, 86))
    ]
  }

  var chaos = keepParamsFrom && keepParamsFrom.chaos !== undefined
    ? keepParamsFrom.chaos
    : Math.round(randRange(0.32, 0.74) * 100) / 100
  var grain = keepParamsFrom && keepParamsFrom.grain !== undefined
    ? keepParamsFrom.grain
    : Math.round(randRange(0.32, 0.62) * 100) / 100

  return normalizeGradient({
    id: "",
    name: "Random",
    colors: shuffleArray(colors),
    chaos: chaos,
    grain: grain,
    seed: randomSeed()
  })
}

// Parse Omarchy ~/.local/state/omarchy/current/theme/colors.toml
function parseThemeColorsToml(text) {
  var map = {}
  var lines = String(text || "").split(/\r?\n/)
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line || line.charAt(0) === "#") continue
    var m = /^([A-Za-z0-9_]+)\s*=\s*"(#[0-9a-fA-F]{3,6})"/.exec(line)
    if (m) {
      map[m[1]] = normalizeHex(m[2], "")
    }
  }
  return map
}

function uniqueHexList(arr) {
  var seen = {}
  var out = []
  for (var i = 0; i < arr.length; i++) {
    var h = normalizeHex(arr[i], "")
    if (h && !seen[h]) {
      seen[h] = true
      out.push(h)
    }
  }
  return out
}

// Build a rich gradient from the active Omarchy theme palette
function generateThemeGradient(themeMap, themeName, randomizeSubset, keepParamsFrom) {
  var m = themeMap || {}
  var bg = m.background || m.darker_background || "#0a1220"
  var deepBg = m.darker_background || m.dark_background || bg
  var lightBg = m.lighter_background || bg
  var accent = m.accent || m.blue || "#78dce8"

  var vividPool = uniqueHexList([
    m.accent,
    m.red,
    m.orange,
    m.yellow,
    m.green,
    m.cyan,
    m.blue,
    m.magenta
  ].filter(function(x) { return !!x }))

  var chosen = []
  if (randomizeSubset && vividPool.length >= 2) {
    var shuffled = shuffleArray(vividPool)
    chosen.push(deepBg)
    chosen.push(lightBg !== deepBg ? lightBg : bg)
    for (var i = 0; i < Math.min(3, shuffled.length); i++) {
      chosen.push(shuffled[i])
    }
  } else {
    chosen = uniqueHexList([
      deepBg,
      bg,
      accent,
      m.magenta || m.red || vividPool[0],
      m.orange || m.yellow || m.green || vividPool[1]
    ].filter(function(x) { return !!x }))
  }

  // Ensure at least 4 colors by adding harmonious tints if the theme is minimalist
  if (chosen.length < 4) {
    var accentHsl = hexToHsl(accent)
    chosen.push(hslToHex((accentHsl.h + 35) % 360, clamp(accentHsl.s, 45, 80), clamp(accentHsl.l, 40, 68)))
    if (chosen.length < 4) {
      chosen.push(hslToHex((accentHsl.h + 180) % 360, clamp(accentHsl.s * 0.8, 35, 75), clamp(accentHsl.l, 35, 65)))
    }
  }

  return normalizeGradient({
    id: "omarchy-theme",
    name: themeName ? ("Theme · " + themeName) : "Omarchy Theme",
    colors: chosen.slice(0, 5),
    chaos: keepParamsFrom && keepParamsFrom.chaos !== undefined ? keepParamsFrom.chaos : 0.48,
    grain: keepParamsFrom && keepParamsFrom.grain !== undefined ? keepParamsFrom.grain : 0.44,
    seed: randomizeSubset ? randomSeed() : 144
  })
}

// Parse a palette URL (coolors.co or query-param colors) or plain hex list
function parseImportedPalette(input) {
  var raw = String(input || "").trim()
  if (!raw) return null

  var decoded = raw
  try {
    decoded = decodeURIComponent(raw)
  } catch (e) {}

  var result = { colors: [] }

  // Parse chaos & grain query params if present
  var chaosMatch = /[?&]chaos=([0-9.]+)/i.exec(decoded)
  if (chaosMatch) result.chaos = clamp(parseFloat(chaosMatch[1]), 0, 1)

  var grainMatch = /[?&]grain=([0-9.]+)/i.exec(decoded)
  if (grainMatch) result.grain = clamp(parseFloat(grainMatch[1]), 0, 1)

  // Extract colors= query parameter if present
  var colorsParam = /[?&]colors=([^&]+)/i.exec(decoded)
  var colorSource = colorsParam ? colorsParam[1] : decoded

  // Match coolors.co/abcdef-123456-... or hex tokens
  var coolorsMatch = /coolors\.co\/(?:palette\/)?([0-9a-fA-F]{6}(?:-[0-9a-fA-F]{6})+)/i.exec(decoded)
  if (coolorsMatch) {
    var parts = coolorsMatch[1].split("-")
    for (var i = 0; i < parts.length && result.colors.length < 6; i++) {
      result.colors.push("#" + parts[i].toLowerCase())
    }
  } else {
    var matches = colorSource.match(/#?[0-9a-fA-F]{6}\b/g)
    if (matches) {
      for (var j = 0; j < matches.length && result.colors.length < 6; j++) {
        result.colors.push(normalizeHex(matches[j], ""))
      }
    }
  }

  if (result.colors.length < 2) return null
  return result
}

function makeExportFilename(name) {
  var d = new Date()
  function pad(n) { return n < 10 ? "0" + n : String(n) }
  var stamp = d.getFullYear() + pad(d.getMonth() + 1) + pad(d.getDate())
    + "-" + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds())
  var slug = String(name || "gradient")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
  if (!slug) slug = "gradient"
  return "gradient-" + slug + "-" + stamp + ".png"
}
