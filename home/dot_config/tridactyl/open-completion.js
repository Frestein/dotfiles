// Execute the current command-line value with the focused completion. Keep
// tabopen in the background so the command line stays usable for opening
// several completions without leaving the current tab.
(async () => {
  const tabopenCommands = new Set(["tabopen", "t", "tabnew"]);
  let command = "";
  try {
    command = await tri.messaging.messageOwnTab(
      "commandline_frame",
      "getContent",
    );
  } catch (error) {
    console.error("qute completion open:", error);
    return;
  }

  const trimmed = String(command || "").trim();
  const match = /^(\S+)(?:\s+([\s\S]*))?$/.exec(trimmed);
  if (!match) {
    return;
  }

  const name = match[1];
  let rest = (match[2] || "").trim();
  if (tabopenCommands.has(name) && !/(?:^|\s)-b(?:\s|$)/.test(rest)) {
    rest = rest ? `-b ${rest}` : "-b";
  }

  const finalCommand = rest ? `${name} ${rest}` : name;
  try {
    await tri.messaging.messageOwnTab("commandline_cmd", "store_ex_string", [
      finalCommand,
    ]);
  } catch (error) {
    console.error("qute completion history:", error);
  }

  try {
    await tri.messaging.messageOwnTab("controller_content", "acceptExCmd", [
      finalCommand,
      "commandline",
    ]);
  } catch (error) {
    console.error("qute completion execute:", error);
  }
})();
