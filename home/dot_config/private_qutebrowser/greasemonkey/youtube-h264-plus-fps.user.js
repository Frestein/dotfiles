// ==UserScript==
// @name YouTube H.264 + FPS
// @name:ru YouTube H.264 + FPS
// @namespace https://www.youtube.com
// @version 2023.11.20.2
// @description Block VP9/AV1 codecs, with optional 30 FPS limit.
// @description:ru Блокировка VP9/AV1 с опциональным ограничением до 30 FPS.
// @match *://*.youtube.com/*
// @match *://*.youtube-nocookie.com/*
// @match *://*.youtubekids.com/*
// @license MIT
// @grant none
// @run-at document-start
// @downloadURL https://update.greasyfork.org/scripts/480137/YouTube%20H264%20%2B%20FPS.user.js
// @updateURL https://update.greasyfork.org/scripts/480137/YouTube%20H264%20%2B%20FPS.meta.js
// ==/UserScript==

// Constants for video settings
// Locally vendored to keep high-FPS streams enabled; upstream defaults to true.
const BLOCK_HIGH_FPS = false;
// Match the codec filter used in mpv: allow H.264/VP8, block VP9/AV1.
const DISALLOWED_TYPES_REGEX = /vp0?9|av0?1/i;
const FRAME_RATE_REGEX = /framerate=(\d+)/;

(function () {
  const mediaSource = window.MediaSource;

  if (!mediaSource) return;

  const originalIsTypeSupported = mediaSource.isTypeSupported.bind(mediaSource);

  mediaSource.isTypeSupported = (type) => {
    if (typeof type !== "string") return false;

    if (DISALLOWED_TYPES_REGEX.test(type)) return false;

    const frameRateMatch = FRAME_RATE_REGEX.exec(type);
    if (BLOCK_HIGH_FPS && frameRateMatch && frameRateMatch[1] > 30) {
      return false;
    }

    return originalIsTypeSupported(type);
  };
})();
