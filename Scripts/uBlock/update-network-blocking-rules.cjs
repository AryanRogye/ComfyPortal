#!/usr/bin/env node

const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const { cosmeticRules } = require("./uBlock-cosmetic-rules.cjs");

const projectRoot = path.resolve(__dirname, "../..");
const sourceRoot = path.resolve(process.argv[2] ?? path.join(projectRoot, "references", "uBOL-home"));
const destination = path.join(projectRoot, "Shared", "Features", "WebKit", "NetworkFiltering", "NetworkBlockingRules.json");
const manifestPath = path.join(sourceRoot, "chromium", "manifest.json");
const rulesetsRoot = path.join(sourceRoot, "chromium", "rulesets", "main");

const customRules = [
    { trigger: { "url-filter": "example\\.com" }, action: { type: "block" } },
    { trigger: { "url-filter": "/push-notification\\.js" }, action: { type: "block" } },
    { trigger: { "url-filter": "/push-notification\\.min\\.js" }, action: { type: "block" } },
];

const supportedUrlConditionKeys = new Set([
    "domainType",
    "excludedInitiatorDomains",
    "initiatorDomains",
    "isUrlFilterCaseSensitive",
    "resourceTypes",
    "urlFilter",
]);

const supportedDomainConditionKeys = new Set([
    "domainType",
    "excludedInitiatorDomains",
    "initiatorDomains",
    "isUrlFilterCaseSensitive",
    "requestDomains",
    "resourceTypes",
]);

const resourceTypeMap = new Map([
    ["font", "font"],
    ["image", "image"],
    ["media", "media"],
    ["other", "raw"],
    ["ping", "raw"],
    ["script", "script"],
    ["stylesheet", "style-sheet"],
    ["xmlhttprequest", "raw"],
]);

const stats = {
    sourceRules: 0,
    outputRules: 0,
    skippedActions: 0,
    skippedConditions: 0,
    skippedResourceTypes: 0,
    skippedDomainConflicts: 0,
    skippedInvalidRules: 0,
    duplicates: 0,
};

function escapeRegexLiteral(character) {
    return /[\\.^$+?()[\]{}|]/.test(character) ? `\\${character}` : character;
}

function convertUrlFilter(filter) {
    let index = 0;
    let output = "";
    let endAnchored = false;

    if (filter.startsWith("||")) {
        output = "^[a-z][a-z0-9+.-]*://(?:[^/?#]*\\.)?";
        index = 2;
    } else if (filter.startsWith("|")) {
        output = "^";
        index = 1;
    }

    let end = filter.length;
    if (end > index && filter.endsWith("|") && !filter.endsWith("\\|")) {
        endAnchored = true;
        end -= 1;
    }

    for (; index < end; index += 1) {
        const character = filter[index];
        if (character === "*") {
            output += ".*";
        } else if (character === "^") {
            // WebKit does not support regex disjunction, so use the separator
            // branch and conservatively omit the end-of-URL branch.
            output += "[^A-Za-z0-9_\\-.%]";
        } else if (character === "\\" && index + 1 < end) {
            index += 1;
            output += escapeRegexLiteral(filter[index]);
        } else {
            output += escapeRegexLiteral(character);
        }
    }

    if (endAnchored) output += "$";
    return output || ".*";
}

function domainPattern(domain) {
    const escaped = domain.replace(/[\\.^$+?()[\]{}|]/g, "\\$&");
    return `^[a-z][a-z0-9+.-]*://(?:[^/?#]*\\.)?${escaped}(?::[0-9]+)?(?:[/?#].*)?$`;
}

function mappedDomains(domains) {
    return domains.map(domain => `*${domain}`);
}

function baseTrigger(condition) {
    const trigger = {};

    if (condition.domainType) {
        if (condition.domainType !== "firstParty" && condition.domainType !== "thirdParty") return null;
        trigger["load-type"] = [condition.domainType === "firstParty" ? "first-party" : "third-party"];
    }

    if (condition.initiatorDomains && condition.excludedInitiatorDomains) {
        stats.skippedDomainConflicts += 1;
        return null;
    }
    if (condition.initiatorDomains) trigger["if-domain"] = mappedDomains(condition.initiatorDomains);
    if (condition.excludedInitiatorDomains) trigger["unless-domain"] = mappedDomains(condition.excludedInitiatorDomains);

    if (condition.resourceTypes) {
        const resourceTypes = condition.resourceTypes.map(type => resourceTypeMap.get(type));
        if (resourceTypes.some(type => type === undefined)) {
            stats.skippedResourceTypes += 1;
            return null;
        }
        trigger["resource-type"] = [...new Set(resourceTypes)];
    }

    if (condition.isUrlFilterCaseSensitive === true) {
        trigger["url-filter-is-case-sensitive"] = true;
    }

    return trigger;
}

function translateRule(rule) {
    stats.sourceRules += 1;
    if (rule.action?.type !== "block") {
        stats.skippedActions += 1;
        return [];
    }

    const condition = rule.condition ?? {};
    const isDomainOnly = condition.requestDomains !== undefined && condition.urlFilter === undefined;
    const supportedKeys = isDomainOnly ? supportedDomainConditionKeys : supportedUrlConditionKeys;
    if (!Object.keys(condition).every(key => supportedKeys.has(key))) {
        stats.skippedConditions += 1;
        return [];
    }

    const triggerBase = baseTrigger(condition);
    if (!triggerBase) return [];

    if (isDomainOnly) {
        if (!Array.isArray(condition.requestDomains) || condition.requestDomains.length === 0) {
            stats.skippedInvalidRules += 1;
            return [];
        }
        return condition.requestDomains.map(domain => ({
            trigger: { "url-filter": domainPattern(domain), ...triggerBase },
            action: { type: "block" },
        }));
    }

    if (typeof condition.urlFilter !== "string") {
        stats.skippedInvalidRules += 1;
        return [];
    }

    return [{
        trigger: { "url-filter": convertUrlFilter(condition.urlFilter), ...triggerBase },
        action: { type: "block" },
    }];
}

const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));
const enabledRulesets = manifest.declarative_net_request.rule_resources
    .filter(resource => resource.enabled)
    .map(resource => resource.id);

const output = [...customRules];
const seen = new Set(output.map(rule => JSON.stringify(rule)));

for (const id of enabledRulesets) {
    const sourcePath = path.join(rulesetsRoot, `${id}.json`);
    if (!fs.existsSync(sourcePath)) continue;

    for (const sourceRule of JSON.parse(fs.readFileSync(sourcePath, "utf8"))) {
        for (const translatedRule of translateRule(sourceRule)) {
            const key = JSON.stringify(translatedRule);
            if (seen.has(key)) {
                stats.duplicates += 1;
                continue;
            }
            seen.add(key);
            output.push(translatedRule);
        }
    }
}

const cosmetic = cosmeticRules();
output.push(...cosmetic);
stats.cosmeticRules = cosmetic.length;
stats.outputRules = output.length;
fs.writeFileSync(destination, `${JSON.stringify(output, null, 2)}\n`);
console.log(JSON.stringify({ enabledRulesets, ...stats }, null, 2));

const validator = path.join(__dirname, "validate-network-blocking-rules.swift");
const validation = spawnSync("xcrun", ["swift", validator, destination], { stdio: "inherit" });
if (validation.error) throw validation.error;
process.exit(validation.status ?? 1);
