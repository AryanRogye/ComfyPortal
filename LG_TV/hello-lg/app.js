const STORAGE_KEY = "huluPortal.webos.state";
const AUTO_LAUNCH_KEY = "huluPortal.webos.autoLaunchUsed";
const DEFAULT_HOME_URL = "https://www.hulu.com/";
const SERVICE_ID = "com.aryanrogye.app.huluportaltv.service";

const refs = {
    statusBadge: document.getElementById("status-badge"),
    activeTabTitle: document.getElementById("active-tab-title"),
    activeTabUrl: document.getElementById("active-tab-url"),
    modePill: document.getElementById("mode-pill"),
    launchPill: document.getElementById("launch-pill"),
    previewCopy: document.getElementById("preview-copy"),
    homeUrlLabel: document.getElementById("home-url-label"),
    tabCount: document.getElementById("tab-count"),
    modeSummary: document.getElementById("mode-summary"),
    startupSummary: document.getElementById("startup-summary"),
    tabStrip: document.getElementById("tab-strip"),
    addressPanel: document.getElementById("address-panel"),
    addressInput: document.getElementById("address-input"),
    applyUrlButton: document.getElementById("apply-url-button"),
    launchButton: document.getElementById("launch-button"),
    newTabButton: document.getElementById("new-tab-button"),
    duplicateTabButton: document.getElementById("duplicate-tab-button"),
    closeTabButton: document.getElementById("close-tab-button"),
    jumpHomeButton: document.getElementById("jump-home-button"),
    setHomeButton: document.getElementById("set-home-button"),
    toggleFreeroamButton: document.getElementById("toggle-freeroam-button"),
    settingsButton: document.getElementById("settings-button"),
    servicePingButton: document.getElementById("service-ping-button"),
    serviceProbeButton: document.getElementById("service-probe-button"),
    serviceSeekButton: document.getElementById("service-seek-button"),
    serviceDebugOutput: document.getElementById("service-debug-output"),
    settingsModal: document.getElementById("settings-modal"),
    closeSettingsButton: document.getElementById("close-settings-button"),
    freeroamSetting: document.getElementById("freeroam-setting"),
    autolaunchSetting: document.getElementById("autolaunch-setting"),
    homeUrlInput: document.getElementById("home-url-input"),
    saveSettingsButton: document.getElementById("save-settings-button"),
    resetAppButton: document.getElementById("reset-app-button")
};

let state = loadState();

initialize();

function initialize() {
    ensureActiveTab();
    bindEvents();
    setupHistory();
    render();
    queueInitialFocus();
    bootstrapServiceDebug();
    maybeAutoLaunch();
}

function bindEvents() {
    refs.launchButton.addEventListener("click", () => launchCurrentTab(false));
    refs.newTabButton.addEventListener("click", () => {
        addTab(state.settings.homeUrl);
        setStatus("Created a new tab");
    });
    refs.duplicateTabButton.addEventListener("click", () => {
        const activeTab = getActiveTab();
        addTab(activeTab.url);
        setStatus("Duplicated the active tab");
    });
    refs.closeTabButton.addEventListener("click", () => {
        closeTab(state.activeTabId);
    });
    refs.jumpHomeButton.addEventListener("click", () => {
        updateActiveTabUrl(state.settings.homeUrl);
        setStatus("Reset the active tab to Home");
    });
    refs.setHomeButton.addEventListener("click", () => {
        const activeTab = getActiveTab();
        state.settings.homeUrl = activeTab.url;
        saveState();
        render();
        setStatus("Saved the current tab as Home");
    });
    refs.toggleFreeroamButton.addEventListener("click", () => {
        state.settings.freeroamMode = !state.settings.freeroamMode;
        saveState();
        render();
        setStatus(state.settings.freeroamMode ? "Freeroam enabled" : "Freeroam disabled");
    });
    refs.settingsButton.addEventListener("click", openSettings);
    refs.servicePingButton.addEventListener("click", () => invokeService("ping", {}, "Ping"));
    refs.serviceProbeButton.addEventListener("click", () => invokeService("probe", {}, "Probe"));
    refs.serviceSeekButton.addEventListener("click", () => invokeService("seekBy", { deltaSeconds: 15 }, "Seek +15s"));
    refs.closeSettingsButton.addEventListener("click", closeSettings);
    refs.saveSettingsButton.addEventListener("click", saveSettingsFromModal);
    refs.resetAppButton.addEventListener("click", resetPortal);
    refs.applyUrlButton.addEventListener("click", applyAddressInput);

    refs.addressInput.addEventListener("keydown", (event) => {
        if (event.key === "Enter") {
            applyAddressInput();
        }
    });

    document.addEventListener("keydown", handleGlobalKeydown);
    window.addEventListener("popstate", handlePopState);
}

