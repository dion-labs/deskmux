# m1ddc diagnostic backend

Sources/headers derived from https://github.com/waydabber/m1ddc
at commit `04d949794102eb8df01ad3681afff6464a3eede2` (MIT; see LICENSE).
Built as a signed helper by build-app.sh. The experimental UI restricts access
to exactly one locally discovered AOC U27B3CF and configured input codes. No shell interpolation is used.

DeskMux local changes include peer-local transport matching, explicit VCP
maximum/current offsets, 50 ms DDC pacing, and validated Get VCP replies
(length, status, feature code and checksum). Invalid replies fail with their
raw bytes rather than being interpreted as an input selection. Decoder tests:
`Scripts/check-ddc-reply.sh` (synthetic packets, AddressSanitizer, no hardware).
