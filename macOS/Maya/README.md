# ClickView Maya bridge

This macOS-only bridge forwards keyboard and mouse events already delivered to Maya into the running ClickView application over localhost. It does not request macOS Accessibility or Input Monitoring permission itself.

## Use

1. Start ClickView.
2. Open Maya's Script Editor.
3. Load `clickview_maya_bridge.py` and run it.

The bridge installs a Maya Qt event filter and forwards keyboard chords plus left, right, and middle mouse clicks. ClickView listens on localhost port `45821`. If ClickView is not running, Maya continues normally.

To remove the filter during the current Maya session, run:

```python
import clickview_maya_bridge
clickview_maya_bridge.uninstall()
```
