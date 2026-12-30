# Net Speed Monitor

A bar plugin for Omarchy that displays live download and upload speeds. In the horizontal layout download comes first and upload second; the readout never changes width when the rates change.

Inspired by the classic Net Speed Monitor for Windows by Florian Gilles.

## Preview

| Horizontal layout (default) | Vertical layout |
| --- | --- |
| ![Horizontal readout: download 12.4 Mb/s, upload 1.2 Mb/s](docs/preview-horizontal.png) | ![Vertical readout: upload 842.50 KB/s above download 9.36 MB/s](docs/preview-vertical.png) |

The horizontal preview uses the default settings. The vertical preview uses the optional `KB/s` unit, two decimals and bold rates. Numbers and decimal separators follow the current Omarchy language.

## Features

- Download on the left and upload on the right in the horizontal layout; upload above download in the vertical layout.
- Horizontal layout by default, vertical layout available in the settings card.
- Optional bold rates: values, units and direction markers turn bold together.
- Direction markers: arrows (`↓`/`↑`) or letters (`D:`/`U:`).
- **Fixed width**: every arrow and value has a reserved slot, measured from the widest possible string for the current font, weight, language and settings. The width never depends on the displayed rates.
- Units in bits per second (`Kb/s`, `Mb/s`, …) or bytes per second (`KB/s`, `MB/s`, …). The smallest displayed unit is always `Kb/s` or `KB/s`.
- 0 to 3 decimal places, written with the current Omarchy language.
- Refresh every 0.5, 1, 2 or 5 seconds.
- One click opens the settings; changes apply immediately and are saved to `shell.json`.
- No root access, no Python at runtime and no probe packets.

## Installation

Requires an Omarchy installation with third-party shell plugin support.

```bash
omarchy plugin add https://github.com/BenoitEirik/omarchy-net-speed-monitor --enable
```

The widget is placed in the right section of the bar by default. To move it to another section later — for example, the left section:

```bash
omarchy bar move io.github.benoiteirik.net-speed-monitor --section left
```

Replace `left` with the section you want.

To update the plugin:

```bash
omarchy plugin update io.github.benoiteirik.net-speed-monitor
omarchy restart shell
```

## Uninstall

```bash
omarchy plugin remove io.github.benoiteirik.net-speed-monitor
```

## Display and layouts

```text
↓ 12.4 Mb/s   ↑ 1.2 Mb/s
```

- In the **horizontal** layout, download is on the left and upload is on the right.
- In the **vertical** layout, upload is above and download is below.
- With **Direction markers** set to `U: / D:`, the horizontal readout becomes `D: 12.4 Mb/s   U: 1.2 Mb/s`; the vertical layout puts `U:` above `D:`.
- The layout setting controls the readout on a horizontal (top or bottom) bar.
- On a vertical (left or right) bar, 28 px cannot fit both values, so the widget shows a speedometer glyph instead. Clicking the glyph still opens the settings.

The widget width is recalculated only when the layout, unit, decimals, weight, markers, font or language changes. It never changes with the displayed rates, so neither direction shifts when the other one changes.

### Units

| Family | Base | Units |
| --- | --- | --- |
| Bits (`Kb/s`) | 1000 | `Kb/s`, `Mb/s`, `Gb/s`, `Tb/s`, `Pb/s`, `Eb/s` |
| Bytes (`KB/s`) | 1024 | `KB/s`, `MB/s`, `GB/s`, `TB/s`, `PB/s`, `EB/s` |

A rate below 1,000 bits/s is shown as a fraction of `Kb/s` (for example `0.50 Kb/s`), and a rate below 1,024 bytes/s as a fraction of `KB/s` (for example `0.50 KB/s`). There is no bare `b/s` or `B/s` display. When rounding reaches the base (for example `999.96 Kb/s` with one decimal), the unit steps up automatically (`1.0 Mb/s`).

## Settings

| Setting | Values | Default |
| --- | --- | --- |
| Layout | Horizontal, Vertical | Horizontal |
| Direction markers | `↓ / ↑`, `U: / D:` | `↓ / ↑` |
| Bold rates | Off, On | Off |
| Refresh interval | 0.5 s, 1 s, 2 s, 5 s | 1 s |
| Unit | `Kb/s`, `KB/s` | `Kb/s` |
| Decimals | 0, 1, 2, 3 | 1 |

Settings are stored in the widget’s entry in `~/.config/omarchy/shell.json`. Changing the refresh interval starts a fresh reference sample; the first rate after the change is measured over the new interval. Layout, direction markers, bold, unit and decimals update the display immediately. Clicking elsewhere closes the settings card.

## How the speed is measured

Every `N` seconds, `bin/net-speed-sample`:

1. asks the kernel which interface carries the route to `1.1.1.1` (`ip route get`) — a route lookup sends no packets;
2. reads that interface’s `rx_bytes` and `tx_bytes` counters from `/sys/class/net/`;
3. passes the counters and the system uptime (`/proc/uptime`) to the widget.

The widget divides the difference between two samples by the elapsed time. A changed interface, reset counters or a clock that moved backwards never produce a negative spike: the next sample becomes the new reference. Without a default route or readable counters, the widget shows `--`.

- No probe packets are sent and no data leaves the machine.
- Only `sh`, `awk` and `ip` are used at runtime; no root access and no Python.
- With a VPN that carries the default route, the displayed rate is the VPN interface’s, counted once. Other interfaces (loopback, containers, bridges) are not summed.

## Development

```bash
git clone https://github.com/BenoitEirik/omarchy-net-speed-monitor.git \
  ~/Projects/omarchy-net-speed-monitor
ln -s ~/Projects/omarchy-net-speed-monitor \
  ~/.config/omarchy/plugins/io.github.benoiteirik.net-speed-monitor
omarchy plugin enable io.github.benoiteirik.net-speed-monitor
omarchy bar put io.github.benoiteirik.net-speed-monitor --section right
```

The project folder is itself a valid plugin (`omarchy plugin validate .`).

After changing QML only, `omarchy-shell shell reloadPlugins` reloads the plugin. After changing `Model.js`, use `omarchy restart shell` so the JavaScript module is loaded fresh as well.

### Tests

Tests require Node.js and Python 3.

```bash
omarchy plugin validate .
node --test tests/model.test.js
python3 -m unittest discover -s tests
omarchy agent look plugin .
```

The Node tests cover settings, sample parsing, rate calculation, unit thresholds, rounding and the widest-string width probe. The Python tests run the collector against a fake `ip` command and a fake sysfs.

Commit messages follow Conventional Commits, for example `feat: …`, `fix: …`, `docs: …` and `test: …`. README and commit messages are kept in English.

## License

MIT — see [LICENSE](LICENSE).
