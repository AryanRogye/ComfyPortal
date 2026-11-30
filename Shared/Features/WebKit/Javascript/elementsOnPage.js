//
//  elementsOnPage.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/1/26.
//

window.comfyGetPageElements = function () {
    const selector = `
        a[href],
        button,
        input,
        textarea,
        select,
        [role="button"],
        [role="textbox"],
        [contenteditable=""],
        [contenteditable="true" i],
        [contenteditable="plaintext-only" i],
        [onclick]
    `;

    const elements = [...document.querySelectorAll(selector)]
    .filter(el =>
            el.getClientRects().length > 0 &&
            getComputedStyle(el).visibility === "visible"
            );

    return elements.map((el, index) => {
        const id = `mcp-${index}`;

        el.setAttribute("data-mcp-id", id);

        const label =
        el.labels?.[0]?.innerText?.trim() ||
        el.getAttribute("aria-label") ||
        el.getAttribute("placeholder") ||
        el.getAttribute("title") ||
        el.innerText?.trim() ||
        "";

        return {
            id,
            type: el.tagName.toLowerCase(),
            inputType: el.getAttribute("type"),
            label,
            value: el.value ?? null,
            url: el.href ?? null
        };
    });
};

window.comfyDropFile = function (mcpId, base64, fileName, mimeType) {
    const el = document.querySelector(
                                      `[data-mcp-id="${CSS.escape(mcpId)}"]`
                                      );

    if (!el) return false;

    const bytes = Uint8Array.from(
                                  atob(base64),
                                  c => c.charCodeAt(0)
                                  );

    const file = new File([bytes], fileName, {
        type: mimeType
    });

    const dt = new DataTransfer();
    dt.items.add(file);

    el.dispatchEvent(new DragEvent("drop", {
        bubbles: true,
        cancelable: true,
        dataTransfer: dt
    }));

    return true;
};

window.comfyTypeIntoElement = function(mcpId, text, clearFirst, pressEnter) {
    const element = document.querySelector(`[data-mcp-id="${CSS.escape(mcpId)}"]`)
        ?? document.getElementById(mcpId);

    if (!element) {
        return {
            success: false,
            error: `Element with id "${mcpId}" not found`
        };
    }

    const isTextArea = element instanceof HTMLTextAreaElement;
    const isNativeInput = isTextArea || element instanceof HTMLInputElement;
    if (!isNativeInput && !element.isContentEditable) {
        return {
            success: false,
            error: `Element "${mcpId}" is not a text input, textarea, or editable element`
        };
    }

    if (element.disabled || element.readOnly) {
        return {
            success: false,
            error: `Element "${mcpId}" is disabled or read-only`
        };
    }

    const newText = String(text);
    if (isNativeInput) {
        element.focus();
        const finalValue = clearFirst ? newText : element.value + newText;
        const prototype = isTextArea ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
        const nativeSetter = Object.getOwnPropertyDescriptor(prototype, "value")?.set;
        if (nativeSetter) {
            nativeSetter.call(element, finalValue);
        } else {
            element.value = finalValue;
        }

        // Use the native setter and events so framework-controlled inputs see the update.
        element.dispatchEvent(new Event("input", { bubbles: true, cancelable: true }));
        element.dispatchEvent(new Event("change", { bubbles: true, cancelable: true }));
    } else {
        const document = element.ownerDocument;
        const selection = document.getSelection();
        element.focus({ preventScroll: true });
        if (!selection || document.activeElement !== element) {
            return { success: false, error: `Could not select text in editable element "${mcpId}"` };
        }

        if (newText || clearFirst) {
            const range = document.createRange();
            range.selectNodeContents(element);
            if (!clearFirst) range.collapse(false);
            selection.removeAllRanges();
            selection.addRange(range);

            if (newText) {
                // Rich-text editors may cache the selection until they receive this event.
                document.dispatchEvent(new Event("selectionchange"));
                const clipboardData = new DataTransfer();
                clipboardData.setData("text/plain", newText);
                const useDefault = element.dispatchEvent(new ClipboardEvent("paste", {
                    bubbles: true,
                    cancelable: true,
                    clipboardData
                }));

                // Synthetic paste has no default insertion. Plain editors can use WebKit's editing command.
                if (useDefault && !document.execCommand("insertText", false, newText)) {
                    return { success: false, error: `Could not insert text into editable element "${mcpId}"` };
                }
            } else if (!range.collapsed && !document.execCommand("delete")) {
                return { success: false, error: `Could not clear editable element "${mcpId}"` };
            }
        }
    }

    if (pressEnter) {
        element.dispatchEvent(
                              new KeyboardEvent("keydown", {
                                  key: "Enter",
                                  code: "Enter",
                                  keyCode: 13,
                                  which: 13,
                                  bubbles: true,
                                  cancelable: true
                              })
                              );

        element.dispatchEvent(
                              new KeyboardEvent("keyup", {
                                  key: "Enter",
                                  code: "Enter",
                                  keyCode: 13,
                                  which: 13,
                                  bubbles: true,
                                  cancelable: true
                              })
                              );
    }

    let value = element.value;
    if (!isNativeInput) {
        value = clearFirst && !newText && !element.textContent ? "" : element.innerText;
    }
    return {
        success: true,
        id: mcpId,
        value
    };
};

window.comfyClickElement = function(id) {
    const element = document.querySelector(
                                           `[data-mcp-id="${CSS.escape(id)}"]`
                                           );

    if (!element) return false;

    element.click();
    return true;
};
