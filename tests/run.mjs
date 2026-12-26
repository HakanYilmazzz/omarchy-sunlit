// node tests/run.mjs
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { readFileSync, readdirSync } from "node:fs"

const root = new URL("..", import.meta.url).pathname
const read = (path) => readFileSync(root + path, "utf8")
const Solar = new Function(read("Solar.js").replace(".pragma library", "") + "\nreturn { altitude, brightness, sunTimes }")()

// Sun position: overhead at the equator at the equinox, and known sunrise times.
const near = (actual, expected, tolerance) => assert.ok(Math.abs(actual - expected) <= tolerance, `${actual} is not near ${expected}`)
near(Solar.altitude({ year: 2026, month: 3, day: 20, hour: 12, minute: 7, second: 0 }, { lat: 0, lon: 0, tz: 0 }), 90, 1)
const london = Solar.sunTimes(2026, 6, 21, { lat: 51.5, lon: -0.12, tz: 1 })
near(london.rise, 4 * 60 + 43, 10)
near(london.set, 21 * 60 + 21, 10)
assert.deepEqual(Solar.sunTimes(2026, 12, 21, { lat: 78, lon: 15, tz: 1 }), { rise: -1, set: -1 })

// Brightness curve
assert.equal(Solar.brightness(-20, 10), 10)
assert.equal(Solar.brightness(60, 10), 100)
for (let a = -10; a < 60; a++) assert.ok(Solar.brightness(a + 1, 0) >= Solar.brightness(a, 0))

// Time zone to coordinates
const locate = (zone) => execFileSync("bash", [root + "location.sh", zone], { encoding: "utf8" }).trim().split("\t")
near(Number(locate("Europe/Istanbul")[0]), 41.02, 0.01)
near(Number(locate("America/New_York")[1]), -74.01, 0.01)
near(Number(locate("Australia/Sydney")[0]), -33.87, 0.01)
near(Number(locate("Asia/Calcutta")[1]), 88.37, 0.01)
assert.deepEqual(locate("UTC"), [""])

// Every catalog has English's keys and placeholders, and the QML uses no others.
const english = JSON.parse(read("i18n/en.json"))
const marks = (text) => (text.match(/%\d/g) || []).sort().join()
for (const file of readdirSync(root + "i18n")) {
  const catalog = JSON.parse(read("i18n/" + file))
  assert.deepEqual(Object.keys(catalog), Object.keys(english), file)
  for (const key in english) assert.equal(marks(catalog[key]), marks(english[key]), `${file} ${key}`)
}
for (const file of ["BarWidget.qml", "SunlitPanel.qml"])
  for (const [, key] of read(file).matchAll(/strings\.t\("([^"]+)"\)/g)) assert.ok(key in english, `${file} ${key}`)

console.log("ok")