function bootstrapServiceDebug() {
    window.setTimeout(() => {
        invokeService("ping", {}, "Auto ping", true);
    }, 600);
}

function requestAppService(endpoint, payload) {
    return new Promise((resolve, reject) => {
        if (!window.webOS || !window.webOS.service || typeof window.webOS.service.request !== "function") {
            reject(new Error("webOS service bridge is unavailable"));
            return;
        }

        window.webOS.service.request(`luna://${SERVICE_ID}`, {
            method: endpoint,
            parameters: payload || {},
            onSuccess(response) {
                resolve(response);
            },
            onFailure(error) {
                reject(error || new Error("Unknown service error"));
            }
        });
    });
}

function renderServiceResult(label, payload) {
    refs.serviceDebugOutput.textContent = `${label}\n${JSON.stringify(payload, null, 2)}`;
}

function invokeService(endpoint, payload, label, silent = false) {
    requestAppService(endpoint, payload)
        .then((response) => {
            renderServiceResult(`${label}: success`, response);
            if (!silent) {
                setStatus(`${label} succeeded`);
            }
        })
        .catch((error) => {
            renderServiceResult(`${label}: failure`, error);
            if (!silent) {
                setStatus(`${label} failed`);
            }
        });
}

function setupHistory() {
    const cleanUrl = location.pathname + location.search;
    if (location.hash === "#settings") {
        history.replaceState({ screen: "home" }, "", cleanUrl);
    } else if (!history.state) {
        history.replaceState({ screen: "home" }, "", cleanUrl);
    }
}

function maybeAutoLaunch() {
    if (!state.settings.autoLaunch) {
        return;
    }

    if (sessionStorage.getItem(AUTO_LAUNCH_KEY) === "1") {
        return;
    }

    sessionStorage.setItem(AUTO_LAUNCH_KEY, "1");
    setStatus("Auto launching current tab");
    window.setTimeout(() => launchCurrentTab(true), 900);
}

function render() {
    const activeTab = getActiveTab();
    const freeroamOn = state.settings.freeroamMode;
    const activeUrl = activeTab.url;

    refs.activeTabTitle.textContent = activeTab.title;
    refs.activeTabUrl.textContent = activeUrl;
    refs.addressInput.value = activeUrl;
    refs.addressPanel.classList.toggle("hidden", !freeroamOn);
    refs.homeUrlLabel.textContent = state.settings.homeUrl;
    refs.tabCount.textContent = String(state.tabs.length);
    refs.modeSummary.textContent = freeroamOn ? "Freeroam" : "Hulu only";
    refs.startupSummary.textContent = state.settings.autoLaunch ? "Auto launch" : "Manual";
    refs.modePill.textContent = freeroamOn ? "Freeroam enabled" : "Pinned to Hulu";
    refs.launchPill.textContent = freeroamOn ? "Launches selected URL full-screen" : "Launches Hulu full-screen";
    refs.previewCopy.textContent = freeroamOn
        ? "Any tab can launch a direct URL or a search result in the app window."
        : "This shell keeps you pointed at Hulu and uses local state to restore your tabs.";
    refs.toggleFreeroamButton.textContent = freeroamOn ? "Disable freeroam" : "Enable freeroam";
    refs.closeTabButton.disabled = state.tabs.length === 1;
    refs.closeTabButton.classList.toggle("is-disabled", state.tabs.length === 1);

    syncSettingsModal();
    renderTabs();
}

