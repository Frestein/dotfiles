// ==UserScript==
// @name         YouTube SponsorBlock
// @version      2.0.0
// @description  Skip, prompt, or mark SponsorBlock segments by category
// @author       Frestein (frestein@tuta.io)
// @match        *://*.youtube.com/*
// @exclude      *://*.youtube.com/subscribe_embed?*
// @grant        none
// @run-at       document-idle
// @noframes
// ==/UserScript==

// SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

(function () {
  "use strict";

  // Per-category behavior: "skip" (automatic), "prompt" (ask), "mark"
  // (progress bar only), or "off".
  const CATEGORY_ACTIONS = {
    sponsor: "skip",
    selfpromo: "skip",
    interaction: "skip",
    intro: "skip",
    outro: "skip",
    filler: "skip",
    preview: "prompt",
    music_offtopic: "prompt",
    poi_highlight: "mark",
    chapter: "mark",
  };

  const CATEGORY_COLORS = {
    sponsor: "#00d400",
    selfpromo: "#ffff00",
    interaction: "#cc00ff",
    intro: "#00ffff",
    outro: "#0202ed",
    preview: "#008fd6",
    music_offtopic: "#ff9900",
    filler: "#7300ff",
    poi_highlight: "#ff1684",
    chapter: "#ffd700",
  };

  const DEFAULT_ACTION = "off";
  const DEFAULT_COLOR = "#888888";
  const POLL_INTERVAL = 500;
  const ACTION_TYPES = ["skip", "mute", "full", "poi"];

  const segmentCache = new Map();
  const autoSkipped = new Set();
  const prompted = new Set();

  let currentVideoID = null;
  let currentSegments = [];
  let loadedVideoID = null;
  let markersVideoID = null;
  let markersDuration = 0;
  let promptElement = null;
  let promptSegmentKey = null;

  function actionFor(segment) {
    return CATEGORY_ACTIONS[segment.category] || DEFAULT_ACTION;
  }

  function segmentKey(videoID, segment) {
    return `${videoID}:${segment.category}:${segment.segment[0]}:${segment.segment[1]}`;
  }

  function getVideoID() {
    const url = new URL(window.location.href);
    if (url.pathname.startsWith("/shorts/")) {
      return url.pathname.split("/")[2] || null;
    }
    if (url.pathname.startsWith("/embed/")) {
      return url.pathname.split("/")[2] || null;
    }
    return url.searchParams.get("v");
  }

  function getVideo() {
    const video =
      document.querySelector("video.html5-main-video") ||
      document.querySelector("video");
    if (!video || !Number.isFinite(video.duration) || video.duration <= 0) {
      return null;
    }
    return video;
  }

  function normalizeSegments(data) {
    if (!Array.isArray(data)) return [];

    const seen = new Set();
    return data.filter((segment) => {
      if (!Array.isArray(segment.segment) || segment.segment.length !== 2) {
        return false;
      }
      const [start, end] = segment.segment;
      if (!Number.isFinite(start) || !Number.isFinite(end) || end < start) {
        return false;
      }
      const key = segmentKey("", segment);
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    });
  }

  function fetchSegments(videoID) {
    if (!segmentCache.has(videoID)) {
      const params = new URLSearchParams({
        videoID,
        actionTypes: JSON.stringify(ACTION_TYPES),
      });
      const request = fetch(
        `https://sponsor.ajay.app/api/skipSegments?${params}`,
      )
        .then((response) => {
          if (response.status === 404) return [];
          if (!response.ok) {
            throw new Error(`HTTP ${response.status}`);
          }
          return response.json();
        })
        .then(normalizeSegments)
        .catch((error) => {
          console.warn(
            `SponsorBlock: failed to fetch segments for ${videoID}: ${error}`,
          );
          return [];
        });
      segmentCache.set(videoID, request);
    }
    return segmentCache.get(videoID);
  }

  function clearMarkers() {
    document
      .querySelectorAll(".sponsorblock-marker")
      .forEach((marker) => marker.remove());
    document
      .querySelectorAll(".ytp-progress-bar[data-sponsorblock-markers]")
      .forEach((bar) => delete bar.dataset.sponsorblockMarkers);
    markersVideoID = null;
    markersDuration = 0;
  }

  function updateMarkers(videoID, segments, duration) {
    const progressBar = document.querySelector(".ytp-progress-bar");
    if (!progressBar) return;

    if (
      markersVideoID === videoID &&
      markersDuration === duration &&
      progressBar.dataset.sponsorblockMarkers === "1"
    ) {
      return;
    }

    clearMarkers();
    markersVideoID = videoID;
    markersDuration = duration;
    progressBar.dataset.sponsorblockMarkers = "1";

    for (const segment of segments) {
      const action = actionFor(segment);
      if (action === "off") continue;

      const [start, end] = segment.segment;
      const startPercent = Math.max(0, Math.min(100, (start / duration) * 100));
      const endPercent = Math.max(0, Math.min(100, (end / duration) * 100));
      const widthPercent = Math.max(0, endPercent - startPercent);

      const marker = document.createElement("div");
      marker.className = "sponsorblock-marker";
      marker.title = `${segment.category} (${action})`;
      Object.assign(marker.style, {
        position: "absolute",
        left: `${startPercent}%`,
        width: end === start ? "4px" : `${Math.max(widthPercent, 0.1)}%`,
        height: "45%",
        backgroundColor: CATEGORY_COLORS[segment.category] || DEFAULT_COLOR,
        opacity: action === "mark" ? "0.9" : "0.65",
        pointerEvents: "none",
        zIndex: 10,
        top: "2px",
      });
      progressBar.appendChild(marker);
    }
  }

  function ensurePromptElement() {
    if (promptElement) return promptElement;

    const container = document.createElement("div");
    Object.assign(container.style, {
      position: "fixed",
      right: "24px",
      bottom: "80px",
      zIndex: 9999,
      display: "none",
      alignItems: "center",
      gap: "8px",
      padding: "10px 12px",
      borderRadius: "8px",
      background: "rgba(0, 0, 0, 0.85)",
      color: "#ffffff",
      font: "14px/1.3 sans-serif",
    });

    const label = document.createElement("span");
    const skipButton = document.createElement("button");
    skipButton.textContent = "Skip";
    const dismissButton = document.createElement("button");
    dismissButton.textContent = "Dismiss";

    for (const button of [skipButton, dismissButton]) {
      Object.assign(button.style, {
        border: "0",
        borderRadius: "4px",
        padding: "4px 8px",
        cursor: "pointer",
      });
    }

    container.append(label, skipButton, dismissButton);
    document.body.appendChild(container);
    promptElement = { container, label, skipButton, dismissButton };
    return promptElement;
  }

  function hidePrompt() {
    if (promptElement) {
      promptElement.container.style.display = "none";
    }
    promptSegmentKey = null;
  }

  function showPrompt(video, segment) {
    const key = segmentKey(currentVideoID, segment);
    if (promptSegmentKey === key) return;

    const { container, label, skipButton, dismissButton } =
      ensurePromptElement();
    label.textContent = `Skip ${segment.category}?`;
    skipButton.onclick = () => {
      video.currentTime = segment.segment[1];
      prompted.add(key);
      hidePrompt();
    };
    dismissButton.onclick = () => {
      prompted.add(key);
      hidePrompt();
    };
    container.style.display = "flex";
    promptSegmentKey = key;
  }

  function handleAutoSkip(video, segments) {
    if (video.paused) return false;

    for (const segment of segments) {
      if (actionFor(segment) !== "skip") continue;

      const [start, end] = segment.segment;
      if (video.currentTime < start || video.currentTime >= end) {
        continue;
      }

      const key = segmentKey(currentVideoID, segment);
      if (autoSkipped.has(key)) continue;

      autoSkipped.add(key);
      console.log(`SponsorBlock: skipped ${segment.category} ${start}-${end}`);
      video.currentTime = end;
      hidePrompt();
      return true;
    }
    return false;
  }

  function handlePrompt(video, segments) {
    const segment = segments.find((candidate) => {
      if (actionFor(candidate) !== "prompt") return false;
      const [start, end] = candidate.segment;
      return (
        video.currentTime >= start &&
        video.currentTime < end &&
        !prompted.has(segmentKey(currentVideoID, candidate))
      );
    });

    if (segment) {
      showPrompt(video, segment);
    } else if (promptSegmentKey) {
      hidePrompt();
    }
  }

  async function tick() {
    try {
      const videoID = getVideoID();
      const video = getVideo();
      if (!videoID || !video) {
        hidePrompt();
        return;
      }

      if (videoID !== currentVideoID) {
        currentVideoID = videoID;
        currentSegments = [];
        loadedVideoID = null;
        autoSkipped.clear();
        prompted.clear();
        clearMarkers();
        hidePrompt();
      }

      if (loadedVideoID !== videoID) {
        const segments = await fetchSegments(videoID);
        if (videoID !== currentVideoID) return;
        currentSegments = segments;
        loadedVideoID = videoID;
      }

      updateMarkers(videoID, currentSegments, video.duration);

      if (handleAutoSkip(video, currentSegments)) return;
      handlePrompt(video, currentSegments);
    } catch (error) {
      console.warn(`SponsorBlock: ${error}`);
    }
  }

  const style = document.createElement("style");
  style.textContent = `
        .ytp-progress-bar {
            position: relative !important;
        }
    `;
  document.head.appendChild(style);

  tick();
  setInterval(tick, POLL_INTERVAL);
})();
