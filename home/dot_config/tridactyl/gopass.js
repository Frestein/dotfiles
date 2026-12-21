const INPUT_TYPES = new Set([
  "text",
  "search",
  "email",
  "url",
  "number",
  "password",
  "date",
  "tel",
]);

function isTextEntry(element) {
  if (!element || element.disabled || element.readOnly) {
    return false;
  }
  if (element.closest?.('[aria-disabled="true"]')) {
    return false;
  }
  const tag = element.nodeName?.toUpperCase();
  if (tag === "TEXTAREA") {
    return true;
  }
  if (tag === "INPUT") {
    return INPUT_TYPES.has(String(element.type || "text").toLowerCase());
  }
  return element.isContentEditable === true;
}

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
  const target = isTextEntry(active)
    ? active
    : previous && previous.isConnected && isTextEntry(previous)
      ? previous
      : null;

  const restoreNormal = async () => {
    try {
      await tri.excmds.unfocus();
      await tri.excmds.mode("normal");
    } catch (error) {
      console.error("gopass:", error);
    }
  };

  let inputMode = false;
  try {
    if (!target) {
      await tri.excmds.fillcmdline_tmp(3000, "# gopass: no focused input");
      return;
    }
    if (target !== active) {
      tri.dom.focus(target);
    }
    await tri.excmds.mode("input");
    inputMode = true;

    const result = await tri.native.run(command, host);
    if (Number(result?.code ?? 0) !== 0) {
      await restoreNormal();
      inputMode = false;
    }
  } catch (error) {
    console.error("gopass:", error);
    if (inputMode) {
      await restoreNormal();
    }
  }
})();