function renderTabs() {
    refs.tabStrip.innerHTML = "";

    state.tabs.forEach((tab) => {
        const tabChip = document.createElement("div");
        tabChip.className = "tab-chip";

        const selectButton = document.createElement("button");
        selectButton.className = "focusable tab-select";
        selectButton.type = "button";
        if (tab.id === state.activeTabId) {
            selectButton.classList.add("is-active");
        }
        selectButton.dataset.tabId = tab.id;
        selectButton.innerHTML = `<span>${escapeHtml(tab.title)}</span><small>${escapeHtml(shortenUrl(tab.url))}</small>`;
        selectButton.addEventListener("click", () => {
            state.activeTabId = tab.id;
            saveState();
            render();
            setStatus(`Selected ${tab.title}`);
        });

        tabChip.appendChild(selectButton);

        if (state.tabs.length > 1) {
            const closeButton = document.createElement("button");
            closeButton.className = "focusable tab-close";
            closeButton.type = "button";
            closeButton.textContent = "x";
            closeButton.setAttribute("aria-label", `Close ${tab.title}`);
            closeButton.addEventListener("click", () => closeTab(tab.id));
            tabChip.appendChild(closeButton);
        }

        refs.tabStrip.appendChild(tabChip);
    });

    const addButton = document.createElement("button");
    addButton.className = "focusable tab-select";
    addButton.type = "button";
    addButton.innerHTML = "<span>New tab</span><small>Start from your Home URL</small>";
    addButton.addEventListener("click", () => {
        addTab(state.settings.homeUrl);
        setStatus("Created a new tab");
    });
    refs.tabStrip.appendChild(addButton);
}

function openSettings() {
    if (isSettingsOpen()) {
        return;
    }

    syncSettingsModal();
    refs.settingsModal.classList.remove("hidden");
    refs.settingsModal.setAttribute("aria-hidden", "false");
    history.pushState({ screen: "settings" }, "", "#settings");

    window.setTimeout(() => {
        refs.freeroamSetting.focus();
    }, 0);
}

function closeSettings(fromPopState = false) {
    if (!isSettingsOpen()) {
        return;
    }

    refs.settingsModal.classList.add("hidden");
    refs.settingsModal.setAttribute("aria-hidden", "true");

    if (!fromPopState && location.hash === "#settings") {
        history.back();
        return;
    }

    refs.settingsButton.focus();
}

function syncSettingsModal() {
    refs.freeroamSetting.checked = state.settings.freeroamMode;
    refs.autolaunchSetting.checked = state.settings.autoLaunch;
    refs.homeUrlInput.value = state.settings.homeUrl;
}

function saveSettingsFromModal() {
    state.settings.freeroamMode = refs.freeroamSetting.checked;
    state.settings.autoLaunch = refs.autolaunchSetting.checked;
    state.settings.homeUrl = normalizeInputToUrl(refs.homeUrlInput.value || DEFAULT_HOME_URL);

    const activeTab = getActiveTab();
    if (!state.settings.freeroamMode) {
        activeTab.url = state.settings.homeUrl;
        activeTab.title = deriveTitle(activeTab.url);
    }

    saveState();
    render();
    closeSettings();
    setStatus("Saved settings");
}

function resetPortal() {
    state = createDefaultState();
    sessionStorage.removeItem(AUTO_LAUNCH_KEY);
    saveState();
    render();
    closeSettings();
    setStatus("Reset the portal");
}

function closeTab(tabId) {
    if (state.tabs.length === 1) {
        return;
    }

    const tabIndex = state.tabs.findIndex((tab) => tab.id === tabId);
    if (tabIndex === -1) {
        return;
    }

    const wasActive = state.activeTabId === tabId;
    const closedTitle = state.tabs[tabIndex].title;
    state.tabs.splice(tabIndex, 1);

    if (wasActive) {
        const nextTab = state.tabs[Math.max(0, tabIndex - 1)];
        state.activeTabId = nextTab.id;
    }

    saveState();
    render();
    setStatus(`Closed ${closedTitle}`);
}

