// Pure logic for Net Speed Monitor: settings, collector output, rate
// calculation, formatting and the width probe used to reserve bar space.
// Kept free of Qt imports so the same file runs under Node for the tests.

var REFRESH_OPTIONS = [500, 1000, 2000, 5000]
var BITS_UNITS = ["Kb/s", "Mb/s", "Gb/s", "Tb/s", "Pb/s", "Eb/s"]
var BYTES_UNITS = ["KB/s", "MB/s", "GB/s", "TB/s", "PB/s", "EB/s"]

function normalizeRefresh(value) {
  var n = Number(value)
  if (!isFinite(n)) return 1000
  var best = REFRESH_OPTIONS[0]
  var bestDistance = Infinity
  for (var i = 0; i < REFRESH_OPTIONS.length; i++) {
    var distance = Math.abs(n - REFRESH_OPTIONS[i])
    if (distance < bestDistance) {
      best = REFRESH_OPTIONS[i]
      bestDistance = distance
    }
  }
  return best
}

function normalizeUnit(value) {
  return String(value) === "bytes" ? "bytes" : "bits"
}

function normalizeDecimals(value) {
  var n = Number(value)
  if (!isFinite(n)) return 1
  return Math.max(0, Math.min(3, Math.round(n)))
}

function normalizeLayout(value) {
  return String(value) === "vertical" ? "vertical" : "horizontal"
}

function normalizeMarker(value) {
  return String(value) === "letters" ? "letters" : "arrows"
}

function normalizeBold(value) {
  return value === true || value === 1 || value === "true" || value === "1"
}

// Collector line: "<interface|-> <rx_bytes> <tx_bytes> <uptime_seconds>".
// Every field is checked; anything unexpected drops the whole sample.
function parseSample(raw) {
  var text = raw === undefined || raw === null ? "" : String(raw)
  var parts = text.trim().split(/\s+/)
  if (parts.length !== 4) return null

  var iface = parts[0]
  if (iface !== "-" && !/^[A-Za-z0-9_.:@-]+$/.test(iface)) return null
  if (!/^[0-9]+$/.test(parts[1]) || !/^[0-9]+$/.test(parts[2])) return null
  if (!/^[0-9]+(\.[0-9]+)?$/.test(parts[3])) return null

  var rx = Number(parts[1])
  var tx = Number(parts[2])
  var uptime = Number(parts[3])
  if (!isFinite(rx) || !isFinite(tx) || !isFinite(uptime)) return null

  return {
    iface: iface === "-" ? "" : iface,
    rx: rx,
    tx: tx,
    uptime: uptime
  }
}

// Turn two counter snapshots into bytes-per-second rates.
// - No usable sample: both rates are unknown (-1), and the next sample starts
//   a fresh baseline.
// - First sample, interface change or a clock that did not advance: baseline
//   rates of zero, never a rate measured across two different links.
// - A counter that moved backwards (driver or interface reset) gives zero for
//   that direction instead of a negative spike.
function computeRates(previous, current) {
  if (!current || !current.iface) return { rxRate: -1, txRate: -1, sample: null }
  if (!previous || previous.iface !== current.iface) {
    return { rxRate: 0, txRate: 0, sample: current }
  }

  var dt = current.uptime - previous.uptime
  if (!isFinite(dt) || dt <= 0) return { rxRate: 0, txRate: 0, sample: current }

  var rxDelta = current.rx - previous.rx
  var txDelta = current.tx - previous.tx
  return {
    rxRate: rxDelta > 0 && isFinite(rxDelta / dt) ? rxDelta / dt : 0,
    txRate: txDelta > 0 && isFinite(txDelta / dt) ? txDelta / dt : 0,
    sample: current
  }
}

function formatRate(bytesPerSecond, unit, decimals, formatNumber) {
  if (bytesPerSecond === null || bytesPerSecond === undefined) return "--"
  var n = Number(bytesPerSecond)
  if (!isFinite(n) || n < 0) return "--"

  var d = normalizeDecimals(decimals)
  var bits = normalizeUnit(unit) === "bits"
  var base = bits ? 1000 : 1024
  // The first unit is Kb/s or KB/s, so start one step up from raw units/s.
  var value = (bits ? n * 8 : n) / base
  var units = bits ? BITS_UNITS : BYTES_UNITS
  var factor = Math.pow(10, d)
  var index = 0

  while (index < units.length - 1 && value >= base) {
    value /= base
    index++
  }

  // 999.96 Kb/s with one decimal rounds to 1000.0; show 1.0 Mb/s instead.
  while (index < units.length - 1 && Math.round(value * factor) / factor >= base) {
    value /= base
    index++
  }

  // At the largest unit, keep the integer part inside the reserved space.
  // Bits can reach 999.9, bytes 1023.9 (the byte base is 1024).
  if (index === units.length - 1) {
    var ceiling = base - 1 / factor
    if (value > ceiling) value = ceiling
  }

  var text
  try {
    text = formatNumber(value, d)
  } catch (e) {
    text = value.toFixed(d)
  }
  return String(text) + " " + units[index]
}

// The widest string the readout can print for the chosen unit family and
// decimals, measured by the view with TextMetrics. The bar font is monospace;
// "Mb/s" / "MB/s" represent a four-character unit. The number uses the largest
// integer part allowed before the formatter scales to the next unit.
function widthProbe(unit, decimals, formatNumber) {
  var d = normalizeDecimals(decimals)
  var bits = normalizeUnit(unit) === "bits"
  var base = bits ? 1000 : 1024
  var number = base - Math.pow(10, -d)
  var text
  try {
    text = formatNumber(number, d)
  } catch (e) {
    text = number.toFixed(d)
  }
  return String(text) + " " + (bits ? "Mb/s" : "MB/s")
}

if (typeof module !== "undefined") {
  module.exports = {
    REFRESH_OPTIONS: REFRESH_OPTIONS,
    BITS_UNITS: BITS_UNITS,
    BYTES_UNITS: BYTES_UNITS,
    normalizeRefresh: normalizeRefresh,
    normalizeUnit: normalizeUnit,
    normalizeDecimals: normalizeDecimals,
    normalizeLayout: normalizeLayout,
    normalizeMarker: normalizeMarker,
    normalizeBold: normalizeBold,
    parseSample: parseSample,
    computeRates: computeRates,
    formatRate: formatRate,
    widthProbe: widthProbe
  }
}
