// Delete the URL of the selected command-line completion from Firefox
// history and bookmarks, then refresh the completion list.
(async () => {
  const tokens =
    typeof JS_ARGS !== "undefined" && JS_ARGS.length > 0
      ? JS_ARGS.filter(Boolean)
      : [String(typeof JS_ARG !== "undefined" ? JS_ARG || "" : "")];
  const url = [...tokens]
    .reverse()
    .find((token) => /^(?:[a-z][a-z0-9+.-]*:\/\/|about:|file:)/i.test(token));
  if (!url) {
    return;
  }

  try {
    await tri.browserBg.history.deleteUrl({ url });
  } catch (error) {
    console.error("delete-completion history:", error);
  }

  try {
    const bookmarks = await tri.browserBg.bookmarks.search({ url });
    for (const bookmark of bookmarks || []) {
      if (bookmark.url) {
        await tri.browserBg.bookmarks.remove(bookmark.id);
      }
    }
  } catch (error) {
    console.error("delete-completion bookmark:", error);
  }

  try {
    const exstr = await tri.messaging.messageOwnTab(
      "commandline_frame",
      "getContent",
    );
    await tri.messaging.messageOwnTab(
      "commandline_frame",
      "refresh_completions",
      [exstr],
    );
  } catch (error) {
    console.error("delete-completion refresh:", error);
  }
})();
