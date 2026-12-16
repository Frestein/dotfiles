// Loaded by the Firefox AutoConfig loader. Injects window.js into every
// browser window once it is ready.
(() => {
  "use strict";

  function inject(win) {
    if (!win || win.closed) {
      return;
    }
    try {
      Services.scriptloader.loadSubScript(
        "resource://qute-firefox/window.js",
        win,
      );
    } catch (error) {
      console.error("qute-firefox: failed to inject window script", error);
    }
  }

  const observer = {
    observe(subject, topic) {
      if (topic === "browser-delayed-startup-finished") {
        inject(subject);
      }
    },
  };

  Services.obs.addObserver(observer, "browser-delayed-startup-finished");

  for (const win of Services.wm.getEnumerator("navigator:browser")) {
    inject(win);
  }
})();
