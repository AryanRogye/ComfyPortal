const fs = require("fs");
const path = require("path");

// Snapshots of uBlock's default Ads and EasyList sources. Their headers record provenance.
const sourcePaths = [
    path.join(__dirname, "uBlockAdsFilters.txt"),
    path.join(__dirname, "EasyListFilters.txt"),
];

function cosmeticRules() {
    const candidates = [];
    const exceptedSelectors = new Set();

    for (const sourcePath of sourcePaths) {
        const lines = fs.readFileSync(sourcePath, "utf8").split(/\r?\n/);
        let conditionalDepth = 0;
        for (const line of lines) {
            if (/^!#if\b/.test(line)) {
                conditionalDepth += 1;
                continue;
            }
            if (/^!#endif\b/.test(line)) {
                conditionalDepth = Math.max(0, conditionalDepth - 1);
                continue;
            }
            if (conditionalDepth || line.startsWith("!")) continue;

            const exceptionAt = line.indexOf("#@#");
            if (exceptionAt !== -1) {
                exceptedSelectors.add(line.slice(exceptionAt + 3).trim());
                continue;
            }

            const separatorAt = line.indexOf("##");
            if (separatorAt === -1) continue;

            const domainText = line.slice(0, separatorAt);
            const selector = line.slice(separatorAt + 2).trim();
            if (!domainText || !selector || selector.startsWith("^") || selector.startsWith("+")) continue;

            // uBlock procedural operators and scriptlets are not CSS selectors.
            if (/:has-text\(|:matches-css|:remove\(|:style\(|:xpath\(|:upward\(|:watch-attr\(|:others\(|:contains\(|:-abp-|:has\(|:if\(|:if-not\(/i.test(selector)) continue;

            const domains = domainText.split(",").map(domain => domain.trim().toLowerCase());
            if (!domains.every(domain => /^(?:[a-z0-9-]+\.)+[a-z0-9-]+$/.test(domain))) continue;
            candidates.push({ domains, selector });
        }
    }

    const seen = new Set();
    const rules = [];
    for (const { domains, selector } of candidates) {
        if (exceptedSelectors.has(selector)) continue;
        const rule = {
            trigger: { "url-filter": ".*", "if-domain": domains.map(domain => `*${domain}`) },
            action: { type: "css-display-none", selector },
        };
        const key = JSON.stringify(rule);
        if (seen.has(key)) continue;
        seen.add(key);
        rules.push(rule);
    }
    return rules;
}

module.exports = { cosmeticRules };
