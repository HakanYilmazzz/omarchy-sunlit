# Sunlit

Monitor brightness that follows the sun, for the [Omarchy](https://omarchy.org) bar.

![Sunlit's panel beside the brightness curve of a day](preview.png)

Sunlit works out how high the sun is and fades your external monitors to match: full brightness by day, dimming through the evening, and your chosen minimum at night.

- **Every external monitor**, each with its own slider
- **Offline**: the sun's position is calculated on your machine, and nothing is sent anywhere
- **No setup**: your location is estimated from the system's time zone
- **Fits in**: follows your Omarchy theme and language as you change them

## Requirements

- Omarchy 4 with the Omarchy shell
- An external monitor with DDC/CI turned on in its own menu
- [`ddcutil`](https://www.ddcutil.com), which comes with Omarchy

If no monitor shows up, check that `ddcutil` is installed and finds it:

```bash
ddcutil detect
```

Built-in laptop displays don't speak DDC/CI and aren't supported.

## Install

```bash
omarchy plugin add https://github.com/HakanYilmazzz/omarchy-sunlit --enable
```

Sunlit starts in Sun mode, so your monitors' brightness changes once it is enabled.

## Use

| Action | Result |
| --- | --- |
| Click the icon | Open the panel |
| Middle-click the icon | Back to Sun mode |
| Drag or scroll a slider | Set that monitor and switch to Custom mode |

| Mode | Brightness |
| --- | --- |
| Sun | Follows the sun, from your minimum up to 100% |
| Night | Your minimum |
| Day | 100% |
| Custom | What you set by hand, remembered for each monitor |

### Location

The time zone's main city is used by default. If you live far from it, set your own coordinates:

```bash
omarchy-shell sunlit location 48.86 2.35
omarchy-shell sunlit autoLocation   # back to the time zone
```

### Commands

These can be bound to keys:

```bash
omarchy-shell sunlit popup          # open or close the panel
omarchy-shell sunlit mode auto      # auto, night or day
omarchy-shell sunlit set DP-1 60    # one monitor, in percent
omarchy-shell sunlit status         # the current state as JSON
```

Settings are kept in `~/.config/sunlit/settings.json`. The folder and the file can be read only by you.

## Themes and languages

![The panel in six Omarchy themes](docs/themes.png)

![The panel in Turkish, German and Japanese](docs/languages.png)

English, Turkish, German, French, Spanish, Italian, Brazilian Portuguese, Russian, Japanese and Simplified Chinese are included. Other languages show English. To add or correct one, edit its file in [`i18n/`](i18n) and open a pull request.

## Remove

```bash
omarchy plugin remove io.github.hakanyilmazzz.sunlit
rm -r ~/.config/sunlit              # your settings, if you no longer want them
```

Your monitors keep the brightness they had.

## Develop

```bash
node tests/run.mjs
omarchy plugin validate .
omarchy agent look plugin .
```

## License

[MIT](LICENSE)
