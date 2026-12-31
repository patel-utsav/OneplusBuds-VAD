# OnePlus Nord Buds 4 Pro experiment log

31 December 2026 · MacBook Air · Times in IST

**Checkpoint.** The Mac can read mode and wear state. Separate live
experiments verified Auto → Transparency → Auto, Off → Transparency → Off,
and pausing and resuming YouTube in Brave. The wearer confirmed all three.
The combined test and voice activity detection (VAD) have not run.
The last independent Bluetooth check showed both buds worn and Auto selected.

The repository contains the observer and its offline tests. Mode writes
and playback were one-off experiments. Their procedures and results are
recorded below. There is no background service or microphone capture.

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

## Test environment and settings

- Apple Silicon MacBook Air, macOS 27.3 build 26C62. The buds initially
  appeared as default input, output and system output. The Mac also has
  its own microphone. No microphone choice has been tested for VAD.
- Bluetooth services listed HFP, AVRCP, A2DP, GATT and ACL. The Mac showed
  100% battery and HeyMelody later displayed 100% for each bud.
- The phone was connected simultaneously. ADB was installed on the Mac,
  but no phone-side implementation or firmware change was needed.
- HeyMelody screenshots showed Noise cancellation, Off and Transparency.
  No automatic conversation option was visible. The left stem was set to
  single tap for play/pause, double tap for next, triple tap for assistant,
  slide for volume and one-second hold for ANC/Transparency. Call controls
  were double tap to answer/end and long hold to decline/end.
- Other visible settings included Balanced EQ, 70% alert volume, Windows
  Swift Pair disabled, 3D Audio, Game mode, Sound space, Find my earbuds,
  fit test and earbud care. Alert volume is separate from playback volume.

- OnePlus Nord Buds 4 Pro, firmware 158.158.106. Dual connection to a MacBook
  Air and OnePlus 12R (ColorOS 17 as reported by the user).
- HeyMelody 2.32.0 on the Mac is the iOS build. The UI offers all three
  modes. The left stem hold gesture cycles only ANC and Transparency in
  the supplied screenshots, so it cannot reliably restore Off.
- Auto play/pause is enabled. The wearer reports that removing one bud
  pauses playback and disables ANC, then reinserting it resumes playback
  and restores the ANC level. Both interfaces showed ANC → Off → ANC
  during this test. Manual mode changes appeared immediately in both
  directions between the phone and HeyMelody on the Mac.
- Off alone cannot distinguish removal from a deliberate mode selection.
  The observer uses separate wear events to identify Off while a bud is out.
