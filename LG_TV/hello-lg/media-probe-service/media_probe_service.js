/* eslint-disable import/no-unresolved */
var fs = require("fs");
var path = require("path");

process.env.NODE_PATH = [
    path.join(__dirname, "node_modules"),
    process.env.NODE_PATH || ""
].filter(Boolean).join(path.delimiter);
require("module").Module._initPaths();

var pkgInfo = require("./package.json");
var Service = require("webos-service");
var service = new Service(pkgInfo.name, null, {
    idleTimer: 3600
});

var MEDIA_SERVICE_URI = "luna://com.webos.media";
var APP_MANAGER_URI = "luna://com.webos.applicationManager";
var SNAPSHOT_PREFIX = "/tmp/huluportaltv-media";
var COMMAND_PATH = SNAPSHOT_PREFIX + "-command.json";
var COMMAND_RESULT_PATH = SNAPSHOT_PREFIX + "-command-result.json";
var lastCommandId = null;

function writeSnapshot(name, payload) {
    try {
        fs.writeFileSync(
            SNAPSHOT_PREFIX + "-" + name + ".json",
            JSON.stringify(payload, null, 2),
            "utf8"
        );
    } catch (error) {
        global.console.error("Failed to write snapshot", name, error && error.message);
    }
}

function callLuna(uri, payload) {
    return new Promise(function(resolve) {
        var settled = false;
        var timer = setTimeout(function() {
            if (settled) {
                return;
            }
            settled = true;
            resolve({
                returnValue: false,
                errorText: "Timed out calling " + uri,
                uri: uri,
                timedOut: true
            });
        }, 3000);

        try {
            service.call(uri, payload || {}, function(message) {
                if (settled) {
                    return;
                }
                settled = true;
                clearTimeout(timer);
                resolve((message && message.payload) || {
                    returnValue: false,
                    errorText: "No payload returned",
                    uri: uri
                });
            });
        } catch (error) {
            clearTimeout(timer);
            resolve({
                returnValue: false,
                errorText: error && error.message ? error.message : String(error),
                uri: uri,
                threw: true
            });
        }
    });
}

function uniqueStrings(values) {
    var seen = {};
    var result = [];
    values.forEach(function(value) {
        if (typeof value !== "string" || !value || seen[value]) {
            return;
        }
        seen[value] = true;
        result.push(value);
    });
    return result;
}

function collectValuesByKey(input, keys, output) {
    if (!input || typeof input !== "object") {
        return;
    }

    Object.keys(input).forEach(function(key) {
        var value = input[key];
        if (keys.indexOf(key) !== -1) {
            if (Array.isArray(value)) {
                value.forEach(function(item) {
                    output.push(item);
                });
            } else {
                output.push(value);
            }
        }

        if (Array.isArray(value)) {
            value.forEach(function(item) {
                collectValuesByKey(item, keys, output);
            });
            return;
        }

        if (value && typeof value === "object") {
            collectValuesByKey(value, keys, output);
        }
    });
}

function extractMediaIds(payload) {
    var raw = [];
    collectValuesByKey(payload, ["mediaId", "media_id"], raw);
    return uniqueStrings(raw.filter(function(item) {
        return typeof item === "string";
    }));
}

function extractNumberByHints(payload, hints) {
    var numbers = [];

    function walk(input) {
        if (!input || typeof input !== "object") {
            return;
        }

        Object.keys(input).forEach(function(key) {
            var value = input[key];
            var lowerKey = key.toLowerCase();

            if (typeof value === "number") {
                for (var index = 0; index < hints.length; index += 1) {
                    if (lowerKey.indexOf(hints[index]) !== -1) {
                        numbers.push({ key: key, value: value });
                        break;
                    }
                }
            }

            if (Array.isArray(value)) {
                value.forEach(walk);
                return;
            }

            if (value && typeof value === "object") {
                walk(value);
            }
        });
    }

    walk(payload);
    return numbers.length ? numbers[0] : null;
}

