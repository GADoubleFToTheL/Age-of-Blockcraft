#!/usr/bin/env python3
"""xctl.py click X Y | key NAME  -- Maus/Taste im X-Bildschirm aus $DISPLAY auslösen (XTest)."""
import ctypes, sys, time
x11 = ctypes.CDLL("libX11.so.6"); xtst = ctypes.CDLL("libXtst.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XStringToKeysym.restype = ctypes.c_ulong
d = ctypes.c_void_p(x11.XOpenDisplay(None))
assert d.value, "kein Display"
def flush(): x11.XFlush(d); time.sleep(0.15)
if sys.argv[1] == "click":
    x, y = int(sys.argv[2]), int(sys.argv[3])
    xtst.XTestFakeMotionEvent(d, -1, x, y, 0); flush()
    xtst.XTestFakeMotionEvent(d, -1, x + 1, y + 1, 0); flush()
    xtst.XTestFakeButtonEvent(d, 1, 1, 0); flush()
    xtst.XTestFakeButtonEvent(d, 1, 0, 0); flush()
elif sys.argv[1] == "hold":
    flush(); xtst.XTestFakeButtonEvent(d, 1, 1, 0); flush(); time.sleep(float(sys.argv[2]))
    xtst.XTestFakeButtonEvent(d, 1, 0, 0); flush()
elif sys.argv[1] == "close":  # wie ein Klick auf das X am Fenster
    class Msg(ctypes.Structure):
        _fields_ = [("type", ctypes.c_int), ("serial", ctypes.c_ulong), ("send_event", ctypes.c_int), ("display", ctypes.c_void_p),
            ("window", ctypes.c_ulong), ("message_type", ctypes.c_ulong), ("format", ctypes.c_int), ("data", ctypes.c_long * 5), ("pad", ctypes.c_long * 16)]
    x11.XInternAtom.restype = ctypes.c_ulong; x11.XDefaultRootWindow.restype = ctypes.c_ulong
    root = x11.XDefaultRootWindow(d); r = ctypes.c_ulong(); parent = ctypes.c_ulong(); kids = ctypes.POINTER(ctypes.c_ulong)(); n = ctypes.c_uint()
    x11.XQueryTree(d, ctypes.c_ulong(root), ctypes.byref(r), ctypes.byref(parent), ctypes.byref(kids), ctypes.byref(n))
    for i in range(n.value):
        m = Msg(33, 0, 1, d.value, kids[i], x11.XInternAtom(d, b"WM_PROTOCOLS", 0), 32)
        a = ctypes.POINTER(ctypes.c_ulong)(); c = ctypes.c_int(); x11.XGetWMProtocols(d, ctypes.c_ulong(kids[i]), ctypes.byref(a), ctypes.byref(c))
        m.data[0] = a[0] if c.value else 0  # ohne Fensterverwaltung merkt sich Godot hier 0 statt WM_DELETE_WINDOW
        x11.XSendEvent(d, ctypes.c_ulong(kids[i]), 0, 0, ctypes.byref(m))
    flush()
else:
    code = x11.XKeysymToKeycode(d, ctypes.c_ulong(x11.XStringToKeysym(sys.argv[2].encode())))
    xtst.XTestFakeKeyEvent(d, code, 1, 0); flush()
    xtst.XTestFakeKeyEvent(d, code, 0, 0); flush()
x11.XCloseDisplay(d)
