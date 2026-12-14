# Group Speaker mode — architecture

Several phones play the same song at the same moment so they sound like one
speaker. One person starts a session; others join with a link, a QR code or a
6-character code. The host can give each phone a role such as left, right,
centre or bass.

## 1. What is feasible with May~be's audio sources

| Source | How May~be plays it today | Group sync |
|---|---|---|
| Direct stream (`UnifiedTrack.streamUrl`, from the backend fallback adapter) | `just_audio` URL | **Yes**: every phone downloads the same file, so sample-level control is possible |
| Local / downloaded file | `just_audio` file | Only if the host's file is also reachable as a URL by guests (not yet) |
| Spotify | Web API returns an `open.spotify.com` link, no audio bytes | **No.** Spotify gives no raw PCM or position control per device, and its terms forbid rebroadcasting. A guest can only follow along in their own Spotify app, a few hundred ms apart |
| Apple Music (MusicKit) | DRM, playback inside MusicKit | **No** for the same reasons |
| YouTube Music | no stream URL in the adapter | **No** |

So Group Speaker plays tracks that have a direct, publicly fetchable
`streamUrl`. The UI marks other tracks as "not syncable" and skips them in a
group queue. Every guest fetches the URL themselves, so a URL that is signed for
one user will not work for guests.

## 2. Pieces

```
 Host phone ─┐                       ┌─ Guest phone (left)
             │  WebSocket /group/ws  │
             ├──────► Backend ◄──────┤
             │  (session hub, clock) │
 Guest (right)┘                      └─ Guest (bass)
```

* **Backend session hub** (`backend/src/group/`, Rust/Axum): in-memory sessions keyed by a
  6-character code from an unambiguous alphabet. It is the time authority,
  holds the queue, playback anchor, member list and roles, and relays host
  commands. No audio passes through it.
* **Client** (`lib/features/group/`):
  * `sync/clock_sync.dart`: NTP-style offset estimate to the server clock.
  * `sync/drift_controller.dart`: decides each tick whether to do nothing,
    nudge the playback rate, or hard-seek.
  * `engine/`: a `GroupAudioEngine` interface with a SoLoud implementation
    (`flutter_soloud`). SoLoud gives per-voice pan (left/right roles),
    relative play speed (drift nudging), precise position and seek, and a
    biquad low-pass filter (bass role). `just_audio` has no pan or filters, so
    it is kept for normal playback and not used in a group.
  * `data/group_client.dart`: WebSocket with automatic reconnect and resume.
  * `group_controller.dart`: Riverpod state that ties it together.
  * Screens in the Night Gallery style: start or join, live session with
    members, roles, QR, sync quality and host controls.

## 3. Clock sync

Every client sends `ping{t0}`; the server answers `pong{t0, ts}`; the client
notes `t3` on arrival.

* `rtt = t3 - t0`, `offset = ts - (t0 + t3) / 2`
* 8 rapid samples on join, then one every 2 s. Keep the last 16 and use the
  median offset of the quarter with the lowest RTT, so Wi-Fi spikes are
  ignored. Expected error is about half the best RTT, usually 2–15 ms on a
  hotspot.

## 4. Playback anchor and scheduling

The session state holds one anchor:

```
{ trackIndex, positionMs, anchorServerMs, playing }
expected position at server time T = positionMs + (T - anchorServerMs)
```

When the host presses play the server does not start at once. It sends
`prepare` with the track, waits until every member answers `ready` (the file
is fully loaded) or 8 s pass, then sets `anchorServerMs = now + 600 ms` and
broadcasts. Each phone converts that to its own clock and starts exactly then.
Pause, seek and skip work the same way.

## 5. Drift correction

Every 200 ms each phone compares its real position with the expected one, plus
its own output latency (a per-device setting for Bluetooth or slow DACs, with a
quick "nudge earlier / later" control):

* |error| ≤ 8 ms: rate 1.0
* 8–150 ms: rate 1 ± min(|error| / 4000, 1.5 %), a pitch change people do not hear
* > 150 ms or after a stall: hard seek to the expected position

The phone reports its error to the server so the host sees a sync badge per
member (tight under 20 ms, ok under 60 ms, drifting above).

## 6. Roles

| Role | Effect |
|---|---|
| Stereo | full mix |
| Left / Right | pan -1 / +1, so the phone plays one channel |
| Centre | full mix |
| Bass | low-pass at 150 Hz, +gain |
| Muted | stays in sync silently, for a phone kept as a remote |

The host can set each phone's role and volume, or tap "Auto arrange" to give
alternate joiners left and right. Members can also be grouped into **zones**
(for example "Tent" and "Car") with a per-zone volume and delay, which covers
multi-room use.

## 7. Joining

* Link `https://maybe.app/g/CODE` and app link `maybe://maybe.app/g/CODE` open the
  join screen.
* The session screen shows a QR code of that link. Phone camera apps open it.
* Code entry: 6 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789`.
* Sessions hold at most 16 members and expire 10 minutes after the last member
  leaves.

## 8. Reconnects and host loss

* A client gets `memberId` and a `resumeToken` on join. If the socket drops it
  keeps playing on its own clock and reconnects with backoff (0.5 s to 8 s),
  then sends `resume` and receives the current state.
* A member slot is kept for 60 s. If the host is gone for 30 s the member who
  joined earliest becomes host.

## 9. Security

* Only the host token can change playback, queue or roles; guests can only set
  their own latency and leave.
* Codes are random (31^6 ≈ 887 million); join attempts are rate limited per IP.
* Stream URLs must be `https`. The server never fetches them, so it cannot be
  used to reach internal hosts.
* Messages are parsed into typed serde structs and capped at 640 KB (a full 200-track queue).

## 10. Limits and next steps

* Sessions live in one backend process; scaling out needs Redis pub/sub.
* DRM services cannot join, as described in section 1.
* Next: host-relayed audio for local files, and a mic-based auto-calibration
  (each phone plays a chirp, the host measures arrival times).
