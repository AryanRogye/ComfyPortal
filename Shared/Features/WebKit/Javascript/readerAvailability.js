//
//  readerAvailability.js
//
//  Answers one question: "is this page an article we could show in reader mode?"
//  It only looks at the page. It never changes it. reader.js does the real extraction.
//
//  Usage: window.comfyIsReaderAvailable()  ->  true or false
//
//  Call it after the page has loaded, because it needs real sizes and positions.
//  On sites that change pages without reloading, call it again after the URL changes.
//
//  This works the way Safari does it:
//    1. Does the page say it is an article, and is that article big enough?
//    2. If not, poke a few spots where article text usually sits. From each spot, walk
//       up through the parents until one holds enough text that all looks the same.
//    3. Throw that block out if it looks like a feed, a list of links, or search results.
//
(() => {
    // An article has to be at least this big on screen, in CSS pixels.
    const MIN_WIDTH = 280;
    const MIN_HEIGHT = 295;
    const MIN_AREA = 170000;

    // How much same-looking text a block needs. Long pieces of text count for more than
    // short ones, so a few real paragraphs beat a hundred little labels.
    const MIN_TEXT_SCORE = 1800;
    const LONG_TEXT_POWER = 1.25;

    // Stop reading a block after this many elements, so huge pages stay fast.
    const MAX_ELEMENTS_TO_READ = 110;

    // If dividers or linked headings come more often than this, it is probably a feed.
    const MIN_GAP_BETWEEN_BREAKS = 400;

    const NEVER_AN_ARTICLE = new Set([
        "a", "embed", "form", "html", "iframe", "object", "ol", "option", "script", "style", "svg", "ul"
    ]);

    // Going into one of these does not count as going a level deeper.
    const TEXT_WRAPPERS = new Set(["p", "strong", "b", "em", "i", "span", "section", "ul", "ol"]);

    const ARTICLE_NAME = /(^|\s)((post|hentry|entry)[-_]{0,2}(content|text|body)?|article[-_]{0,2}(content|text|body|page|copy)?)(\s|$)/i;
    const COMMENT_NAME = /comment|meta|footer|footnote|talkback/i;
    const CAROUSEL_NAME = /carousel/i;
    const CJK_CHARACTER = /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]/u;

    const tagName = (element) => element.localName.toLowerCase();

    function isVisible(element) {
        const style = getComputedStyle(element);
        if (style.display === "none" || style.visibility !== "visible") { return false; }
        return style.display === "contents" || element.getBoundingClientRect().height > 0;
    }

    /* ---------- Size ---------- */

    // The height of a block, not counting wide forms and wide lists of short items.
    // Without this, a long menu of links would look as tall as an article.
    function heightWithoutFormsAndLinkLists(element) {
        const box = element.getBoundingClientRect();
        let height = box.height;

        for (const form of element.querySelectorAll("form")) {
            const formBox = form.getBoundingClientRect();
            if (formBox.width > box.width / 2) { height -= formBox.height; }
        }

        let lastList = null;
        for (const list of element.querySelectorAll("ol, ul")) {
            if (lastList && lastList.contains(list)) { continue; } // already counted
            const items = list.querySelectorAll("li");
            if (!items.length) { continue; }

            const listBox = list.getBoundingClientRect();
            const style = getComputedStyle(items[0]);
            const lineHeight = parseFloat(style.lineHeight) || parseFloat(style.fontSize) * 1.125;
            const linesPerItem = listBox.height / items.length / lineHeight;
            if (listBox.width > box.width / 2 && linesPerItem < 4) {
                height -= listBox.height;
                lastList = list;
            }
        }
        return height;
    }

    function isBigEnough(element) {
        const box = element.getBoundingClientRect();
        return box.width >= MIN_WIDTH
            && box.height >= MIN_HEIGHT
            && box.width * box.height >= MIN_AREA
            && heightWithoutFormsAndLinkLists(element) >= MIN_HEIGHT;
    }

    /* ---------- Step 1: what the page says about itself ---------- */

    function pageSaysItIsAnArticle() {
        return document.querySelector("head meta[property='og:type']")?.content === "article"
            && document.querySelector("head meta[name='prism.genre']")?.content !== "homePage";
    }

    function hasLabeledArticle() {
        // <div itemtype="https://schema.org/NewsArticle"> is a label sites add for search engines.
        const labeled = document.querySelectorAll(
            ["Article", "NewsArticle", "APIReference"]
                .flatMap((type) => [`[itemtype='https://schema.org/${type}']`, `[itemtype='http://schema.org/${type}']`])
                .join(",")
        );
        if (labeled.length === 1) { return true; }

        if (!pageSaysItIsAnArticle()) { return false; }
        if ([...document.querySelectorAll("main article")].some(isBigEnough)) { return true; }

        const articles = document.querySelectorAll("article");
        return articles.length === 1 && isBigEnough(articles[0]);
    }

    /* ---------- Step 2: look where the text usually is ---------- */

    // Spots to check, measured from the top of the page, not from where it is scrolled to.
    function pointsToCheck() {
        const width = window.innerWidth;
        const middle = width / 2;
        const points = [
            [middle, 800], [middle, 600], [width / 4, 800], [middle, 400],
            [middle - 128, 1100], [320, 700], [width * 3 / 4, 800], [width - 320, 700]
        ];
        if (pageSaysItIsAnArticle()) { points.push([middle - 128, 1400]); }
        return points;
    }

    // elementFromPoint only works for what is on screen right now. For spots that are
    // scrolled out of view, go down the tree by comparing boxes instead.
    function elementAt(x, pageY) {
        const y = pageY - window.scrollY;
        if (y >= 0 && y < window.innerHeight) { return document.elementFromPoint(x, y); }
        return document.body && deepestElementAt(document.body, x, y);
    }

    function deepestElementAt(parent, x, y) {
        for (const child of [...parent.children].reverse()) { // later children are drawn on top
            const style = getComputedStyle(child);
            if (style.display === "none" || style.visibility !== "visible" || style.position === "fixed") { continue; }
            if (style.display === "contents") { // has no box of its own, but its children do
                const found = deepestElementAt(child, x, y);
                if (found !== child) { return found; }
                continue;
            }
            const box = child.getBoundingClientRect();
            if (x >= box.left && x < box.right && y >= box.top && y < box.bottom) {
                return deepestElementAt(child, x, y);
            }
        }
        return parent;
    }

    // Collects text close to the top of `root`. Text buried deep inside is left out, so a
    // big page wrapper does not get credit for everything on the page.
    // `alreadyChecked` holds smaller blocks that already failed.
    function textNodesNearTop(root, alreadyChecked) {
        const maxDepth = root === document.body ? 2 : 3;
        const found = [];
        let elementsRead = 0;

        const read = (node, depth) => {
            if (node.nodeType === Node.TEXT_NODE) {
                if (node.nodeValue.trim()) { found.push(node); }
                return;
            }
            if (node.nodeType !== Node.ELEMENT_NODE || !isVisible(node)) { return; }
            if (++elementsRead > MAX_ELEMENTS_TO_READ || alreadyChecked.has(node)) { return; }

            const tag = tagName(node);
            if (tag === "iframe" || tag === "form") { return; }

            const childDepth = TEXT_WRAPPERS.has(tag) ? depth : depth + 1;
            if (childDepth < maxDepth) {
                node.childNodes.forEach((child) => read(child, childDepth));
            }
        };
        read(root, 0);
        return found;
    }

    // Goes up when the block or its parents have names like "post-content", and down
    // for names like "comments" or "footer". 1 means no opinion.
    function nameScore(element) {
        let score = 1;
        for (let node = element; node; node = node.parentElement) {
            for (const name of [node.id, node.getAttribute("class")]) {
                if (typeof name !== "string" || !name) { continue; }
                if (ARTICLE_NAME.test(name)) { score += 0.5; }
                if (COMMENT_NAME.test(name)) { score -= 0.75; }
                if (CAROUSEL_NAME.test(name)) { score -= 0.75; }
            }
            if (tagName(node) === "article") { score += 0.5; }
        }
        return Math.max(score, 0.2);
    }

    // Chinese, Japanese and Korean say more with fewer characters, so each one counts 3x.
    function languageScore(textNodes) {
        const sample = textNodes.slice(0, 3).map((node) => node.nodeValue.trim().slice(0, 12)).join("");
        const cjkCount = [...sample].filter((character) => CJK_CHARACTER.test(character)).length;
        return sample.length && cjkCount >= sample.length / 2 ? 3 : 1;
    }

    // Article text is mostly one font at one size. Add the text up per font, and see if
    // any single font has enough.
    function hasEnoughMatchingText(element, alreadyChecked) {
        const textNodes = textNodesNearTop(element, alreadyChecked);
        const needed = MIN_TEXT_SCORE / nameScore(element) / languageScore(textNodes);
        const scorePerFont = new Map();

        for (const node of textNodes) {
            const style = getComputedStyle(node.parentElement);
            const font = `${style.fontFamily}|${style.fontSize}`;
            const score = (scorePerFont.get(font) ?? 0) + node.length ** LONG_TEXT_POWER;
            if (score > needed) { return true; }
            scorePerFont.set(font, score);
        }
        return false;
    }

    /* ---------- Step 3: things that look like articles but are not ---------- */

    function hasTooManyDividers(element) {
        const box = element.getBoundingClientRect();
        const wideDividers = [...element.querySelectorAll("hr")].filter((hr) => hr.clientWidth > box.width * 0.7);
        return wideDividers.length > 0 && box.height / wideDividers.length < MIN_GAP_BETWEEN_BREAKS;
    }

    // News front pages and blog lists are full of headings that link somewhere else.
    function hasTooManyLinkedHeadings(element) {
        const headings = [...element.querySelectorAll("h1, h2, h3, h4, h5, h6")].filter((heading) => {
            const link = heading.querySelector(":scope > a[href]");
            const isNearTop = heading.parentElement === element || heading.parentElement.parentElement === element;
            return link && isNearTop && !link.getAttribute("href").startsWith("#");
        });
        if (headings.length <= 2) { return false; }

        // Ignore the top and bottom 10%, where "related" links usually are.
        const box = element.getBoundingClientRect();
        const inMiddle = headings.filter((heading) => {
            const headingBox = heading.getBoundingClientRect();
            return headingBox.top - box.top > box.height * 0.1 && box.bottom - headingBox.bottom > box.height * 0.1;
        });
        return inMiddle.length > 0 && box.height / inMiddle.length < MIN_GAP_BETWEEN_BREAKS;
    }

    // A page at /blog with links to /blog/one, /blog/two... near its top is an index page.
    function linksDeeperIntoThisSection(element) {
        const folderCount = (path) => path.split("/").filter(Boolean).length;
        const deeperLinks = [...element.querySelectorAll("a[href]")].filter((link) =>
            link.host === location.host
            && link.pathname?.startsWith(location.pathname)
            && folderCount(link.pathname) > folderCount(location.pathname)
        );
        if (deeperLinks.length < 5) { return false; }

        const box = element.getBoundingClientRect();
        return deeperLinks[0].getBoundingClientRect().top < box.top + box.height / 5;
    }

    // Do two blocks have the same kind of heading, or start or end with the same piece?
    // Example: every post in a feed ends with <div class="post-footer">.
    function areBuiltTheSame(first, second) {
        const className = (element) => element?.getAttribute("class")?.trim() ?? "";

        const headings = "h1, h2, h3, h4, h5, h6";
        const firstHeading = first.querySelector(headings);
        const secondHeading = second.querySelector(headings);
        if (firstHeading && secondHeading
            && tagName(firstHeading) === tagName(secondHeading)
            && className(firstHeading) === className(secondHeading)) { return true; }

        return ["firstElementChild", "lastElementChild"].some((edge) => {
            const name = className(first[edge]);
            // A class used all over the block, like "paragraph", tells us nothing.
            return name && name === className(second[edge]) && first.getElementsByClassName(name).length <= 2;
        });
    }

    // One post in a feed has neighbors just like it: same classes, built the same way,
    // and a similar amount of text.
    function isOneOfManySimilarBlocks(element) {
        if (!element.parentElement || tagName(element.parentElement) === "article") { return false; }

        const className = element.getAttribute("class")?.trim();
        const looksTheSame = (other) => other !== element
            && tagName(other) === tagName(element)
            && (other.getAttribute("class")?.trim() ?? "") === (className ?? "");

        if (["li", "dd"].includes(tagName(element))) {
            return [...element.parentElement.children].some(looksTheSame);
        }

        if (!className) { return false; }

        const selector = [...element.classList].map((name) => `.${CSS.escape(name)}`).join("");
        return [...document.querySelectorAll(selector)].some((other) => {
            if (!looksTheSame(other) || other.contains(element) || element.contains(other)) { return false; }
            if (element.closest("section") && other.closest("section")) { return false; } // parts of one article
            return areBuiltTheSame(element, other)
                && isVisible(other)
                && other.textContent.length * 15 > element.textContent.length;
        });
    }

    /* ---------- Putting it together ---------- */

    function hasArticleLookingBlock() {
        const alreadyChecked = new Set();

        for (const [x, y] of pointsToCheck()) {
            for (let element = elementAt(x, y); element && !alreadyChecked.has(element); element = element.parentElement) {
                if (NEVER_AN_ARTICLE.has(tagName(element))) { continue; }

                const box = element.getBoundingClientRect();
                if (box.width < MIN_WIDTH || box.height < MIN_HEIGHT || box.width * box.height < MIN_AREA) { continue; }

                const hasText = hasEnoughMatchingText(element, alreadyChecked);
                alreadyChecked.add(element);
                if (!hasText || !isBigEnough(element) || isOneOfManySimilarBlocks(element)) { continue; }

                // These describe the whole page, so there is no point checking further.
                if (hasTooManyDividers(element) || hasTooManyLinkedHeadings(element)) { return false; }
                if (!linksDeeperIntoThisSection(element)) { return true; }
            }
        }
        return false;
    }

    window.comfyIsReaderAvailable = () => hasLabeledArticle() || hasArticleLookingBlock();
})();
