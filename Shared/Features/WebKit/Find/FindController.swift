//
//  FindController.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import WebKit

final class FindController {
    let webView: WKWebView

    init(webView: WKWebView) {
        self.webView = webView
    }

    // MARK: - Highlight Text


    func highlight(_ searchTerm: String, completion: (() -> Void)? = nil) {
        guard !searchTerm.isEmpty else {
            clearMatches()
            completion?()
            return
        }

        // Safely encode the search term for JavaScript
        guard let data = try? JSONSerialization.data(withJSONObject: [searchTerm]),
              let encodedTerm = String(data: data, encoding: .utf8)
                else {
            return
        }

        let js = """
        (function() {
            const searchTerm = \(encodedTerm)[0];

            // Inject CSS if missing
            if (!document.getElementById('highlight-style')) {
                const style = document.createElement('style');
                style.id = 'highlight-style';
                style.textContent = `
                    mark.search-highlight {
                        background-color: yellow;
                        color: black;
                    }
                    mark.search-highlight.current {
                        background-color: orange !important;
                    }
                `;
                document.head.appendChild(style);
            }

            if (!window.findController) {
                window.findController = {
                    markInstance: new Mark(document.body),
                    matches: [],
                    currentIndex: -1
                };
            }

            const fc = window.findController;

            fc.markInstance.unmark({
                done: function() {
                    fc.markInstance.mark(searchTerm, {
                        className: "search-highlight",
                        separateWordSearch: false,
                        filter: function(node) {
                            const element = node.parentElement;
                            if (!element || !element.isConnected) return false;
                            for (let ancestor = element; ancestor; ancestor = ancestor.parentElement) {
                                const style = getComputedStyle(ancestor);
                                if (style.display === "none" || style.visibility === "hidden" ||
                                    style.visibility === "collapse" || Number(style.opacity) === 0 ||
                                    ancestor.hidden || ancestor.hasAttribute("inert")) return false;
                            }
                            const range = document.createRange();
                            range.selectNodeContents(node);
                            return Array.from(range.getClientRects()).some(rect =>
                                rect.width > 0 && rect.height > 0
                            );
                        },

                        done: function() {
                            fc.matches = Array.from(
                                document.querySelectorAll("mark.search-highlight")
                            );

                            fc.currentIndex = -1;

                            if (fc.matches.length === 0) return;

                            // Find the match closest to viewport center
                            const viewportCenter = window.innerHeight / 2;

                            let closestIndex = 0;
                            let closestDistance = Infinity;

                            fc.matches.forEach((element, index) => {
                                const rect = element.getBoundingClientRect();
                                const elementCenter = rect.top + rect.height / 2;

                                const distance = Math.abs(
                                    elementCenter - viewportCenter
                                );

                                if (distance < closestDistance) {
                                    closestDistance = distance;
                                    closestIndex = index;
                                }
                            });

                            // Select closest match
                            fc.currentIndex = closestIndex;

                            const el = fc.matches[closestIndex];
                            el.classList.add("current");

                            el.scrollIntoView({
                                behavior: "smooth",
                                block: "center"
                            });
                        }
                    });
                }
            });
        })();
        """

        webView.evaluateJavaScript(js) { _, _ in completion?() }
    }

    // MARK: - Next Match

    func nextMatch() {
        let js = """
        (function() {
            const fc = window.findController;
            if (fc && fc.matches.length > 0) {
                fc.matches[fc.currentIndex].classList.remove("current");
                fc.currentIndex = (fc.currentIndex + 1) % fc.matches.length;
                const el = fc.matches[fc.currentIndex];
                el.classList.add("current");
                el.scrollIntoView({behavior: "smooth", block: "center"});
            }
        })();
        """
        webView.evaluateJavaScript(js)
    }

    // MARK: - Previous Match

    func previousMatch() {
        let js = """
        (function() {
            const fc = window.findController;
            if (fc && fc.matches.length > 0) {
                fc.matches[fc.currentIndex].classList.remove("current");
                fc.currentIndex = (fc.currentIndex - 1 + fc.matches.length) % fc.matches.length;
                const el = fc.matches[fc.currentIndex];
                el.classList.add("current");
                el.scrollIntoView({behavior: "smooth", block: "center"});
            }
        })();
        """
        webView.evaluateJavaScript(js)
    }

    // MARK: - Clear All Matches

    func clearMatches() {
        let js = """
        (function() {
            const fc = window.findController;
            if (fc) {
                fc.markInstance.unmark();
                fc.matches = [];
                fc.currentIndex = -1;
            }
        })();
        """
        webView.evaluateJavaScript(js)
    }

    // MARK: - Count Matches

    func countMatches(completion: @escaping (Int) -> Void) {
        let js = """
        (function() {
            return window.findController && findController.matches
                ? findController.matches.length
                : 0;
        })();
        """
        webView.evaluateJavaScript(js) { result, _ in
            let count = result as? Int ?? 0
            completion(count)
        }
    }

    // MARK: - Get Current Match Index

    func getCurrentMatchIndex(completion: @escaping (Int) -> Void) {
        let js = """
        (function() {
            return window.findController
                ? findController.currentIndex + 1
                : 0;
        })();
        """
        webView.evaluateJavaScript(js) { result, _ in
            let index = result as? Int ?? 0
            completion(index)
        }
    }

    // MARK: - Get Match Info

    func getMatchInfo(completion: @escaping (Int, Int) -> Void) {
        let js = """
        (function() {
            if (window.findController) {
                return {
                    total: findController.matches.length,
                    current: findController.currentIndex + 1
                };
            }
            return { total: 0, current: 0 };
        })();
        """
        webView.evaluateJavaScript(js) { result, _ in
            if let dict = result as? [String: Any],
               let total = dict["total"] as? Int,
               let current = dict["current"] as? Int
            {
                completion(current, total)
            } else {
                completion(0, 0)
            }
        }
    }
}