function addTab(url) {
    const normalizedUrl = state.settings.freeroamMode ? normalizeInputToUrl(url) : state.settings.homeUrl;
    const tab = createTab(normalizedUrl);
    state.tabs.push(tab);
    state.activeTabId = tab.id;
    saveState();
    render();
}

function updateActiveTabUrl(rawInput) {
    const activeTab = getActiveTab();
    activeTab.url = state.settings.freeroamMode
        ? normalizeInputToUrl(rawInput)
        : state.settings.homeUrl;
    activeTab.title = deriveTitle(activeTab.url);
    saveState();
    render();
}

function applyAddressInput() {
    updateActiveTabUrl(refs.addressInput.value);
    setStatus("Updated the active tab");
}

function launchCurrentTab(isAutoLaunch) {
    const activeTab = getActiveTab();
    const targetUrl = state.settings.freeroamMode ? activeTab.url : state.settings.homeUrl;
    const launchLabel = deriveTitle(targetUrl);

    if (!isAutoLaunch) {
        setStatus(`Launching ${launchLabel}`);
    }

    window.location.assign(targetUrl);
}

function getActiveTab() {
    ensureActiveTab();
    return state.tabs.find((tab) => tab.id === state.activeTabId) || state.tabs[0];
}

function ensureActiveTab() {
    if (!Array.isArray(state.tabs) || state.tabs.length === 0) {
        state = createDefaultState();
    }

    const activeExists = state.tabs.some((tab) => tab.id === state.activeTabId);
    if (!activeExists) {
        state.activeTabId = state.tabs[0].id;
    }
}

function handlePopState() {
    if (isSettingsOpen()) {
        closeSettings(true);
    }
}

function handleGlobalKeydown(event) {
    const directionByKeyCode = {
        37: "left",
        38: "up",
        39: "right",
        40: "down"
    };

    if (event.keyCode === 461 && isSettingsOpen()) {
        event.preventDefault();
        history.back();
        return;
    }

    const direction = directionByKeyCode[event.keyCode];
    if (!direction) {
        return;
    }

    if (isTextInput(document.activeElement) && (direction === "left" || direction === "right")) {
        return;
    }

    event.preventDefault();
    moveFocus(direction);
}

function moveFocus(direction) {
    const focusables = getFocusableElements();
    if (focusables.length === 0) {
        return;
    }

    const current = focusables.includes(document.activeElement) ? document.activeElement : focusables[0];
    if (!document.activeElement || document.activeElement === document.body) {
        focusables[0].focus();
        return;
    }

    const currentRect = current.getBoundingClientRect();
    const currentCenter = getCenter(currentRect);
    let bestCandidate = null;
    let bestScore = Number.POSITIVE_INFINITY;

    focusables.forEach((candidate) => {
        if (candidate === current) {
            return;
        }

        const candidateRect = candidate.getBoundingClientRect();
        const candidateCenter = getCenter(candidateRect);
        const axisDelta = getAxisDelta(direction, currentCenter, candidateCenter);
        if (axisDelta.main <= 0) {
            return;
        }

        const score = axisDelta.main * 1000 + axisDelta.cross;
        if (score < bestScore) {
            bestScore = score;
            bestCandidate = candidate;
        }
    });

    (bestCandidate || current).focus();
}

function getFocusableElements() {
    const scope = isSettingsOpen() ? refs.settingsModal : document;
    return Array.from(scope.querySelectorAll(".focusable"))
        .filter((element) => !element.disabled)
        .filter((element) => element.offsetParent !== null);
}

function getCenter(rect) {
    return {
        x: rect.left + rect.width / 2,
        y: rect.top + rect.height / 2
    };
}

