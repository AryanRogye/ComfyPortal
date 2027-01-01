//
//  gmail_unread_count.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/31/26.
//

(() => {
    if (location.origin !== 'https://mail.google.com' || window !== window.top) return;
    if (typeof navigator.setAppBadge !== 'function') return;

    // Keep the feed on the account open in this tab, e.g. /mail/u/1/.
    const mailbox = location.pathname.match(/^\/mail(?:\/u\/\d+)?(?=\/|$)/);
    if (!mailbox || window.comfyGmailBadgeAttached) return;
    window.comfyGmailBadgeAttached = true;

    let unreadCount;

    function inboxCount() {
        const match = document.title.match(/^Inbox(?: \(([\d,]+)\))? - /);
        return match ? Number(match[1]?.replaceAll(',', '') ?? 0) : null;
    }

    async function showCount(count) {
        if (count === null || count === unreadCount) return;
        await navigator.setAppBadge(count);
        unreadCount = count;
    }

    async function updateBadgeIcon() {
        try {
            const titleCount = inboxCount();
            if (titleCount !== null) {
                await showCount(titleCount);
                return;
            }

            const response = await fetch(location.origin + mailbox[0] + '/feed/atom', {
                cache: 'no-store',
                mode: 'same-origin'
            });
            if (!response.ok) return;

            // Read only the numeric field without passing markup to a DOM sink.
            const count = (await response.text()).match(/<fullcount>\s*(\d+)\s*<\/fullcount>/);
            if (count) await showCount(inboxCount() ?? Number(count[1]));
        } catch (error) {
            console.warn('Could not update Gmail badge', error);
        } finally {
            setTimeout(updateBadgeIcon, 30000);
        }
    }

    const title = document.querySelector('title');
    if (title) {
        new MutationObserver(() => {
            showCount(inboxCount()).catch(error => console.warn('Could not update Gmail badge', error));
        }).observe(title, { childList: true, characterData: true, subtree: true });
    }
    updateBadgeIcon();
})();
