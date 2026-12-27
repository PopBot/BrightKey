# DDC/CI & Brightness Model

## Apple Silicon `IOAVService` Transport

On Apple Silicon Macs (M1/M2/M3/M4), external DisplayPort, USB-C, and Thunderbolt-dock displays expose I2C over DisplayPort AUX via IOKit `DCPAVServiceProxy` nodes (with `Location != "Embedded"`).

BrightKey matches each `DCPAVServiceProxy` to its `CGDirectDisplayID` using a three-pass strategy:
1. Exact match on `(VendorID, ProductID, SerialNumber)` from `DisplayAttributes.ProductAttributes`.
2. Fallback match on `(VendorID, ProductID)` when serial numbers are omitted by a dock.
3. Single-external-display pairing when exactly one external display and one external `DCPAVServiceProxy` are present.

## VCP Luminance Protocol (`0x10`)

- **I2C Chip Address**: `0x37`
- **Host Data Address**: `0x51`
- **VCP Code**: `0x10` (Luminance)

### Set Luminance (`0x03`)
```
[0x84, 0x03, 0x10, highByte, lowByte, checksum]
checksum = (0x37 << 1) ^ 0x51 ^ 0x84 ^ 0x03 ^ 0x10 ^ highByte ^ lowByte
```
Rapid key-hold events are coalesced on a dedicated serial queue (`com.brightkey.ddc.io`, 35 ms throttle) so the Brightness OSD updates instantaneously while the I2C bus is never flooded.

### Get Luminance (`0x01`)
```
Request: [0x82, 0x01, 0x10, checksum]
Wait:    45 ms (per DDC/CI spec)
Reply:   [0x6E, 0x88, 0x02, result(0x00), 0x10, type, maxH, maxL, curH, curL, checksum]
```
On launch, hotplug, and wake from sleep (after a 1.5 s DisplayPort link-training settle delay), BrightKey queries VCP `0x10` so manual adjustments made on the monitor's physical OSD buttons stay in sync. If a monitor does not respond to DDC reads, BrightKey falls back to the last saved level (`50%` on first run).

## Unified Brightness Curve

| Display Capability | Level Range | Hardware (VCP `0x10`) | Gamma Multiplier |
| --- | --- | --- | --- |
| **DDC/CI (Normal)** | `0.00` … `1.00` | `0` … `maxVCP` | `1.00` (untouched) |
| **DDC/CI (Sub-Zero)** | `-0.25` … `< 0.00` | `0` | `0.15` … `1.00` |
| **Software-Only** | `0.00` … `1.00` | N/A | `0.15` … `1.00` |

- **Coarse Step**: `1/16` (`6.25%`) — matches native macOS 16-segment OSD.
- **Fine Step (`Option+Shift`)**: `1/64` (`1.5625%`) — matches native macOS quarter-steps.
- **Safety Floor**: Software gamma never drops below `0.15` (15% luminance), preventing accidental pitch-black screen lockouts. All modified gamma tables are restored automatically on quit or display disconnect.
