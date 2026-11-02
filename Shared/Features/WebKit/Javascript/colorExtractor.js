//
//  colorExtractor.js
//  ComfyPortal
//
//  Created by Antigravity.
//

(() => {
    "use strict";

    function parseColor(colorString) {
        if (!colorString || typeof colorString !== "string") return null;

        const str = colorString.trim().toLowerCase();
        if (str === "transparent" || str === "inherit" || str === "initial" || str === "unset") {
            return null;
        }

        // Handle rgba(...) or rgb(...)
        const rgbMatch = str.match(/rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)(?:\s*[,/]\s*([\d.]+))?\s*\)/);
        if (rgbMatch) {
            const r = parseFloat(rgbMatch[1]);
            const g = parseFloat(rgbMatch[2]);
            const b = parseFloat(rgbMatch[3]);
            const a = rgbMatch[4] !== undefined ? parseFloat(rgbMatch[4]) : 1.0;
            if (a <= 0.05) return null; // Treat nearly transparent as transparent
            return { r, g, b, a };
        }

        // Handle hex colors (#fff, #ffffff, #ffffff80)
        if (str.startsWith("#")) {
            let hex = str.slice(1);
            if (hex.length === 3 || hex.length === 4) {
                hex = hex.split("").map(c => c + c).join("");
            }
            if (hex.length === 6) {
                const num = parseInt(hex, 16);
                return {
                    r: (num >> 16) & 255,
                    g: (num >> 8) & 255,
                    b: num & 255,
                    a: 1.0
                };
            } else if (hex.length === 8) {
                const num = parseInt(hex, 16);
                const a = ((num) & 255) / 255;
                if (a <= 0.05) return null;
                return {
                    r: (num >> 24) & 255,
                    g: (num >> 16) & 255,
                    b: (num >> 8) & 255,
                    a
                };
            }
        }

        return null;
    }

    // Climbs up from an element until finding a solid background color
    function getEffectiveBgColor(el) {
        let curr = el;
        while (curr && curr !== document && curr.nodeType === Node.ELEMENT_NODE) {
            const style = window.getComputedStyle(curr);
            const parsed = parseColor(style.backgroundColor);
            if (parsed && parsed.a > 0.05) {
                return parsed;
            }
            curr = curr.parentElement;
        }
        return null;
    }

    /**
     * Extracts the primary background color of the current webpage.
     * Uses spatial sampling near the top/header area and hierarchy climbing,
     * which handles modern web apps and SPAs (like dark-mode Gmail, YouTube, Twitter)
     * where body/html may remain transparent or meta tags give misleading defaults.
     */
    window.comfyExtractBackgroundColor = function () {
        // 1. Sample key points along the very top edge of the webpage.
        // y = 1 or 2 targets the exact pixel strip that visually connects to the browser bar.
        const samplePoints = [
            { x: Math.min(window.innerWidth / 2, 300), y: 2 },
            { x: 50, y: 2 },
            { x: 2, y: 2 },
            { x: window.innerWidth - 10, y: 2 },
            { x: 50, y: 15 },
            { x: 20, y: 60 }
        ];

        for (const pt of samplePoints) {
            const el = document.elementFromPoint(pt.x, pt.y);
            if (el) {
                const bg = getEffectiveBgColor(el);
                if (bg) {
                    return formatColorResult(bg);
                }
            }
        }

        // 2. Check <body> and <html>
        if (document.body) {
            const bodyBg = getEffectiveBgColor(document.body);
            if (bodyBg) return formatColorResult(bodyBg);
        }

        if (document.documentElement) {
            const htmlBg = getEffectiveBgColor(document.documentElement);
            if (htmlBg) return formatColorResult(htmlBg);
        }

        // 3. Fallback: Check <meta name="theme-color"> only if DOM has no solid background
        const themeMeta = document.querySelector('meta[name="theme-color"]');
        if (themeMeta) {
            const parsed = parseColor(themeMeta.getAttribute("content"));
            if (parsed) return formatColorResult(parsed);
        }

        return null;
    };

    function formatColorResult(color) {
        const r = Math.round(color.r);
        const g = Math.round(color.g);
        const b = Math.round(color.b);
        const a = color.a;
        const hex = "#" + [r, g, b].map(x => x.toString(16).padStart(2, "0")).join("");
        return { r, g, b, a, hex };
    }
})();
