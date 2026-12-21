// Keep the Tridactyl command line within half of the page viewport and avoid
// flashing the input row before the first completion results are ready.
(() => {
  "use strict";

  if (window.__quteCommandlineLayout) {
    return;
  }
  window.__quteCommandlineLayout = true;

  const REVEAL_TIMEOUT_MS = 120;
  const ESCAPE_RACE_MS = 100;
  const PENDING_HIDE_RACE_MS = 150;
  const CANCEL_FOCUS_TIMEOUT_MS = 80;
  const CANCEL_SETTLE_MS = 300;
  const CANCEL_FALLBACK_MS = 400;
  let iframe = null;
  let iframeHidden = true;
  let iframeObserver = null;
  let frameObserver = null;
  let observedFrameDocument = null;
  let revealTimer = 0;
  let raceTimer = 0;
  let focusTimer = 0;
  let cancelFallbackTimer = 0;
  let raceUntil = 0;
  let cancelEpoch = 0;
  let cancelInFlight = false;
  let pending = false;

  function getFrameDocument() {
    try {
      return iframe?.contentWindow?.document || null;
    } catch {
      return null;
    }
  }

  function updateMaxHeight() {
    const frameDocument = getFrameDocument();
    const root = frameDocument?.documentElement;
    if (!root) {
      return;
    }
    const holder = frameDocument.getElementById("command-line-holder");
    const holderHeight = holder ? holder.getBoundingClientRect().height : 22;
    const available = Math.max(
      0,
      Math.floor(window.innerHeight * 0.5 - Math.ceil(holderHeight) - 3),
    );
    root.style.setProperty("--qute-cmdline-max-height", `${available}px`);
  }

  function hasCandidates(frameDocument) {
    if (!frameDocument) {
      return false;
    }
    return Boolean(frameDocument.querySelector("#completions .option"));
  }

  function clearTimer(timer) {
    if (timer) {
      window.clearTimeout(timer);
    }
  }

  function clearPending() {
    clearTimer(revealTimer);
    revealTimer = 0;
    if (!pending) {
      return;
    }
    pending = false;
    iframe?.removeAttribute("data-qute-pending");
  }

  function markSuppressed() {
    clearTimer(revealTimer);
    revealTimer = 0;
    pending = true;
    iframe?.setAttribute("data-qute-pending", "true");
  }

  function revealIfReady() {
    if (pending && hasCandidates(getFrameDocument())) {
      clearPending();
    }
  }

  function hideVisibleCommandLine() {
    if (!iframe || iframe.classList.contains("hidden")) {
      return;
    }
    if (typeof tri !== "undefined" && tri.commandline_content) {
      tri.commandline_content.hide_and_blur();
    } else {
      iframe.classList.add("hidden");
      iframe.setAttribute("style", "height: 0px !important;");
    }
  }

  function finishCancel(epoch) {
    if (epoch !== cancelEpoch) {
      return;
    }
    cancelInFlight = false;
    clearTimer(cancelFallbackTimer);
    cancelFallbackTimer = 0;
    clearTimer(focusTimer);
    focusTimer = 0;
    hideVisibleCommandLine();
    raceUntil = 0;
    clearPending();
  }

  function requestCancel() {
    raceUntil = Math.max(raceUntil, performance.now() + CANCEL_SETTLE_MS);
    markSuppressed();
    if (cancelInFlight) {
      return;
    }
    cancelInFlight = true;
    const epoch = ++cancelEpoch;
    cancelFallbackTimer = window.setTimeout(() => {
      if (epoch !== cancelEpoch) {
        return;
      }
      cancelFallbackTimer = 0;
      cancelEpoch += 1;
      cancelInFlight = false;
      clearTimer(focusTimer);
      focusTimer = 0;
      hideVisibleCommandLine();
      raceUntil = 0;
      clearPending();
    }, CANCEL_FALLBACK_MS);
    try {
      if (typeof tri !== "undefined" && tri.messaging) {
        Promise.resolve(
          tri.messaging.messageOwnTab("commandline_cmd", "hide_and_clear"),
        )
          .catch(() => {})
          .then(() => finishCancel(epoch));
      } else {
        const frameDocument = getFrameDocument();
        frameDocument?.dispatchEvent(new Event("tridactyl-close-commandline"));
        finishCancel(epoch);
      }
    } catch {
      finishCancel(epoch);
    }
  }

  function scheduleFocusFallback() {
    if (focusTimer || cancelInFlight) {
      return;
    }
    focusTimer = window.setTimeout(() => {
      focusTimer = 0;
      if (
        cancelInFlight ||
        !iframe ||
        iframe.classList.contains("hidden") ||
        performance.now() >= raceUntil
      ) {
        return;
      }
      requestCancel();
    }, CANCEL_FOCUS_TIMEOUT_MS);
  }

  function onFrameFocus() {
    if (performance.now() < raceUntil || cancelInFlight) {
      markSuppressed();
      requestCancel();
    }
  }

  function observeFrameDocument(frameDocument) {
    if (!frameDocument || frameDocument === observedFrameDocument) {
      return;
    }
    frameObserver?.disconnect();
    observedFrameDocument = frameDocument;
    frameObserver = null;
    frameDocument.addEventListener("focusin", onFrameFocus);
    const completions = frameDocument.getElementById("completions");
    if (!completions) {
      return;
    }
    frameObserver = new MutationObserver(revealIfReady);
    frameObserver.observe(completions, { childList: true, subtree: true });
  }

  function cancelRacingShow() {
    raceUntil = Math.max(raceUntil, performance.now() + ESCAPE_RACE_MS);
    markSuppressed();
    if (iframe && !iframe.classList.contains("hidden")) {
      suppressRacedShow();
      return;
    }
    scheduleRaceCleanup(ESCAPE_RACE_MS);
  }

  function suppressRacedShow() {
    raceUntil = Math.max(raceUntil, performance.now() + CANCEL_SETTLE_MS);
    markSuppressed();
    scheduleFocusFallback();
  }

  function scheduleRaceCleanup(delay) {
    clearTimer(raceTimer);
    raceTimer = window.setTimeout(() => {
      raceTimer = 0;
      if (cancelInFlight) {
        return;
      }
      if (!iframe || iframe.classList.contains("hidden")) {
        raceUntil = 0;
        clearPending();
      }
    }, delay);
  }

  function finishPending() {
    revealTimer = 0;
    if (!pending) {
      return;
    }
    const frameDocument = getFrameDocument();
    if (hasCandidates(frameDocument)) {
      clearPending();
      return;
    }
    const input = frameDocument?.getElementById("tridactyl-input");
    if (
      !frameDocument ||
      !input ||
      (!input.value && frameDocument.activeElement !== input)
    ) {
      // Escape can race Tridactyl's asynchronous command-line show and leave
      // an unfocused, empty panel behind; close it instead of revealing it.
      requestCancel();
      return;
    }
    clearPending();
  }

  function onIframeVisibilityChange() {
    if (!iframe) {
      return;
    }
    const hidden = iframe.classList.contains("hidden");
    if (hidden === iframeHidden) {
      return;
    }
    iframeHidden = hidden;
    if (hidden) {
      if (pending && !cancelInFlight) {
        // Tridactyl can hide a pending command line on Escape and still show it
        // again later from the in-flight open; treat a quick re-show as raced.
        raceUntil = Math.max(
          raceUntil,
          performance.now() + PENDING_HIDE_RACE_MS,
        );
        markSuppressed();
        scheduleRaceCleanup(PENDING_HIDE_RACE_MS);
        return;
      }
      clearPending();
      return;
    }
    if (performance.now() < raceUntil || cancelInFlight) {
      suppressRacedShow();
      return;
    }
    const frameDocument = getFrameDocument();
    observeFrameDocument(frameDocument);
    updateMaxHeight();
    if (hasCandidates(frameDocument)) {
      clearPending();
      return;
    }
    markSuppressed();
    revealTimer = window.setTimeout(finishPending, REVEAL_TIMEOUT_MS);
  }

  function bindIframe(nextIframe) {
    if (iframe === nextIframe) {
      return;
    }
    iframeObserver?.disconnect();
    iframeObserver = null;
    frameObserver?.disconnect();
    frameObserver = null;
    observedFrameDocument = null;
    cancelEpoch += 1;
    cancelInFlight = false;
    clearTimer(raceTimer);
    raceTimer = 0;
    clearTimer(focusTimer);
    focusTimer = 0;
    clearTimer(cancelFallbackTimer);
    cancelFallbackTimer = 0;
    raceUntil = 0;
    clearPending();
    iframe = nextIframe;
    iframeHidden = true;
    if (!iframe) {
      return;
    }
    iframeObserver = new MutationObserver(onIframeVisibilityChange);
    iframeObserver.observe(iframe, {
      attributes: true,
      attributeFilter: ["class"],
    });
    iframe.addEventListener("load", () => {
      observeFrameDocument(getFrameDocument());
      updateMaxHeight();
    });
    onIframeVisibilityChange();
  }

  function watchForIframe() {
    const root = document.documentElement;
    if (!root) {
      document.addEventListener("DOMContentLoaded", watchForIframe, {
        once: true,
      });
      return;
    }
    const documentObserver = new MutationObserver(() => {
      bindIframe(document.getElementById("cmdline_iframe"));
    });
    documentObserver.observe(root, { childList: true });
    bindIframe(document.getElementById("cmdline_iframe"));
  }

  if (typeof tri !== "undefined") {
    // Called by the normal-mode Escape mapping in tridactylrc.
    tri.quteEscape = cancelRacingShow;
  }

  window.addEventListener(
    "resize",
    () => {
      updateMaxHeight();
    },
    { passive: true },
  );
  watchForIframe();
})();
