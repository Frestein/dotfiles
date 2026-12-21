// Send the current hostname to the native gopass helper. Credentials never
// enter Tridactyl; only the hostname and fixed mode flags are passed through.
(async () => {
  const args =
    typeof JS_ARGS !== "undefined" ? JS_ARGS.map(String).filter(Boolean) : [];
  const mode = args[0] || "";
  const usernameSource = args[1] || "";
  const modes = new Set(["login", "username", "password", "otp"]);
  const sources = new Set(["path", "secret"]);

  if (!modes.has(mode) || (usernameSource && !sources.has(usernameSource))) {
    return;
  }

  const host = window.location.hostname;
  if (!host) {
    return;
  }

  let command = `~/.local/bin/gopass-menu --url-stdin --mode ${mode} --require-window-class firefox`;
  if (usernameSource) {
    command += ` --username-source ${usernameSource}`;
  }

  const active = tri.dom.activeElement();
  const previous = tri.dom.getLastUsedInput();
  const target =
    active && tri.dom.isTextEditable(active)
      ? active
      : previous && previous.isConnected && tri.dom.isTextEditable(previous)
        ? previous
        : null;

  try {
    if (!target) {
      await tri.excmds.fillcmdline_tmp(3000, "# gopass: no focused input");
      return;
    }
    if (target !== active) {
      tri.dom.focus(target);
    }
    await tri.excmds.mode("input");

    const result = await tri.native.run(command, host);
    if (Number(result?.code ?? 0) !== 0) {
      await tri.excmds.unfocus();
      await tri.excmds.mode("normal");
    }
  } catch (error) {
    console.error("gopass:", error);
  }
})();
