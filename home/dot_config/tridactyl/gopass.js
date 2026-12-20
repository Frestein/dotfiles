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

  try {
    await tri.native.run(command, host);
  } catch (error) {
    console.error("gopass:", error);
  }
})();
