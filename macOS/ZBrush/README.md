# ClickView bridge for ZBrush 2022

ZBrush 2022 does not expose the same macOS global event tap used by ClickView. The bridge therefore runs inside ZBrush as a ZScript and forwards the events that ZBrush itself reports to ClickView on localhost.

## First step: verify ZBrush event values

1. Start ClickView.
2. In ZBrush 2022, open the ZScript palette and load `clickview_zbrush_probe.txt`.
3. Click **ClickView Event Probe**.
4. Press a few letter keys, modifier-plus-letter combinations, arrow keys, and left-click in the canvas.
5. Note the event and key values shown by ZBrush.

The probe is intentionally separate from the bridge because ZBrush's `View Keyboard Status` control returns numeric values whose exact mapping differs from normal macOS key codes. Once those values are confirmed, the production bridge can translate them reliably instead of displaying a raw ZBrush value.

Right-click forwarding is intentionally not included.
