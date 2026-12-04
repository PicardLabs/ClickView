"""Forward Maya's own Qt keyboard and mouse events to ClickView.

Run in Maya's Script Editor with:
    import clickview_maya_bridge
    clickview_maya_bridge.install()

This observes events already delivered to Maya and does not request macOS
Accessibility or Input Monitoring permission.
"""

import json
import socket

try:
    from PySide6 import QtCore, QtGui, QtWidgets
except ImportError:
    from PySide2 import QtCore, QtGui, QtWidgets

HOST = "127.0.0.1"
PORT = 45821
_filter = None
_current_modifiers = QtCore.Qt.NoModifier
_pressed_modifier_keys = set()


def _send(payload):
    try:
        message = (json.dumps(payload, separators=(",", ":")) + "\n").encode("utf-8")
        with socket.create_connection((HOST, PORT), timeout=0.08) as connection:
            connection.sendall(message)
    except OSError:
        # ClickView may not be running; Maya should continue unaffected.
        pass


def _modifier_text(modifiers):
    result = ""
    # Maya's Qt layer reports the macOS Command and Control modifiers with
    # these two roles reversed, so normalize them before sending to ClickView.
    if modifiers & QtCore.Qt.ControlModifier:
        result += "⌘"
    if modifiers & QtCore.Qt.AltModifier:
        result += "⌥"
    if modifiers & QtCore.Qt.MetaModifier:
        result += "⌃"
    if modifiers & QtCore.Qt.ShiftModifier:
        result += "⇧"
    return result


def _key_text(event):
    key = event.key()
    special = {
        QtCore.Qt.Key_Left: "←", QtCore.Qt.Key_Right: "→",
        QtCore.Qt.Key_Up: "↑", QtCore.Qt.Key_Down: "↓",
        QtCore.Qt.Key_Home: "Home", QtCore.Qt.Key_End: "End",
        QtCore.Qt.Key_PageUp: "PageUp", QtCore.Qt.Key_PageDown: "PageDown",
        QtCore.Qt.Key_Backspace: "⌫", QtCore.Qt.Key_Delete: "⌦",
        QtCore.Qt.Key_Return: "↩", QtCore.Qt.Key_Enter: "↩",
        QtCore.Qt.Key_Tab: "tab", QtCore.Qt.Key_Escape: "esc",
        QtCore.Qt.Key_Space: "Space",
    }
    if key == 96:
        return "grave"
    if key in special:
        return special[key]
    # Qt uses the ASCII value for letter and number key constants. Maya can
    # leave event.text() empty when Command/Control is held, so translate the
    # key value directly instead of falling through to Key67-style labels.
    if 65 <= key <= 90 or 48 <= key <= 57:
        return chr(key)
    for number in range(1, 13):
        if key == getattr(QtCore.Qt, "Key_F{}".format(number)):
            return "F{}".format(number)
    text = event.text()
    return text.upper() if text else "Key{}".format(event.key())


def _is_modifier_key(event):
    return event.key() in {
        QtCore.Qt.Key_Shift, QtCore.Qt.Key_Control, QtCore.Qt.Key_Alt,
        QtCore.Qt.Key_Meta, QtCore.Qt.Key_CapsLock,
    }


def _modifier_key_text(event):
    # Match the normalized Maya modifier mapping used by _modifier_text().
    if event.key() == QtCore.Qt.Key_Control:
        return "⌘"
    if event.key() == QtCore.Qt.Key_Meta:
        return "⌃"
    if event.key() == QtCore.Qt.Key_Shift:
        return "⇧"
    if event.key() == QtCore.Qt.Key_Alt:
        return "⌥"
    if event.key() == QtCore.Qt.Key_CapsLock:
        return "Caps Lock"
    return _key_text(event)


def _modifier_flag_for_key(key):
    if key == QtCore.Qt.Key_Control:
        return QtCore.Qt.ControlModifier
    if key == QtCore.Qt.Key_Meta:
        return QtCore.Qt.MetaModifier
    if key == QtCore.Qt.Key_Shift:
        return QtCore.Qt.ShiftModifier
    if key == QtCore.Qt.Key_Alt:
        return QtCore.Qt.AltModifier
    return QtCore.Qt.NoModifier


def _tracked_modifiers():
    modifiers = QtCore.Qt.NoModifier
    for key in _pressed_modifier_keys:
        modifiers |= _modifier_flag_for_key(key)
    return modifiers


class _ClickViewFilter(QtCore.QObject):
    def eventFilter(self, watched, event):
        global _current_modifiers
        if event.type() == QtCore.QEvent.KeyPress:
            if _is_modifier_key(event):
                _pressed_modifier_keys.add(event.key())
            modifiers = event.modifiers() | _tracked_modifiers()
            _current_modifiers = modifiers
            # Do not send a modifier as a separate display event. Maya sends
            # the modifier press before the modified key, and sending both
            # would briefly replace the chord with a standalone modifier.
            # The modified key below carries the complete chord instead.
            if not _is_modifier_key(event):
                _send({"type": "key", "text": _modifier_text(modifiers) + _key_text(event)})
        elif event.type() == QtCore.QEvent.KeyRelease:
            if _is_modifier_key(event):
                _pressed_modifier_keys.discard(event.key())
            _current_modifiers = event.modifiers() | _tracked_modifiers()
        elif event.type() == QtCore.QEvent.MouseButtonPress:
            button = event.button()
            modifiers = _modifier_text(event.modifiers() | _tracked_modifiers())
            if button == QtCore.Qt.LeftButton:
                _send({"type": "click", "button": "left", "modifiers": modifiers})
            elif button == QtCore.Qt.RightButton:
                _send({"type": "click", "button": "right", "modifiers": modifiers})
            elif button == QtCore.Qt.MiddleButton:
                _send({"type": "click", "button": "middle", "modifiers": modifiers})
        return False


def install():
    global _filter
    app = QtWidgets.QApplication.instance()
    if app is None:
        return False
    uninstall()
    _filter = _ClickViewFilter(app)
    app.installEventFilter(_filter)
    print("ClickView Maya bridge installed; ClickView must be running on localhost port {}.".format(PORT))
    return True


def uninstall():
    global _filter
    app = QtWidgets.QApplication.instance()
    if app is not None and _filter is not None:
        app.removeEventFilter(_filter)
    _filter = None


# Maya's Script Editor Source action executes this file directly.
install()
