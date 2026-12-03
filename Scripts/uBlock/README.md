# Network Blocking Rule Scripts

This folder is licensed under the **GNU General Public License v3.0** (see
[`LICENSE`](LICENSE)). It is not covered by the MIT license at the root of
this repository.

These scripts generate
`Shared/Features/WebKit/NetworkFiltering/NetworkBlockingRules.json`, the WebKit
content-blocker rule list bundled with ComfyPortal.

## Sources

| List | Project | License |
| --- | --- | --- |
| uBlock filters, uBlock filters – Badware risks | [uBlockOrigin/uAssets](https://github.com/uBlockOrigin/uAssets) | GPL-3.0 |
| EasyList, EasyPrivacy | [easylist.to](https://easylist.to) | GPL-3.0 or CC BY-SA 3.0 |
| Peter Lowe's Ad and tracking server list | [pgl.yoyo.org](https://pgl.yoyo.org/adservers/) | See project site |
| Malicious URL Blocklist | [malware-filter/urlhaus-filter](https://gitlab.com/malware-filter/urlhaus-filter) | See project repository |

The network rules come from the precompiled rulesets in
[uBlock Origin Lite](https://github.com/uBlockOrigin/uBOL-home) (GPL-3.0).
The cosmetic (`css-display-none`) rules come from the uBlock filters and
EasyList snapshots in this folder.

## Contents

- `update-network-blocking-rules.cjs`: converts uBOL's rulesets and the
  cosmetic filters into WebKit content-blocker JSON.
- `uBlock-cosmetic-rules.cjs`: extracts cosmetic rules from the filter
  snapshots.
- `uBlockAdsFilters.txt`, `EasyListFilters.txt`: the filter list snapshots
  used. Their headers record where and when they were taken.
- `validate-network-blocking-rules.swift`, `count-network-blocking-rules.swift`:
  check the output compiles as a WebKit content-rule list.

## Regenerating

```sh
git clone https://github.com/uBlockOrigin/uBOL-home
node Scripts/uBlock/update-network-blocking-rules.cjs path/to/uBOL-home
```

Validation needs Xcode (`xcrun swift`).