function getAxisDelta(direction, currentCenter, candidateCenter) {
    switch (direction) {
    case "left":
        return {
            main: currentCenter.x - candidateCenter.x,
            cross: Math.abs(currentCenter.y - candidateCenter.y)
        };
    case "right":
        return {
            main: candidateCenter.x - currentCenter.x,
            cross: Math.abs(currentCenter.y - candidateCenter.y)
        };
    case "up":
        return {
            main: currentCenter.y - candidateCenter.y,
            cross: Math.abs(currentCenter.x - candidateCenter.x)
        };
    default:
        return {
            main: candidateCenter.y - currentCenter.y,
            cross: Math.abs(currentCenter.x - candidateCenter.x)
        };
    }
}

function queueInitialFocus() {
    window.setTimeout(() => {
        refs.launchButton.focus();
    }, 0);
}

function isTextInput(element) {
    return element && element.tagName === "INPUT" && element.type === "text";
}

function isSettingsOpen() {
    return !refs.settingsModal.classList.contains("hidden");
}

function setStatus(message) {
    refs.statusBadge.textContent = message;
}

function createDefaultState() {
    const initialTab = createTab(DEFAULT_HOME_URL);
    return {
        tabs: [initialTab],
        activeTabId: initialTab.id,
        settings: {
            freeroamMode: false,
            autoLaunch: false,
            homeUrl: DEFAULT_HOME_URL
        }
    };
}

function createTab(url) {
    const normalizedUrl = normalizeInputToUrl(url || DEFAULT_HOME_URL);
    return {
        id: `tab-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
        title: deriveTitle(normalizedUrl),
        url: normalizedUrl
    };
}

function loadState() {
    try {
        const rawState = localStorage.getItem(STORAGE_KEY);
        if (!rawState) {
            return createDefaultState();
        }

        const parsed = JSON.parse(rawState);
        if (!parsed || !Array.isArray(parsed.tabs) || !parsed.settings) {
            return createDefaultState();
        }

        const tabs = parsed.tabs
            .filter((tab) => tab && typeof tab.id === "string" && typeof tab.url === "string")
            .map((tab) => ({
                id: tab.id,
                title: typeof tab.title === "string" && tab.title ? tab.title : deriveTitle(tab.url),
                url: normalizeInputToUrl(tab.url)
            }));

        if (tabs.length === 0) {
            return createDefaultState();
        }

        return {
            tabs,
            activeTabId: parsed.activeTabId,
            settings: {
                freeroamMode: Boolean(parsed.settings.freeroamMode),
                autoLaunch: Boolean(parsed.settings.autoLaunch),
                homeUrl: normalizeInputToUrl(parsed.settings.homeUrl || DEFAULT_HOME_URL)
            }
        };
    } catch (error) {
        return createDefaultState();
    }
}

function saveState() {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
}

function normalizeInputToUrl(input) {
    const trimmed = String(input || "").trim();
    if (!trimmed) {
        return DEFAULT_HOME_URL;
    }

    try {
        const directUrl = new URL(trimmed);
        if (directUrl.protocol === "http:" || directUrl.protocol === "https:") {
            return directUrl.href;
        }
    } catch (error) {
        // Keep normalizing below.
    }

    if (trimmed.includes(".") && !trimmed.includes(" ")) {
        return `https://${trimmed}`;
    }

    const query = encodeURIComponent(trimmed);
    return `https://www.google.com/search?q=${query}`;
}

function deriveTitle(url) {
    try {
        const parsedUrl = new URL(url);
        const hostname = parsedUrl.hostname.replace(/^www\./, "");

        if (hostname.includes("hulu.com")) {
            return "Hulu";
        }

        if (hostname.includes("google.")) {
            return "Search";
        }

        const root = hostname.split(".")[0] || "Tab";
        return root.charAt(0).toUpperCase() + root.slice(1);
    } catch (error) {
        return "Tab";
    }
}

function shortenUrl(url) {
    try {
        const parsedUrl = new URL(url);
        return `${parsedUrl.hostname}${parsedUrl.pathname === "/" ? "" : parsedUrl.pathname}`;
    } catch (error) {
        return url;
    }
}

function escapeHtml(value) {
    return value
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;")
        .replaceAll('"', "&quot;")
        .replaceAll("'", "&#39;");
}
