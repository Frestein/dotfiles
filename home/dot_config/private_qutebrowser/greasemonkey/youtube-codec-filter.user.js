// ==UserScript==
// @name         YouTube Codec Filter
// @namespace    https://codeberg.org/Frestein
// @version      1.0.0
// @description  Block VP9/AV1 codecs, matching the mpv profile
// @author       Frestein (fresteinart@gmail.com)
// @match        *://*.youtube.com/*
// @match        *://*.youtube-nocookie.com/*
// @match        *://*.youtubekids.com/*
// @license      GPL-3.0-or-later
// @grant        none
// @run-at       document-start
// ==/UserScript==

// SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

// Match the codec filter used in mpv: allow H.264/VP8, block VP9/AV1.
const DISALLOWED_TYPES_REGEX = /vp0?9|av0?1/i;

(function () {
  const mediaSource = window.MediaSource;

  if (!mediaSource) return;

  const originalIsTypeSupported = mediaSource.isTypeSupported.bind(mediaSource);

  mediaSource.isTypeSupported = (type) => {
    if (typeof type !== "string") return false;
    if (DISALLOWED_TYPES_REGEX.test(type)) return false;

    return originalIsTypeSupported(type);
  };
})();
