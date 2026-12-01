"""Runs the installed KWin script against mocked KWin/Kirigami modules (offscreen).

Usage: harness.py PACKAGE_DIR KWINRC SCREENSHOT_DIR (see run.sh)."""
import os, sys, glob
os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"
from PySide6.QtCore import QObject, Slot, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

HERE = os.path.dirname(os.path.abspath(__file__))
PKG, KWINRC, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
app = QGuiApplication(sys.argv)
failures = []

def read_config():
    values = {}
    for line in open(KWINRC, encoding="utf-8"):
        group, key, value = line.rstrip("\n").split("\t", 2)
        if group == "Script-appkarussell":
            values[key] = value
    return values

class KWinGlobal(QObject):
    def __init__(self, values):
        super().__init__()
        self.values = values
    @Slot(str, "QVariant", result="QVariant")
    def readConfig(self, key, default):
        return self.values.get(key, default)

def check(name, ok, detail=""):
    print(("PASS " if ok else "FAIL ") + name + (f"  ({detail})" if detail else ""))
    if not ok:
        failures.append(name)

class Session:
    def __init__(self, overrides=None):
        values = read_config(); values.update(overrides or {})
        self.engine = QQmlEngine()
        self.engine.addImportPath(os.path.join(HERE, "mocks"))
        self.engine.warnings.connect(lambda ws: [print("QMLWARN", w.toString()) for w in ws])
        self.kwin = KWinGlobal(values)
        self.engine.rootContext().setContextProperty("KWin", self.kwin)
        self.driver = self.create(os.path.join(HERE, "Driver.qml"))
        self.root = self.create(os.path.join(PKG, "contents/ui/main.qml"))
        self.wait(300)
    def create(self, path):
        component = QQmlComponent(self.engine, QUrl.fromLocalFile(path))
        obj = component.create()
        self.keep = getattr(self, "keep", []) + [component, obj]
        QQmlEngine.setObjectOwnership(obj, QQmlEngine.ObjectOwnership.CppOwnership)
        if obj is None:
            print("\n".join(e.toString() for e in component.errors())); sys.exit(2)
        return obj
    def call(self, name, *args):
        from PySide6.QtCore import QMetaObject, Q_ARG, Q_RETURN_ARG, Qt
        return self.driver.metaObject().invokeMethod  # unused
    def js(self, expression):
        from PySide6.QtQml import QQmlExpression
        e = QQmlExpression(QQmlEngine.contextForObject(self.driver), self.driver, expression)
        value, failed = e.evaluate()
        if e.hasError():
            print("JSERROR", e.error().toString())
        return value
    def wait(self, ms): QTest.qWait(ms)
    def swipe_to(self, fingers, travels, horizontal=True, step_ms=16):
        for t in travels:
            self.js(f"swipe({fingers}, {t}, {str(horizontal).lower()})"); self.wait(step_ms)
    def visible_windows(self):
        return [w for w in app.topLevelWindows() if w.isVisible()]
    def grab(self, name):
        wins = self.visible_windows()
        from PySide6.QtQml import QQmlExpression
        self.wait(200)
        for w in wins:
            path = os.path.join(OUT, name + ".png")
            QQmlExpression(self.engine.rootContext(), w, f"contentItem.grabToImage(r => r.saveToFile('{path}'))").evaluate()
        self.wait(100)
        return len(wins)
    def release(self):
        self.js("release()"); self.wait(250)
    def close(self):
        self.root.deleteLater(); self.driver.deleteLater(); self.wait(50)

def ramp(target, steps=12):
    return [target * (i + 1) / steps for i in range(steps)]

names = ["Firefox – Nachrichten", "Konsole", "Dolphin", "Kate – notes.md", "Okular", "<b>GIMP</b><img src='http://example.invalid/x.png'>"]

# 1 windows carousel: travel -80 selects the second most recent window
s = Session()
check("handlers registered (2 gestures × 2 directions)", s.js("handlerCount()") == 4, s.js("handlerCount()"))
s.js(f"setupWindows({names!r})"); s.wait(50)
s.swipe_to(3, ramp(-80))
check("overlay visible while swiping", len(s.visible_windows()) == 1)
s.grab("iconcarousel")
s.release()
check("release activates second-most-recent window", s.js("activeCaption()") == names[4], s.js("activeCaption()"))
check("overlay hidden after release", len(s.visible_windows()) == 0)

# 2 reversing over the start point keeps the overlay open; ends on the last item
s.swipe_to(3, ramp(-50, 6) + [-20, 10, 30, 50])
check("overlay survives direction change", len(s.visible_windows()) == 1)
s.release()
check("reverse swipe selects the last item", s.js("activeCaption()") == names[0], s.js("activeCaption()"))

# 3 tiny travel below threshold: no overlay
s.swipe_to(3, [-2, -4]); check("no overlay below start threshold", len(s.visible_windows()) == 0); s.release()

# 4 edge auto-scroll
s.swipe_to(3, ramp(-200, 8)); s.wait(1300)
pos_note = s.grab("iconcarousel-edge")
s.release()
check("edge scroll moved past the swipe range", s.js("activeCaption()") not in (names[0],), s.js("activeCaption()"))

# 5 window closed during gesture: selection stays on the same window
s.swipe_to(3, ramp(-140))   # position ~2.35 -> index 2
s.js("removeWindow(5)")     # remove a window that is not the selection
s.wait(30); s.release()
print("INFO after removal active =", s.js("activeCaption()"))

# 5b removing a window before the selection keeps the selection
s.swipe_to(3, ramp(-140))   # index 2 again
before = s.js("activeCaption()")
s.js("removeWindow(0)"); s.wait(30)
s.grab("after-removal"); s.release()
print("INFO removal-before: active", s.js("activeCaption()"))

# 6 activities: 4 fingers, travel -80 from current a1 goes to a2
s.swipe_to(4, ramp(-80)); s.wait(100)
s.grab("activities")
s.release()
check("activity switched to the next one", s.js("activity()") == "a2", s.js("activity()"))
s.swipe_to(4, ramp(80)); s.wait(100); s.grab("activities-back"); s.release()
check("activity switched back", s.js("activity()") == "a1", s.js("activity()"))
s.close()

# 7 every view renders
for view in ["largeicons", "thumbnailgrid", "coverswitch", "flipswitch"]:
    s = Session({"windows.View": view})
    s.js(f"setupWindows({names!r})"); s.wait(50)
    s.swipe_to(3, ramp(-90)); s.wait(200)
    check(f"view {view} shows overlay", s.grab(view) == 1)
    s.release(); s.close()

# 8 custom appearance and non-wrapping list
s = Session({"GlowColor": "#f67400", "GlowSize": "260", "IconSize": "64", "windows.Wrap": "false", "Placement": "top"})
s.js(f"setupWindows({names!r})"); s.wait(50)
s.swipe_to(3, ramp(80)); s.wait(100)   # backwards from the start: stays on item 0 without wrap
s.grab("custom-nowrap")
s.release()
check("no wrap: swiping backwards stays on the active window", s.js("activeCaption()") == names[5], s.js("activeCaption()"))
s.close()

print("FAILURES:", len(failures))
sys.exit(1 if failures else 0)
