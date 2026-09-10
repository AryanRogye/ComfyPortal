//
//  PageSnapshotService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//


import WebKit

public struct PageSnapshot: Equatable, Identifiable, Sendable {
    public let id = UUID()

    public let snapshot: String
    public var error: Error?

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }
}

/// This enum is responsible for generating a snapshot based on the users page
enum PageSnapshotService {

    static let removePopupsJS = """
    (() => {
        const dismiss = document.querySelector('button[aria-label="Dismiss"]');
        if (dismiss) dismiss.click();
    })();
    """

    @MainActor
    public static func getPageSnapshot(
        webView: WKWebView,
        completionHandler: @Sendable @escaping (PageSnapshot) -> Void
    ) {
        /// first dismiss any modals
        webView.evaluateJavaScript(Self.dismissModalsJS) { _, _ in
            webView.evaluateJavaScript(Self.removePopupsJS) { _, _ in
                webView.evaluateJavaScript(Self.dismissModalsJS) { _, _ in
                    /// grab snapshots
                    webView.evaluateJavaScript(Self.miniPageSnapshotJS) { result, error in
                        if let str = result as? String {
                            completionHandler(.init(snapshot: str, error: error))
                        } else {
                            completionHandler(.init(snapshot: "", error: error))
                        }
                    }
                }
            }
        }
    }

    static let dismissModalsJS = """
    (() => {
    // Remove aria modals
    document.querySelectorAll('[aria-modal="true"]').forEach(el => el.remove());
    
    // Remove high z-index fixed overlays (the "open in app" walls)
    document.querySelectorAll('*').forEach(el => {
        const s = window.getComputedStyle(el);
        if ((s.position === 'fixed' || s.position === 'absolute') 
            && parseInt(s.zIndex) > 100
            && el.getBoundingClientRect().height > window.innerHeight * 0.3) {
            el.remove();
        }
    });
    
    // Re-enable scrolling (sites often lock body scroll behind modals)
    document.body.style.overflow = '';
    document.documentElement.style.overflow = '';
    })();
    """

    static let miniPageSnapshotJS = """
    (() => {
    const isVisible = (el) => {
        const rect = el.getBoundingClientRect();
        const style = window.getComputedStyle(el);
    
        return (
            rect.width > 0 &&
            rect.height > 0 &&
            style.display !== 'none' &&
            style.visibility !== 'hidden' &&
            Number(style.opacity) !== 0
        );
    };
    
    const isTopMost = (el) => {
        const rect = el.getBoundingClientRect();
    
        const points = [
            [rect.left + rect.width / 2, rect.top + rect.height / 2],
            [rect.left + 8, rect.top + 8],
            [rect.right - 8, rect.bottom - 8]
        ];
    
        return points.some(([x, y]) => {
            if (
                x < 0 ||
                y < 0 ||
                x > window.innerWidth ||
                y > window.innerHeight
            ) {
                return false;
            }
    
            const top = document.elementFromPoint(x, y);
    
            return (
                top === el ||
                el.contains(top) ||
                top?.contains(el)
            );
        });
    };
    
    const getRole = (el) => {
        const explicit = el.getAttribute('role');
        if (explicit) return explicit;
    
        const tag = el.tagName.toLowerCase();
        const typeMap = {
            a: 'link', button: 'button', textarea: 'textbox',
            select: 'combobox', nav: 'navigation', main: 'main',
            header: 'banner', footer: 'contentinfo', aside: 'complementary',
            section: 'region', article: 'article', form: 'form',
            ul: 'list', ol: 'list', li: 'listitem',
            h1: 'heading', h2: 'heading', h3: 'heading',
            h4: 'heading', h5: 'heading', h6: 'heading',
            img: 'image', table: 'table', tr: 'row',
            td: 'cell', th: 'columnheader', dialog: 'dialog',
        };
    
        if (tag === 'input') {
            const t = (el.type || 'text').toLowerCase();
            if (['button','submit','reset'].includes(t)) return 'button';
            if (t === 'checkbox') return 'checkbox';
            if (t === 'radio') return 'radio';
            return 'textbox';
        }
    
        return typeMap[tag] || null;
    };
    
    const getName = (el) => {
        return (
            el.getAttribute('aria-label') ||
            el.getAttribute('alt') ||
            el.getAttribute('placeholder') ||
            el.getAttribute('title') ||
            (el.id ? document.querySelector(`label[for="${el.id}"]`)?.innerText : null) ||
            ''
        ).trim().replace(/\\s+/g, ' ');
    };
    
    const getLevel = (el) => {
        const tag = el.tagName.toLowerCase();
        const ariaLevel = el.getAttribute('aria-level');
        if (ariaLevel) return ariaLevel;
    
        const match = tag.match(/^h([1-6])$/);
        return match ? match[1] : null;
    };
    
    const BLOCK_ROLES = new Set([
        'navigation','main','banner','contentinfo','complementary',
        'region','article','form','list','table','row','dialog',
        'heading','link','button','textbox','checkbox','radio',
        'combobox','image','listitem','cell','columnheader'
    ]);
    
    const SKIP_TAGS = new Set([
        'script','style','noscript','svg','path','meta','head',
        'html','body','br','hr','iframe'
    ]);
    
    const lines = [];
    const seen = new WeakSet();
    
    const getOwnText = (el) => {
        let text = '';
    
        for (const node of el.childNodes) {
            if (node.nodeType === Node.TEXT_NODE) {
                text += node.textContent;
            }
        }
    
        return text.trim().replace(/\\s+/g, ' ');
    };
    
    const walk = (el, depth) => {
        if (!el || el.nodeType !== Node.ELEMENT_NODE) return;
        if (SKIP_TAGS.has(el.tagName.toLowerCase())) return;
        if (seen.has(el)) return;
        if (!isVisible(el)) return;
    
        const covered = !isTopMost(el);
        const coveredAttr = covered ? ' [covered=true]' : '';
    
        seen.add(el);
    
        const role = getRole(el);
        const name = getName(el);
        const level = getLevel(el);
        const indent = '  '.repeat(depth);
    
        let line = null;
    
        if (role && BLOCK_ROLES.has(role)) {
            const label = name ? `"${name.slice(0, 80)}"` : '';
            const levelAttr = level ? ` [level=${level}]` : '';
    
            const innerText =
                el.innerText?.trim().replace(/\\s+/g, ' ').slice(0, 120) || '';
    
            const textPart =
                innerText &&
                !el.querySelector('h1,h2,h3,h4,h5,h6,p,li,a,button,input,select,textarea')
                    ? ` "${innerText}"`
                    : (label || '');
    
            line = `${indent}- ${role}${textPart}${levelAttr}${coveredAttr}`;
        } else {
            const ownText = getOwnText(el).slice(0, 120);
    
            if (ownText.length > 4) {
                line = `${indent}- text "${ownText}"${coveredAttr}`;
            }
        }
    
        if (line) {
            lines.push(line);
    
            for (const child of el.children) {
                walk(child, depth + 1);
            }
        } else {
            for (const child of el.children) {
                walk(child, depth);
            }
        }
    };
    
    for (const child of document.body.children) {
        walk(child, 0);
    }
    
    if (lines.length <= 1) {
        const text = document.body.innerText
            ?.trim()
            .replace(/\\s+/g, ' ')
            .slice(0, 2000);
    
        return text ? `Text fallback:\\n${text}` : lines.join('\\n');
    }
    
    return lines.slice(0, 300).join('\\n');
    })();
    """
}
