# ICOMON Kitchen Scale — Protocol Notes

Notes from static analysis of `Nutridays_1.3.0_APKPure.apk` (package `com.icomon.nutridays`)
and cross-check with the open-source `eigger/hass-icscale` integration.

## GATT profile

| Role | UUID |
| --- | --- |
| Service | `0000FFB0-0000-1000-8000-00805F9B34FB` |
| Notify (scale -> app) | `0000FFB2-0000-1000-8000-00805F9B34FB` |
| Write (app -> scale) | `0000FFB1-0000-1000-8000-00805F9B34FB` |
| File write (firmware/food images) | `0000FFB4-0000-1000-8000-00805F9B34FB` |

Device Information service `0000180A-...` is optionally present
(`2A29` manufacturer, `2A24` model, `2A25` serial, `2A26` firmware).

## Weight notification — kitchen frame (8 bytes)

```
[0]  0xAC  header
[1]  package type: 0xCA = stable, 0xCE = unstable/live, 0xCC = unit changed
[2]  flag: bit0 = sign (1 = negative), bits1..3 = precision (0..7)
[3..5] weight magnitude, 24-bit big-endian
[6]  unit code
[7]  checksum = (b2 + b3 + b4 + b5 + b6) & 0xFF
```

```
grams = (+/-) magnitude / 10^precision
```

Example: `AC CA 02 00 04 D2 00 D8`
-> precision 1, magnitude 0x04D2 = 1234 -> **123.4 g**
-> checksum 0x02+0x00+0x04+0xD2+0x00 = 0xD8

### Unit codes

| Code | Unit |
| --- | --- |
| 0 | g |
| 1 | ml |
| 2 | lb |
| 3 | oz |
| 4 | mg |
| 5 | ml (milk) |
| 6 | fl oz (water) |
| 7 | fl oz (milk) |

## Weight notification — coffee frame (long variant, > 14 bytes)

Some ICOMON coffee scales use a longer frame:

```
[2]      status: high nibble = sign, low nibble == 1 -> stable
[3..6]   magnitude = (b3 & 0x0F)<<24 | b4<<16 | b5<<8 | b6
```

```
grams = (+/-) magnitude / 1000
```

Auto-detect by notification length: 8 bytes -> kitchen frame, > 14 bytes -> coffee frame.

## Write commands (simple/kitchen variant)

From `ICKitchenScaleWorker` / `ICKitchenScaleGeneralWorker` (encode command IDs):

| Cmd | Meaning | Notes |
| --- | --- | --- |
| 1 | set nutrition command | nutrition app feature |
| 2 | tare | `setShelling()` |
| 3 | set unit | payload `{unit: 0..7}` |
| 4 | power off | |
| 5 | set weight | input weight to scale |
| 208 | set user info (general V2) | user id, time, RNI |
| 210 | set setting (general V2) | `{type, param}` |
| 212 | read history | |

Exact byte layout of command frames is produced by native `libICBleProtocol.so`;
capture with an Android HCI snoop log to confirm before implementing.

## Practical notes

- BLE scales accept **one central connection** at a time. Force-stop / disconnect
  the official app (or toggle phone Bluetooth) before connecting with another app.
- Scale likely advertises as `MY_SCALE*` / local name in the scan response with
  service `FFB0`. Confirm from an nRF Connect scan.
- `MTU` base is 20 in the SDK; notification rate is roughly 5–10 Hz (measure).
- Do not ship ICOMON's native `.so` (proprietary); implement the parser above.

## App pairing lock (v10)

- Crema stores the first scale it successfully connects to under
  `crema.boundScaleId` / `crema.boundScaleName` in `SharedPreferences`.
- After that, scanning lists only the paired device, connects to it
  automatically and rejects any other device in `ScaleController.connect`.
- The lock is cleared from the connect sheet with **Pair a different scale**
  (or the `forgetBoundScale` method), which removes the saved keys and rescans.
