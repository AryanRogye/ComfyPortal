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
    // 1. Locate element by MCP attribute or HTML ID
    const element =
    document.querySelector(
                           `[data-mcp-id="${CSS.escape(mcpId)}"]`
                           ) ?? document.getElementById(mcpId);

    if (!element) {
        return {
            success: false,
            error: `Element with id "${mcpId}" not found`
        };
    }

    // 2. Validate element type
    if (
        !(element instanceof HTMLInputElement) &&
        !(element instanceof HTMLTextAreaElement)
        ) {
            return {
                success: false,
                error: `Element "${mcpId}" is not a text input or textarea`
            };
        }

    if (element.disabled || element.readOnly) {
        return {
            success: false,
            error: `Element "${mcpId}" is disabled or read-only`
        };
    }

    // 3. Focus the element
    element.focus();

    // 4. Calculate the final value
    const finalValue = clearFirst
    ? String(text)
    : element.value + String(text);

    // 5. Get the native value setter
    const prototype = element instanceof HTMLTextAreaElement
    ? HTMLTextAreaElement.prototype
    : HTMLInputElement.prototype;

    const nativeSetter = Object.getOwnPropertyDescriptor(
                                                         prototype,
                                                         "value"
                                                         )?.set;

    // 6. Set the value using the native setter
    if (nativeSetter) {
        nativeSetter.call(element, finalValue);
    } else {
        element.value = finalValue;
    }

    // 7. Dispatch events for React and other frameworks
    element.dispatchEvent(
                          new Event("input", {
                              bubbles: true,
                              cancelable: true
                          })
                          );

    element.dispatchEvent(
                          new Event("change", {
                              bubbles: true,
                              cancelable: true
                          })
                          );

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

    // 8. Return the result
    return {
        success: true,
        id: mcpId,
        value: element.value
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
