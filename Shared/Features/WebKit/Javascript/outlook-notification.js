//
//  outlook-notification.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

window.collectedMailIds = new Set();
window.pendingMailId = null;

function openNextMail() {
  const rows = document.querySelectorAll(
    '#MailList [role="option"][data-convid]'
  );

  const row = [...rows].find(
    el => !window.collectedMailIds.has(el.getAttribute('data-convid'))
  );

  if (!row) return null;

  const id = row.getAttribute('data-convid');
  const senderEmail = row
    .querySelector('span[title*="@"]')
    ?.getAttribute('title') ?? null;

  const list = row.textContent;

  window.pendingMailId = id;
  row.click();

  return { id, senderEmail, list };
}

function markMailCollected() {
  if (window.pendingMailId !== null) {
    window.collectedMailIds.add(window.pendingMailId);
    window.pendingMailId = null;
  }
}

function getNumberOfMails() {
  const container = document.querySelector(
    '#MailList > div > div > div > div > div > div > div > div:nth-child(2)'
  );

  return container
  ? [...container.children]
    .filter(el => el.querySelector('[role="option"]'))
    .length
  : 0;
}

function openMail(number) {
  const wrapper = document.querySelector(
    `#MailList > div > div > div > div > div > div > div > div:nth-child(2) > div:nth-child(${number})`
  );

  const row = wrapper?.querySelector('[role="option"]');
  if (!row) return null;

  const senderEmail = row.querySelector('span[title*="@"]')?.getAttribute('title') ?? null;

  const list = row.textContent;
  row.click();

  return {
    "list": list,
    "senderEmail": senderEmail,
  }
}

function scrollMailList(direction = "down") {
  const list = document.querySelector('#MailList');
  if (!list) throw new Error("MailList not found");

  const candidates = [list, ...list.querySelectorAll('*')];

  for (let parent = list.parentElement; parent; parent = parent.parentElement) {
    candidates.push(parent);
  }

  const scroller = candidates.find(el => {
    const { overflowY } = getComputedStyle(el);

    return /auto|scroll/.test(overflowY) &&
      el.clientHeight > 0 &&
      el.scrollHeight > el.clientHeight;
  });

  if (!scroller) throw new Error("Mail list scroller not found");

  const before = scroller.scrollTop;
  const distance = 100;

  if (direction === "top") {
    scroller.scrollTop = 0;
  } else if (direction === "down" || direction === "up") {
    scroller.scrollTop += direction === "up" ? -distance : distance;
  } else {
    throw new Error("Unknown scroll direction");
  }

  return {
    before,
    after: scroller.scrollTop,
    moved: scroller.scrollTop !== before,
    max: scroller.scrollHeight - scroller.clientHeight,
    element: scroller.outerHTML.slice(0, 500)
  };
}

function readMail() {
  return [...document.querySelectorAll('[id^="UniqueMessageBody_"]')]
    .filter(el => el.getClientRects().length > 0)
    .map(el => el.innerText)
    .join("\n\n");
}
