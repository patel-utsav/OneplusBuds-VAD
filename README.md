# OneplusBuds-VAD

Voice activity detection (VAD) with OnePlus Buds.

## Status

Bluetooth mode and wear observer. No automatic controls yet.

## Conversation behavior

When the wearer starts speaking, remember the selected listening mode (including Auto or a fixed ANC level),
playback state and media volume. Other people's speech alone should not trigger
the feature. Keep the original values throughout the conversation.

| Before speech | During conversation | After conversation |
| --- | --- | --- |
| Noise cancellation | Transparency | Noise cancellation at the previous level |
| Off | Transparency | Off |
| Transparency | Transparency | Transparency |

Pause playing media if possible. If pausing fails or is unavailable, reduce
media volume to 0% and restore the previous volume afterwards. Resume only
media the feature paused. Five seconds of silence is a proposed test value.

## Diagnostics on macOS

The Swift observer requires the Swift compiler and macOS CoreBluetooth.
Run these from the repository root.

| Command | Behavior |
| --- | --- |
| `sh tools/observe.sh --test` | Run offline decoder checks without connecting to the earbuds |
| `sh tools/observe.sh --snapshot` | Query the current mode and wear state, then exit |
| `sh tools/observe.sh` | Listen for changes for up to 150 seconds |

For live checks, connect the buds to the Mac first. The observer does
not switch modes, use the microphone or control media.

See [test results and next steps](TEST_RESULTS.md) for the hardware setup,
Bluetooth messages, manual confirmations and remaining work.