- The Mac's cached Bluetooth service list included COM9 with UUID
  `0000079A-D102-11E1-9B23-00025B00A5A5`. A read-only CoreBluetooth
  lookup for that UUID returned one connected device matching Nord Buds
  4 Pro. A [Nord Buds 3 Pro report](https://www.reddit.com/r/oneplus/comments/1s5z84r)
  associates this service with noise control on that model. Live mode changes are verified below.

## Live mode notifications

On macOS run `sh tools/observe.sh` with the buds connected.
It subscribes for up to 150 seconds and prints mode and wear changes. Run
`sh tools/observe.sh --test` for offline sample checks.

On firmware 158.158.106, the service above exposed characteristics starting
with 0100079A (write without response) and 0200079A (read and notify).
Phone changes with both buds worn produced these notification frames on
the second characteristic. No control commands were sent.

`AA 0C 00 00 04 02 xx 05 00 03 01 01` followed by

| Observed mode | Final two bytes |
| --- | --- |
| Transparency | 00 01 |
| Off | 08 00 |
| ANC High (Real Time) | 10 00 |
| ANC Moderate | 20 00 |
| ANC Low | 40 00 |
| ANC Auto | 80 00 |

The variable byte xx changed between events. Selecting High → Moderate →
Low → Auto on the phone produced the four ANC values above. Switching
Moderate → Transparency → Noise cancellation restored Moderate in the UI
and produced 20 00 → 00 01 → 20 00. This was a manual test.

Only `03 01 01` mode reports update the selection. Auto (`80 00`) is a
single setting. Ignore `03 04 01` updates and let the earbuds manage intensity.
If Auto was selected before speech, restore Auto after Transparency.
Manual Low (`03 01 01 40 00`) remains a separate setting.

## Wear notifications

With Auto active, removing either bud and keeping it outside the case
produced a wear event before Off. Reinsertion produced a wear event
before Auto. The manual Off comparison showed no preceding wear change.

| Observed state | Left and right fields after 02 03 |
| --- | --- |
| Left out | 01 05 02 07 |
| Right out | 01 07 02 05 |
| Both worn | 01 07 02 07 |

When the last wear report indicates one bud out, the observer reports Off
without replacing the remembered selection. This assumes ordered events.
A manual Off while one bud is out is ambiguous. Both out and in-case
states remain untested.

## Startup status

Run `sh tools/observe.sh --snapshot` with the buds connected. This sends
two status requests over the 0100079A characteristic and exits after the
replies or a 10-second timeout. The default observer remains passive.

- Mode query `0x010C 01 01` returned Auto.
- Wear query `0x0109` returned both buds worn.

Both the initial probe and a fresh launch returned these values with
HeyMelody open. The two readings are sequential. Off during removal
does not reveal the previous mode.

With HeyMelody quit on the Mac and phone settings closed, two fresh
snapshot runs returned Auto and both buds worn. The passive observer
then reported left out → Off → both worn → Auto. A third snapshot
confirmed Auto and both buds worn. Both devices stayed connected
throughout.

After the wearer returned both buds to the closed case and reconnected
them, macOS showed the buds connected and no HeyMelody process. Two
fresh snapshot runs each returned Auto and both buds worn. The phone
was still available for dual connection. Mac-only operation remains untested.

## Five-second listening mode test

A temporary test program confirmed both buds worn and Auto selected.
With HeyMelody closed, it sent the following commands five seconds apart
and queried the current mode after each. The repository observer remains
read-only.

| Request | Command payload for 0x0404 | Mode read back |
| --- | --- | --- |
| Transparency | 01 01 04 | Transparency |
| Resume ANC | 01 01 02 | ANC Auto |

An independent snapshot confirmed Auto and both buds worn. The wearer
heard both changes and reported no issues. The ANC command relies on
the earbuds remembering the previous ANC level.

In a second trial, the program selected Off (`01 01 01`), switched to
Transparency for five seconds and restored Off. It then returned to ANC
for cleanup. Readbacks confirmed Off → Transparency → Off → Auto.
A separate snapshot confirmed Auto and both buds worn. The wearer heard
all four changes and reported no issues. Neither test
sent media or volume commands. Fixed ANC levels remain untested for
programmatic restoration.

Command reference from [OnePlusBudsManager](https://github.com/Sarfraz-droid/OnePlusBudsManager/blob/main/Sources/OPOProtocol/OPOProtocol.swift).

See the [QuickBuds protocol notes](https://github.com/spizganed/QuickBuds/blob/main/docs/OPPO-PROTOCOL.md).

## Brave YouTube web app playback test

With JavaScript from Apple Events enabled in Brave, a one-off test verified
that the YouTube video was advancing, paused it at 64.694 seconds, and
scheduled resume after five seconds. Two checks during the pause showed
the same position. Playback then advanced to 65.757 and 66.774 seconds.
Mac output stayed at 50% and player volume at about 76.4%, both unmuted.
This test did not control ANC. It applies only to the tested YouTube
player. The conversation detector and media integration are still pending.

The wearer confirmed the pause and resume. Brave initially returned error
12 twice because JavaScript from Apple Events was disabled. The test
worked after enabling it in Brave under View → Developer. This permission
allows browser scripting and can be disabled again outside testing.
Chrome was running but the active player was the Brave-installed YouTube
web app. Chrome playback was not tested.

The script used the active YouTube tab and `#movie_player video`. It checked
that playback was advancing, the player was ready, no ad was showing and
the video was neither paused nor ended. It called `pause()` at 64.693677 s.
At about 2 and 4.5 seconds the position was unchanged. A 5000 ms timer
called `play()` only if the URL, source and video element still matched,
the video remained paused and unfinished, and the position was within
0.1 seconds of the pause point. The two subsequent readings were 65.757406
and 66.773806 s. The player volume was 0.7638357836. No volume command
was needed. A manual pause during an existing automatic pause remains
an edge case.

## Bluetooth reproduction details

The Mac found one matching connected device using CoreBluetooth.
The COM7 UUID matched [Google Fast Pair Message Stream](https://developers.google.com/nearby/fast-pair/specifications/extensions/messagestream).
The observer used the service matching COM9. Other cached names included
COM5 and COM8. No device addresses, personal names or raw pairing data
are needed to reproduce these checks.

| Purpose | UUID |
| --- | --- |
| Service | `0000079A-D102-11E1-9B23-00025B00A5A5` |
| Requests, write without response | `0100079A-D102-11E1-9B23-00025B00A5A5` |
| Replies and notifications, read and notify | `0200079A-D102-11E1-9B23-00025B00A5A5` |

A plain characteristic read returned 22 bytes but did not establish both
states. Subscribing first and sending targeted queries produced these
request/reply pairs. Values are hexadecimal and specific to this trial.

| Query | Request | Reply |
| --- | --- | --- |
| Mode | `AA 09 00 00 0C 01 C9 02 00 01 01` | `AA 0C 00 00 0C 81 C9 05 00 00 01 01 80 00` |
| Wear | `AA 07 00 00 09 01 CA 00 00` | `AA 0F 00 00 09 81 CA 08 00 00 03 01 07 02 07 03 04` |

The snapshot decoder checks reply command, sequence, status and frame
shape. The wear notification pattern in these captures was
`AA 0F 00 00 04 02 xx 08 00 02 03 01 LL 02 RR 03 04`.
Selecting Auto produced `03 01 01 80 00` followed by `03 04 01 40 00`.
Only the first updates the selection. No ambient-noise experiment is needed.

The temporary mode test used `AA 0A 00 00 04 04 ss 03 00 01 01 vv`.
Here ss is a sequence byte. The command values vv differ from the reported
mode values. Use 04 for Transparency, 02 for remembered ANC, 01 for Off.
The test checked Auto and both buds worn first, then queried the mode
about 650 ms after each write. A separate process checked the final state.

| Trial | Command times and confirmed results |
| --- | --- |
| Auto | 22:15:10 Transparency → 22:15:15 Auto |
| Off | 22:16:52 Off → 22:16:55 Transparency → 22:17:00 Off → 22:17:03 Auto for cleanup |

Both sequences were audible without reported delays or disconnects.
Offline tests cover six modes, ignored intensity updates, both removal
sequences, manual Off, truncated frames, reply sequence and status errors.
Run `sh tools/observe.sh --test` without wearing the buds.

## Next session

1. Test the combined flow without a microphone first. Save starting mode,
   playback state, player identity and volume. Pause the playing video,
   select Transparency, wait five seconds, restore the original mode and
   resume the same video. Verify both readbacks and volume. Repeat with
   an already paused video and confirm it stays paused.
2. During daytime, test speech detection separately before letting it
   control anything. Compare the built-in Mac microphone with the buds.
   [Apple documents](https://support.apple.com/en-ca/102217) that using a
   Bluetooth headset microphone can reduce playback quality. Check silence,
   wearer speech, nearby speech, media leakage and natural pauses.
3. Test fixed ANC levels, starting in Transparency, the 0% fallback and
   exact volume restoration. Handle removal, manual overrides, switching
   players, disconnects and failed restoration before unattended use.
4. Mac-only Bluetooth, phone playback, other media apps and Android VAD
   remain untested. No microphone or live test is scheduled automatically.
