# Net Speed Monitor

A bar widget for Omarchy that shows download first and upload second, keeping both readings in place no matter how the rates change.

![Net Speed Monitor in the bar](preview.png)

## Features

- Download first, upload to the right in the horizontal layout.
- Horizontal (default) or vertical layout, chosen from the settings card.
- Bits per second (`Kb/s`, `Mb/s`, …) or bytes per second (`KB/s`, `MB/s`, …). The smallest displayed unit is always `Kb/s` or `KB/s`.
- 0 to 3 decimal places, using Omarchy’s language for the decimal separator and digits.
- Optional **bold** rates: values and units turn bold while the arrows stay regular.
- Refresh every 0.5, 1, 2 or 5 seconds.
- **Fixed width**: every value and arrow has a reserved slot sized for the widest possible string with the current settings. The widget width never depends on the displayed rates.
- One click opens the settings; changes apply immediately and are saved to `shell.json`.

## Installation

From GitHub, once the repository is published:

```bash
omarchy plugin add https://github.com/<your-account>/omarchy-net-speed-monitor
```

To work on the plugin from a local clone, link the project folder into Omarchy’s plugins directory:

```bash
ln -s ~/Projects/omarchy-net-speed-monitor \
  ~/.config/omarchy/plugins/benoiteirik.net-speed-monitor
omarchy plugin enable benoiteirik.net-speed-monitor
omarchy bar put benoiteirik.net-speed-monitor --section right
```

The widget goes to the right section by default. The project folder is itself a valid plugin (`omarchy plugin validate .`).

After changing QML only, `omarchy-shell shell reloadPlugins` reloads the plugin. After changing `Model.js`, use `omarchy restart shell` so the JavaScript module is loaded fresh as well.

## Display

```text
↓ 12.4 Mb/s   ↑ 1.2 Mb/s
```

- In the **horizontal** layout, download is on the left and upload is on the right.
- In the **vertical** layout, download is above and upload is below.
- On an actual vertical bar, where 28 px cannot fit both values, the widget shows a speedometer glyph; clicking it still opens the settings.

The unit families are:

| Family | Base | Units |
| --- | --- | --- |
| Bits (`Kb/s`) | 1000 | `Kb/s`, `Mb/s`, `Gb/s`, `Tb/s`, `Pb/s`, `Eb/s` |
| Bytes (`KB/s`) | 1024 | `KB/s`, `MB/s`, `GB/s`, `TB/s`, `PB/s`, `EB/s` |

A rate below 1,000 bits/s is therefore shown as a fraction of `Kb/s` (for example `0.50 Kb/s`), and a rate below 1,024 bytes/s as a fraction of `KB/s` (for example `0.50 KB/s`). When rounding reaches the base (for example `999.96 Kb/s` with one decimal), the unit steps up automatically (`1.0 Mb/s`).

## Settings

| Setting | Values | Default |
| --- | --- | --- |
| Layout | Horizontal, Vertical | Horizontal |
| Rate weight | Normal, Bold | Normal |
| Refresh | 0.5 s, 1 s, 2 s, 5 s | 1 s |
| Unit | `Kb/s`, `KB/s` | `Kb/s` |
| Decimals | 0, 1, 2, 3 | 1 |

Settings are stored in the widget’s entry in `~/.config/omarchy/shell.json`. Changing the refresh interval starts a new reference sample; changing the unit, decimals or layout updates the display immediately. Clicking elsewhere closes the settings card.

## How the speed is measured

Every `N` seconds, `bin/net-speed-sample`:

1. asks the kernel which interface carries the route to `1.1.1.1` (`ip route get`) — a route lookup sends no packets;
2. reads that interface’s `rx_bytes` and `tx_bytes` counters from `/sys/class/net/`;
3. passes the counters and the system uptime (`/proc/uptime`) to the widget.

The widget divides the difference between two samples by the elapsed time. A changed interface, reset counters or a clock that moved backwards never produce a negative spike: the next sample becomes the new reference. Without a default route or readable counters, the widget shows `--`.

- No probe packets are sent and no data leaves the machine.
- No root access and no Python; only `sh`, `awk` and `ip` are used.
- With a VPN that carries the default route, the displayed rate is the VPN interface’s, counted once. Other interfaces (loopback, containers, bridges) are not summed.

## Tests and development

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
