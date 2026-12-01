"""Drives the TUI through a pseudo-terminal and prints selected frames.

Usage: tui_test.py LAUNCHER, where LAUNCHER is a bash script that starts the menu
in a fake environment (see tests/README.md)."""
import os, pty, sys, time, select, re
UP, DOWN, RIGHT, LEFT, ENTER = "\x1b[A", "\x1b[B", "\x1b[C", "\x1b[D", "\r"
script = sys.argv[1]
keys = [
    (DOWN, 0.3), (ENTER, 0.6),                 # Darstellung
    (DOWN, 0.2), (DOWN, 0.2), (DOWN, 0.2), (DOWN, 0.2), (DOWN, 0.2),   # -> GlowStrength (index 5)
    (LEFT, 0.2), (LEFT, 0.2), (LEFT, 1.0),     # 100 -> 85, then idle -> apply
    ("?", 0.6), ("x", 0.4),                     # help popup and back
    ("q", 0.4),                                 # back to main
    (UP, 0.2), (ENTER, 0.6),                    # Gesten
    (" ", 1.0),                                 # toggle windows off
    (" ", 1.0),                                 # and on again
    (DOWN, 0.2), (DOWN, 0.2), (ENTER, 0.5),    # new gesture
    ("zoom\r", 1.0),                            # name, opens editor
    (DOWN, 0.2), (RIGHT, 0.8),                  # Fingers 3 -> 4? (conflict check)
    ("q", 0.4), ("q", 0.4), ("q", 0.8),
]
pid, fd = pty.fork()
if pid == 0:
    os.environ.update(TERM="xterm-256color", COLUMNS="80", LINES="24")
    os.execvp("bash", ["bash", script])
import fcntl, termios, struct
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
out = b""
def pump(t):
    global out
    end = time.time() + t
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.05)
        if r:
            try: out += os.read(fd, 65536)
            except OSError: return
time.sleep(0.2); pump(1.5)
for k, t in keys:
    os.write(fd, k.encode()); pump(t)
pump(1.0)
_, status = os.waitpid(pid, 0)
text = out.decode("utf-8", "replace")
frames = text.split("\x1b[H")
def clean(f): return re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", f)
for i in (3, 12, 13, 17, 22, len(frames)-1):
    if i < len(frames):
        print(f"===== frame {i}"); print(clean(frames[i])[:1900])
print("EXIT", os.waitstatus_to_exitcode(status), "alt-screen left:", "\x1b[?1049l" in text, "cursor shown:", text.rstrip().endswith("\x1b[?1049l") or "\x1b[?25h" in text[-50:])
