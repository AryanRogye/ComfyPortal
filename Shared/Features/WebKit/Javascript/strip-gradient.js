//
//  strip-gradient.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

(() => {
    const style = document.createElement("style");
    style.textContent = ".nl-blob > .gradient-strip { display: none !important; }";
    // At document start `document.head` can still be null, so fall back to the root element.
    (document.head || document.documentElement).append(style);
})();
