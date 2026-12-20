// ==UserScript==
// @name         Advanced Content Blocker Picker
// @namespace    http://tampermonkey.net/
// @version      1.0.0
// @description  Interactive CSS selector picker for Advanced Content Blocker
// @author       Frestein (fresteinart@gmail.com)
// @match        *://*/*
// @grant        GM_setClipboard
// @grant        unsafeWindow
// @run-at       document-start
// ==/UserScript==

// SPDX-FileCopyrightText: 2024-2026 Frestein <fresteinart@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

(function () {
    "use strict";

    const PICKER_ID = "acb-picker-hint";
    let pickerActive = false;
    let highlighted = null;
    let previousOutline = "";

    function escapeName(name) {
        if (typeof CSS !== "undefined" && typeof CSS.escape === "function") {
            return CSS.escape(name);
        }
        return name.replace(/[^a-zA-Z0-9_-]/g, (char) => "\\" + char);
    }

    function isUnique(selector, element) {
        try {
            const matches = document.querySelectorAll(selector);
            return matches.length === 1 && matches[0] === element;
        } catch (error) {
            return false;
        }
    }

    // Builds a stable CSS selector: prefer IDs, then short class combinations,
    // then a bounded parent path with nth-of-type disambiguation.
    function buildSelector(element) {
        if (!(element instanceof Element)) {
            return "";
        }

        if (element.id) {
            const byId = "#" + escapeName(element.id);
            if (isUnique(byId, element)) {
                return byId;
            }
        }

        const classes = Array.from(element.classList).filter(
            (name) => name.length > 1 && !/^\d/.test(name),
        );
        const tag = element.tagName.toLowerCase();

        if (classes.length > 0) {
            const byClasses = classes
                .slice(0, 2)
                .map((name) => "." + escapeName(name))
                .join("");
            if (isUnique(byClasses, element)) {
                return byClasses;
            }
            if (isUnique(tag + byClasses, element)) {
                return tag + byClasses;
            }
        }

        const parts = [];
        let node = element;

        for (let depth = 0; node instanceof Element && depth < 6; depth++) {
            let part = node.tagName.toLowerCase();

            if (node.id) {
                parts.unshift("#" + escapeName(node.id));
                break;
            }

            const firstClass = Array.from(node.classList)[0];
            if (firstClass) {
                part += "." + escapeName(firstClass);
            }

            const parent = node.parentElement;
            if (parent) {
                const siblings = Array.from(parent.children).filter(
                    (child) => child.tagName === node.tagName,
                );
                if (siblings.length > 1) {
                    part += `:nth-of-type(${siblings.indexOf(node) + 1})`;
                }
            }

            parts.unshift(part);
            const candidate = parts.join(" > ");
            if (isUnique(candidate, element)) {
                return candidate;
            }

            node = parent;
        }

        return parts.join(" > ");
    }

    function clearHighlight() {
        if (highlighted) {
            highlighted.style.outline = previousOutline;
            highlighted = null;
        }
    }

    function onPointerMove(event) {
        const element = event.target;
        if (!(element instanceof Element) || element === highlighted) {
            return;
        }

        clearHighlight();
        highlighted = element;
        previousOutline = element.style.outline;
        element.style.outline = "3px solid #ff3333";
    }

    function onPointerClick(event) {
        event.preventDefault();
        event.stopPropagation();

        const hint = document.getElementById(PICKER_ID);
        if (hint && (event.target === hint || hint.contains(event.target))) {
            stopPicker();
            return;
        }

        const selector = buildSelector(event.target);
        GM_setClipboard(selector);

        if (hint) {
            hint.textContent = `Copied: ${selector} — \\ba to save, \\bq to close`;
        }
        console.info("Advanced Content Blocker selector:", selector);
    }

    function onKeyDown(event) {
        if (event.key === "Escape") {
            stopPicker();
        }
    }

    function stopPicker() {
        if (!pickerActive) {
            return;
        }

        pickerActive = false;
        clearHighlight();
        document.removeEventListener("mousemove", onPointerMove, true);
        document.removeEventListener("click", onPointerClick, true);
        document.removeEventListener("keydown", onKeyDown, true);

        const hint = document.getElementById(PICKER_ID);
        if (hint) {
            hint.remove();
        }
    }

    function startPicker() {
        if (pickerActive) {
            stopPicker();
            return;
        }

        pickerActive = true;
        const hint = document.createElement("div");
        hint.id = PICKER_ID;
        hint.textContent = "ACB picker: hover, click to copy, \\bq to close";
        Object.assign(hint.style, {
            position: "fixed",
            top: "8px",
            left: "8px",
            zIndex: "2147483647",
            padding: "6px 10px",
            background: "#222",
            color: "#eee",
            font: "12px monospace",
            borderRadius: "4px",
            cursor: "pointer",
            maxWidth: "80vw",
        });
        (document.body || document.documentElement).appendChild(hint);
        document.addEventListener("mousemove", onPointerMove, true);
        document.addEventListener("click", onPointerClick, true);
        document.addEventListener("keydown", onKeyDown, true);
    }

    unsafeWindow.__acbStartPick = startPicker;
    unsafeWindow.__acbStopPick = stopPicker;
})();
