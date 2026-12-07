# AOC physical input switching — local evaluation

Validated manually on 2026-09-18: Studio USB-C input `21`, MacBook HDMI 1 input
`17`. Both directions displayed the expected desktop. Studio DDC reads remained
available while HDMI was active. Earlier automatic fallback to USB-C is not
explained; an input read is not proof of a valid picture.

The Displays page contains explicit controls for this desk only. It resolves exactly one local AOC by vendor/product IDs before each operation;
a stored Studio UUID is never used to address the MacBook display. It persists
the input mapping in local preferences. When the Studio sees no local AOC, Refresh and the two presets use the paired
MacBook app. The MacBook resolves the AOC locally and returns its verified input
or a diagnostic. Both apps must be running version 0.2.13 or later.

Studio desk selects AOC USB-C; Split desk selects AOC HDMI 1. The ViewSonic
is assumed to remain on its existing Studio connection. These are video-only
presets, not keyboard/mouse routing commands. Choosing a preset disables follow.

Optional AOC following is off by default and persists locally when enabled.
The app-lifetime model observes confirmed agent ownership even when settings
are closed. It requires two seconds of stable ownership, serializes DDC work,
coalesces changes to the latest owner, and waits three seconds after an operation
before starting another. Unknown agent state cancels the candidate. Any control
failure disables follow until explicitly re-enabled; no infinite retries occur.
Before a write, the exact UUID must support a valid input read. Temporary read
failures receive up to three attempts with 0.5/1 second delays. A requested input
must be observed three consecutive times, with three-second intervals, even
if already selected. The overall operation has a 30-second deadline (a helper
already running may take up to another three seconds). The complete operation
is serialized against local window-placement polling. This does not lock out
other DDC applications such as Lunar or commands from another Mac. Helper invocations time out after three
seconds. No automatic rollback is sent. Physical monitor controls are the
fallback if a destination has no picture.

The health panel distinguishes macOS desktop dimensions/refresh from actual
link timing and cable bandwidth. It cannot measure the MacBook HDMI mode from
the Studio.

Backend: signed bundled m1ddc, pinned source and MIT license in Vendor/m1ddc.
This is not yet a generic monitor-discovery or routing implementation.

## Visible-screen window placement

Opt-in separately on each Mac under Displays. Each app reads the shared AOC's
actual selected input (two matching reads, four-second polling), using its own
local display UUID discovered by AOC vendor/product IDs. Unknown/failed reads,
ambiguous monitor matches and layout changes cause no window moves. There is
no new network protocol or reliance on keyboard ownership for visibility.

Ordinary, resizable AX windows centered on the hidden AOC move to the remaining
screen (prefer the built-in MacBook display). Minimized, full-screen,
nonstandard and DeskMux windows are skipped. AX calls run off the main actor.
The app retains original and applied bounds in memory; restoration is attempted
only when the window still matches the applied bounds and the source display
geometry is unchanged. Closing DeskMux loses these restoration records.
Disabling preserves current positions and clears the records. Pointer boundaries
and the macOS display arrangement are not changed. Other Spaces and unusual app
window behavior require real-desk testing; readback is not a picture-health test.

MacBook inactive-HDMI DDC access is not yet validated. If unavailable, its UI
reports that window placement is paused rather than guessing the active input.

## Monitor recovery diagnostics (0.2.12)

The helper validates reply source, length, opcode, result, requested VCP feature,
and checksum before decoding values; invalid packets return their raw bytes in
an error. Commands use 50 ms pacing. No alternate input or automatic rollback
is written during recovery. Failed reads and verification outcomes are recorded
as `monitor_control` events in the existing local `network.jsonl` diagnostic log.

October 5 investigation captured the Studio UI's initial-read failure. Retrying
the same UI action successfully selected USB-C. Lunar was also running; cross-app
DDC contention is a possible contributor, not a demonstrated root cause.
Synthetic state-machine and native packet-decoder tests cover transient failures,
no-write-on-read-failure, bounded verification, exclusive polling, malformed and
wrong-feature replies. Physical image and longer-term recurrence remain separate
from DDC readback verification.

The first live round-trip check did not establish stable MacBook selection:
readback changed 17 -> 18 -> 21 without another test write. One reply was a
DDC null message (`6e 80 be`, followed by residual bytes); the hardened decoder
rejected it. This is compatible with an unavailable/busy response, not a valid
input value. The test explicitly restored and confirmed Studio input 21.
Monitor auto-input scanning, destination signal availability and other controllers
remain possible causes of the HDMI fallback; no claim of causation is made.

## MacBook relay verification (0.2.13)

On December 7 the Studio detected only the ViewSonic. The paired MacBook
identified the AOC and returned HDMI 1 (17) after the DDC Get VCP checksum
and read offset were corrected. A Studio preset request reached verification
but did not establish USB-C (21) within 30 seconds. The final read was 17.
A subsequent MacBook preset request confirmed 17 across three reads.
The Studio video signal on USB-C remains unverified.

For a paired Studio, run the signed app executable with
`--macbook-monitor read`, `--macbook-monitor studio`, or
`--macbook-monitor macbook` to exercise the MacBook path directly.
