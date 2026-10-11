function fillFocusedField(value) {
    if (typeof value !== "string") return;

    const element = document.activeElement;

    if (!(element instanceof HTMLInputElement)) return;
    if (!isRelevantInput(element)) return;

    fillField(element, value);
}
