# Hulu Portal TV

webOS TV version of the iOS Hulu shell in `../../HuluPortal`.

## Architecture

The iOS app uses `WKWebView`, so it can keep Hulu inside custom app chrome.
The webOS TV version cannot do that the same way:

- webOS TV packaged apps are standard HTML/CSS/JS apps
- Hulu blocks iframe embedding with `X-Frame-Options: DENY`
- the workable TV pattern is a local shell that launches Hulu full-screen in the app window

This project mirrors the parts that still make sense on TV:

- local tab presets
- freeroam mode
- editable home URL
- settings stored in `localStorage`
- remote-friendly focus navigation
- JS service probe for `com.webos.media`

## Media probe

These scripts talk to the packaged JS service while Hulu is playing on the TV:

```sh
./service-ping.sh
./media-probe.sh
./seek-media.sh 15
```

`service-ping.sh` verifies that the packaged JS service itself is responding.
`media-probe.sh` dumps the raw active-pipeline response and any discovered `mediaId` values.
`seek-media.sh 15` is a best-effort `+15s` seek experiment using the discovered media session.

Keep the Hulu Portal TV app open on the TV before using these scripts so the JS service is running.

## Run on the TV

Fastest option:

```sh
./run.sh
```

Or with a different device name:

```sh
./run.sh emulator
```

Manual flow:

```sh
source ~/.nvm/nvm.sh
nvm use
ares-package . media-probe-service
ares-install -d HomeLGTV com.aryanrogye.app.huluportaltv_1.0.0_all.ipk
ares-launch -d HomeLGTV com.aryanrogye.app.huluportaltv
```

## Tooling note

The LG `ares-*` CLI in this setup fails under Node `25.8.2`.
Use Node `16.20.2` in this folder.

If you see `isDate is not a function`, the shell is using the wrong Node version.

## App ID note

The app ID changed from the original hello-world ID because LG requires JS-service apps
to avoid hyphens in the app ID.
