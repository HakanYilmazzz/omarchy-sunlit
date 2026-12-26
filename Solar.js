.pragma library
// Offline sun position, after NOAA's general solar position calculations.

function radians(d) { return d * Math.PI / 180 }

function dayOfYear(y, m, d) {
  var cum = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
  var leap = (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0
  return cum[m - 1] + d + (m > 2 && leap ? 1 : 0)
}

// t: {year, month, day, hour, minute, second}   p: {lat, lon, tz}
function altitude(t, p) {
  var gamma = (2 * Math.PI / 365) * (dayOfYear(t.year, t.month, t.day) - 1 + (t.hour - 12) / 24)
  var eqtime = 229.18 * (0.000075 + 0.001868 * Math.cos(gamma) - 0.032077 * Math.sin(gamma)
    - 0.014615 * Math.cos(2 * gamma) - 0.040849 * Math.sin(2 * gamma))
  var decl = 0.006918 - 0.399912 * Math.cos(gamma) + 0.070257 * Math.sin(gamma)
    - 0.006758 * Math.cos(2 * gamma) + 0.000907 * Math.sin(2 * gamma)
    - 0.002697 * Math.cos(3 * gamma) + 0.00148 * Math.sin(3 * gamma)
  var tst = t.hour * 60 + t.minute + t.second / 60 + eqtime + 4 * p.lon - 60 * p.tz
  var ha = radians(tst / 4 - 180)
  var lat = radians(p.lat)
  var s = Math.sin(lat) * Math.sin(decl) + Math.cos(lat) * Math.cos(decl) * Math.cos(ha)
  return Math.asin(Math.max(-1, Math.min(1, s))) * 180 / Math.PI
}

// 0% at civil dusk (-6°), 100% from 45° up, along a sine curve in between.
function brightness(alt, floor) {
  var b = alt <= -6 ? 0 : alt >= 45 ? 100 : Math.round(100 * Math.sin((alt + 6) / 51 * Math.PI / 2))
  return Math.max(floor, Math.min(100, b))
}

// Sunrise and sunset as minutes of the day; -1 when there is none.
function sunTimes(y, m, d, p) {
  function at(minute) {
    return altitude({ year: y, month: m, day: d, hour: Math.floor(minute / 60), minute: minute % 60, second: 0 }, p)
  }
  var rise = -1, set = -1, prev = at(0)
  for (var i = 1; i < 1440; i++) {
    var alt = at(i)
    if (prev < 0 && alt >= 0 && rise < 0) rise = i
    if (prev >= 0 && alt < 0) set = i
    prev = alt
  }
  return { rise: rise, set: set }
}
