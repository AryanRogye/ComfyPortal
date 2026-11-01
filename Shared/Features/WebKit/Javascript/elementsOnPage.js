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

window.comfyClickElement = function(id) {
    const element = document.querySelector(
                                           `[data-mcp-id="${CSS.escape(id)}"]`
                                           );

    if (!element) return false;

    element.click();
    return true;
};