function guessPositionInfo(statePayload) {
    var preferred = extractNumberByHints(statePayload, [
        "currenttime",
        "position",
        "elapsed",
        "mediatime",
        "time"
    ]);

    if (!preferred || !isFinite(preferred.value)) {
        return null;
    }

    var guessedMilliseconds = preferred.value;
    if (Math.abs(preferred.value) < 10000) {
        guessedMilliseconds = preferred.value * 1000;
    }

    return {
        sourceKey: preferred.key,
        rawValue: preferred.value,
        guessedMilliseconds: guessedMilliseconds
    };
}

function buildSeekAttempts(mediaId, deltaSeconds, statePayload) {
    var deltaMs = deltaSeconds * 1000;
    var attempts = [
        { label: "offset-milliseconds", payload: { mediaId: mediaId, offset: deltaMs } },
        { label: "offset-seconds", payload: { mediaId: mediaId, offset: deltaSeconds } },
        { label: "position-milliseconds-relative", payload: { mediaId: mediaId, position: deltaMs, relative: true } },
        { label: "position-seconds-relative", payload: { mediaId: mediaId, position: deltaSeconds, relative: true } }
    ];

    var positionInfo = guessPositionInfo(statePayload);
    if (positionInfo) {
        attempts.push({
            label: "position-milliseconds-absolute",
            payload: {
                mediaId: mediaId,
                position: Math.max(0, Math.round(positionInfo.guessedMilliseconds + deltaMs))
            }
        });
        attempts.push({
            label: "position-seconds-absolute",
            payload: {
                mediaId: mediaId,
                position: Math.max(0, Math.round((positionInfo.guessedMilliseconds + deltaMs) / 1000))
            }
        });
    }

    return {
        attempts: attempts,
        positionInfo: positionInfo
    };
}

function buildPingResult() {
    return {
        returnValue: true,
        service: pkgInfo.name,
        timestamp: new Date().toISOString()
    };
}

function inspectMediaState() {
    return Promise.all([
        callLuna(MEDIA_SERVICE_URI + "/getActivePipelines", {}),
        callLuna(MEDIA_SERVICE_URI + "/getForegroundAppInfo", {}),
        callLuna(APP_MANAGER_URI + "/getForegroundAppInfo", {})
    ]).then(function(results) {
        var activePipelines = results[0];
        var mediaForeground = results[1];
        var appForeground = results[2];

        return {
            returnValue: true,
            activePipelines: activePipelines,
            mediaForeground: mediaForeground,
            appForeground: appForeground,
            discoveredMediaIds: uniqueStrings(
                extractMediaIds(activePipelines)
                    .concat(extractMediaIds(mediaForeground))
                    .concat(extractMediaIds(appForeground))
            ),
            timestamp: new Date().toISOString()
        };
    });
}

function findFirstMediaId(probeResult) {
    if (probeResult && probeResult.discoveredMediaIds && probeResult.discoveredMediaIds.length) {
        return probeResult.discoveredMediaIds[0];
    }
    return null;
}

function runProbe() {
    return inspectMediaState()
        .then(function(result) {
            writeSnapshot("probe", result);
            return result;
        })
        .catch(function(error) {
            var failure = {
                returnValue: false,
                errorText: error && error.message ? error.message : String(error)
            };
            writeSnapshot("probe", failure);
            return failure;
        });
}

