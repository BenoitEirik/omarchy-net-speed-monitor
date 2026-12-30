"use strict"

const test = require("node:test")
const assert = require("node:assert/strict")
const Model = require("../Model.js")

const plain = (value, digits) => value.toFixed(digits)
const french = (value, digits) => value.toFixed(digits).replace(".", ",")

test("settings normalize to the offered choices", () => {
  assert.equal(Model.normalizeRefresh(undefined), 1000)
  assert.equal(Model.normalizeRefresh("250"), 500)
  assert.equal(Model.normalizeRefresh("1400"), 1000)
  assert.equal(Model.normalizeRefresh("1600"), 2000)
  assert.equal(Model.normalizeRefresh("99999"), 5000)
  assert.equal(Model.normalizeUnit("bytes"), "bytes")
  assert.equal(Model.normalizeUnit("anything"), "bits")
  assert.equal(Model.normalizeDecimals(-2), 0)
  assert.equal(Model.normalizeDecimals("2"), 2)
  assert.equal(Model.normalizeDecimals(9), 3)
  assert.equal(Model.normalizeDecimals("x"), 1)
  assert.equal(Model.normalizeLayout("vertical"), "vertical")
  assert.equal(Model.normalizeLayout("diagonal"), "horizontal")
  assert.equal(Model.normalizeMarker("letters"), "letters")
  assert.equal(Model.normalizeMarker("arrows"), "arrows")
  assert.equal(Model.normalizeMarker("weird"), "arrows")
  assert.equal(Model.normalizeBold(undefined), false)
  assert.equal(Model.normalizeBold("false"), false)
  assert.equal(Model.normalizeBold(true), true)
  assert.equal(Model.normalizeBold("true"), true)
  assert.equal(Model.normalizeBold(1), true)
})

test("collector output is parsed strictly", () => {
  assert.deepEqual(Model.parseSample("wlan0 1200 3400 1234.56\n"), {
    iface: "wlan0", rx: 1200, tx: 3400, uptime: 1234.56
  })
  assert.deepEqual(Model.parseSample("- 0 0 12.5"), {
    iface: "", rx: 0, tx: 0, uptime: 12.5
  })
  assert.equal(Model.parseSample(""), null)
  assert.equal(Model.parseSample("wlan0 1 2"), null)
  assert.equal(Model.parseSample("wlan0 -1 2 3"), null)
  assert.equal(Model.parseSample("wlan0 1 2 3 4"), null)
  assert.equal(Model.parseSample("bad/name 1 2 3"), null)
  assert.equal(Model.parseSample("wlan0 1 2 nan"), null)
})

test("rates use the elapsed time and reset cleanly", () => {
  const first = { iface: "wlan0", rx: 1000, tx: 500, uptime: 10 }
  const second = { iface: "wlan0", rx: 3000, tx: 1500, uptime: 12 }

  const baseline = Model.computeRates(null, first)
  assert.equal(baseline.rxRate, 0)
  assert.equal(baseline.txRate, 0)
  assert.equal(baseline.sample, first)

  const rates = Model.computeRates(first, second)
  assert.equal(rates.rxRate, 1000)
  assert.equal(rates.txRate, 500)
  assert.equal(rates.sample, second)

  const changedLink = Model.computeRates(first, { iface: "eth0", rx: 3000, tx: 1500, uptime: 12 })
  assert.equal(changedLink.rxRate, 0)
  assert.equal(changedLink.txRate, 0)

  const counterReset = Model.computeRates(first, { iface: "wlan0", rx: 100, tx: 200, uptime: 12 })
  assert.equal(counterReset.rxRate, 0)
  assert.equal(counterReset.txRate, 0)

  const noClock = Model.computeRates(first, { iface: "wlan0", rx: 5000, tx: 5000, uptime: 10 })
  assert.equal(noClock.rxRate, 0)
  assert.equal(noClock.txRate, 0)

  const noLink = Model.computeRates(first, { iface: "", rx: 0, tx: 0, uptime: 12 })
  assert.equal(noLink.rxRate, -1)
  assert.equal(noLink.txRate, -1)
  assert.equal(noLink.sample, null)
  assert.equal(Model.computeRates(first, null).rxRate, -1)
})

test("formatting uses bits or bytes with the right base", () => {
  assert.equal(Model.formatRate(-1, "bits", 1, plain), "--")
  assert.equal(Model.formatRate(null, "bytes", 2, plain), "--")
  // The smallest displayed unit is Kb/s or KB/s, never a bare bit or byte.
  assert.equal(Model.formatRate(0, "bits", 1, plain), "0.0 Kb/s")
  assert.equal(Model.formatRate(0, "bytes", 0, plain), "0 KB/s")
  assert.equal(Model.formatRate(500, "bits", 2, plain), "4.00 Kb/s")
  assert.equal(Model.formatRate(500, "bytes", 1, plain), "0.5 KB/s")
  // The old formatter printed this as "949,00 B/s"; it must stay in KB/s.
  assert.equal(Model.formatRate(949, "bytes", 2, french), "0,93 KB/s")
  assert.equal(Model.formatRate(2038, "bytes", 2, french), "1,99 KB/s")

  // 125 000 B/s = 1 000 000 bit/s, and 122.07 KB/s.
  assert.equal(Model.formatRate(125000, "bits", 1, plain), "1.0 Mb/s")
  assert.equal(Model.formatRate(125000, "bytes", 1, plain), "122.1 KB/s")
  assert.equal(Model.formatRate(125000, "bytes", 1, french), "122,1 KB/s")
  assert.equal(Model.formatRate(1000000, "bits", 3, plain), "8.000 Mb/s")
  assert.equal(Model.formatRate(1024, "bytes", 0, plain), "1 KB/s")

  // Bytes switch at 1024, so 1023 KB/s keeps four digits.
  assert.equal(Model.formatRate(1023 * 1024, "bytes", 0, plain), "1023 KB/s")
})

test("rounding up crosses the unit boundary instead of printing 1000 or 1024", () => {
  // 999.96 Kb/s = 999 960 bit/s = 124 995 B/s.
  assert.equal(Model.formatRate(124995, "bits", 1, plain), "1.0 Mb/s")
  // 1023.96 KB/s = 1023.96 * 1024 B/s.
  assert.equal(Model.formatRate(1023.96 * 1024, "bytes", 1, plain), "1.0 MB/s")
  // 999.4 Kb/s = 999 400 bit/s = 124 925 B/s.
  assert.equal(Model.formatRate(124925, "bits", 0, plain), "999 Kb/s")
  assert.equal(Model.formatRate(124937.5, "bits", 0, plain), "1 Mb/s")
})

test("huge values stay inside the three or four integer digits reserved", () => {
  assert.equal(Model.formatRate(Number.MAX_VALUE, "bits", 1, plain), "999.9 Eb/s")
  assert.equal(Model.formatRate(Number.MAX_VALUE, "bytes", 3, plain), "1023.999 EB/s")
})

test("the width probe is the widest string the readout can print", () => {
  assert.equal(Model.widthProbe("bits", 0, plain), "999 Mb/s")
  assert.equal(Model.widthProbe("bits", 1, plain), "999.9 Mb/s")
  assert.equal(Model.widthProbe("bits", 3, plain), "999.999 Mb/s")
  assert.equal(Model.widthProbe("bytes", 0, plain), "1023 MB/s")
  assert.equal(Model.widthProbe("bytes", 1, plain), "1023.9 MB/s")
  assert.equal(Model.widthProbe("bytes", 3, plain), "1023.999 MB/s")
  assert.equal(Model.widthProbe("bytes", 2, french), "1023,99 MB/s")
})
