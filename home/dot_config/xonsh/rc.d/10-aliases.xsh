import os

_zapret = os.path.expanduser("~/zapret")
if os.access(os.path.join(_zapret, "install.sh"), os.X_OK):
    aliases["zapret-config"] = os.path.join(_zapret, "install.sh")
    aliases["zapret-utils"] = os.path.join(_zapret, "utils-zapret.sh")
del _zapret