function runSeek(payload) {
    var deltaSeconds = Number((payload && payload.deltaSeconds) || 15);
    var requestedMediaId = payload && payload.mediaId;

    return inspectMediaState()
        .then(function(probeResult) {
            var mediaId = requestedMediaId || findFirstMediaId(probeResult);
            if (!mediaId) {
                return {
                    returnValue: false,
                    errorText: "No mediaId found in active pipelines",
                    probe: probeResult
                };
            }

            return callLuna(MEDIA_SERVICE_URI + "/getPipelineState", {
                mediaId: mediaId
            }).then(function(statePayload) {
                var built = buildSeekAttempts(mediaId, deltaSeconds, statePayload);
                var responses = [];
                var sequence = Promise.resolve(null);

                built.attempts.forEach(function(attempt) {
                    sequence = sequence.then(function(successfulResult) {
                        if (successfulResult && successfulResult.returnValue) {
                            return successfulResult;
                        }

                        return callLuna(MEDIA_SERVICE_URI + "/seek", attempt.payload)
                            .then(function(result) {
                                responses.push({
                                    label: attempt.label,
                                    payload: attempt.payload,
                                    result: result
                                });

                                if (result && result.returnValue) {
                                    return {
                                        returnValue: true,
                                        mediaId: mediaId,
                                        deltaSeconds: deltaSeconds,
                                        statePayload: statePayload,
                                        positionInfo: built.positionInfo,
                                        successfulAttempt: attempt,
                                        successfulResponse: result,
                                        attempts: responses,
                                        probe: probeResult
                                    };
                                }

                                return null;
                            });
                    });
                });

                return sequence.then(function(successfulResult) {
                    if (successfulResult && successfulResult.returnValue) {
                        return successfulResult;
                    }

                    return {
                        returnValue: false,
                        errorText: "No seek attempt returned success",
                        mediaId: mediaId,
                        deltaSeconds: deltaSeconds,
                        statePayload: statePayload,
                        positionInfo: built.positionInfo,
                        attempts: responses,
                        probe: probeResult
                    };
                });
            });
        })
        .then(function(result) {
            writeSnapshot("seek", result);
            return result;
        })
        .catch(function(error) {
            var failure = {
                returnValue: false,
                errorText: error && error.message ? error.message : String(error)
            };
            writeSnapshot("seek", failure);
            return failure;
        });
}

function runCallMedia(payload) {
    var method = payload && payload.method;
    var mediaPayload = (payload && payload.payload) || {};

    if (!method) {
        return Promise.resolve({
            returnValue: false,
            errorText: "argument 'method' is required"
        });
    }

    return callLuna(MEDIA_SERVICE_URI + "/" + method, mediaPayload)
        .then(function(result) {
            var response = {
                returnValue: true,
                method: method,
                payload: mediaPayload,
                result: result
            };
            writeSnapshot("callMedia", response);
            return response;
        })
        .catch(function(error) {
            var failure = {
                returnValue: false,
                errorText: error && error.message ? error.message : String(error)
            };
            writeSnapshot("callMedia", failure);
            return failure;
        });
}

function executeCommand(command) {
    if (!command || !command.type) {
        return Promise.resolve({
            returnValue: false,
            errorText: "Command payload must include 'type'"
        });
    }

    switch (command.type) {
    case "ping":
        return Promise.resolve(buildPingResult());
    case "probe":
        return runProbe();
    case "seekBy":
        return runSeek(command.payload || {});
    case "callMedia":
        return runCallMedia(command.payload || {});
    default:
        return Promise.resolve({
            returnValue: false,
            errorText: "Unsupported command type: " + command.type
        });
    }
}

function writeCommandResult(result, requestId) {
    var payload = {
        requestId: requestId,
        timestamp: new Date().toISOString(),
        result: result
    };
    writeSnapshot("command-result", payload);
    try {
        fs.writeFileSync(COMMAND_RESULT_PATH, JSON.stringify(payload, null, 2), "utf8");
    } catch (error) {
        global.console.error("Failed to write command result", error && error.message);
    }
}

function startCommandWatcher() {
    fs.watchFile(COMMAND_PATH, { interval: 700 }, function(curr, prev) {
        if (!curr || curr.mtimeMs === prev.mtimeMs || curr.size === 0) {
            return;
        }

        try {
            var command = JSON.parse(fs.readFileSync(COMMAND_PATH, "utf8"));
            if (!command.requestId || command.requestId === lastCommandId) {
                return;
            }
            lastCommandId = command.requestId;

            executeCommand(command).then(function(result) {
                writeCommandResult(result, command.requestId);
            });
        } catch (error) {
            writeCommandResult({
                returnValue: false,
                errorText: error && error.message ? error.message : String(error)
            }, "invalid-command");
        }
    });
}

service.register("ping", function(message) {
    var result = buildPingResult();
    writeSnapshot("ping", result);
    message.respond(result);
});

service.register("probe", function(message) {
    runProbe().then(function(result) {
        message.respond(result);
    });
});

service.register("callMedia", function(message) {
    runCallMedia(message.payload || {}).then(function(result) {
        message.respond(result);
    });
});

service.register("seekBy", function(message) {
    runSeek(message.payload || {}).then(function(result) {
        message.respond(result);
    });
});

writeSnapshot("service-ready", buildPingResult());
startCommandWatcher();
