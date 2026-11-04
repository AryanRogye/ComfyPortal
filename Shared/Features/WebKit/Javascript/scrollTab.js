// Scroll the main document. The native caller selects the tab before evaluation.
// Usage: window.comfyScrollTab("down", 600)
// Positions and amounts are CSS pixels; boundary flags describe the current page
// height, which may change later on pages that load more content while scrolling.
window.comfyScrollTab = function(direction, amount) {
    if (!["up", "down", "left", "right"].includes(direction)) {
        return { success: false, error: "Direction must be up, down, left, or right" };
    }

    if (typeof amount !== "number" || !Number.isFinite(amount) || amount < 0) {
        return { success: false, error: "Amount must be a finite, non-negative number of pixels" };
    }

    const element = document.scrollingElement;
    if (!element) {
        return { success: false, error: "The document is not ready to scroll" };
    }

    const previousX = element.scrollLeft;
    const previousY = element.scrollTop;
    const horizontal = direction === "left" || direction === "right";
    const delta = (direction === "up" || direction === "left") ? -amount : amount;

    // Instant scrolling makes the returned position reflect the completed move,
    // even when the page sets CSS scroll-behavior: smooth.
    element.scrollBy({
        left: horizontal ? delta : 0,
        top: horizontal ? 0 : delta,
        behavior: "instant"
    });

    const x = element.scrollLeft;
    const y = element.scrollTop;
    const maxY = Math.max(0, element.scrollHeight - element.clientHeight);

    return {
        success: true,
        x,
        y,
        deltaX: x - previousX,
        deltaY: y - previousY,
        atTop: y <= 1,
        atBottom: y >= maxY - 1
    };
};
