//
//  strip-gradient.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

(() => {
    const style = document.createElement("style");
    style.textContent = ".nl-blob > .gradient-strip { display: none !important; }";
    document.head.append(style);
    setTimeout(() => style.remove(), 20_000);
})();
