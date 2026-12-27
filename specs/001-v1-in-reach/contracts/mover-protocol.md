# Contract: `beret-mover`, the helper that performs moves

A short-lived executable inside the app bundle (`Contents/Helpers/beret-mover`), spawned
by beret for one batch of moves ([research R8](../research.md#r8-moving-items-safely-verify-in-21)).
It exists so that a crash of either process leaves the other to release input.

## Transport

- Spawned with `posix_spawn`; stdin and stdout are pipes; newline-delimited JSON.
- The app writes one `batch` message, then keeps stdin open until it reads `done` or
  `aborted`.
- Messages never carry item titles, only geometry and process ids.

## Messages

App → helper:

```json
{"type":"batch","version":1,"restore_pointer":{"x":0,"y":0},"hide_pointer":true,
 "steps":[{"pid":123,"press":{"x":0,"y":0},"drop":{"x":0,"y":0},"bar":{"x":0,"y":0,"w":0,"h":0},
           "expand_overflow":true}]}
```

Helper → app, one per step, then a final message:

```json
{"type":"step","index":0,"result":"ok"}
{"type":"done"}
{"type":"aborted","index":0,"reason":"hit_test_mismatch|drop_outside_bar|user_input|timeout|event_post_failed"}
```

The app re-scans the bar between steps; when the scan shows the bar changed unexpectedly,
it closes stdin, which aborts the remaining steps.

## Helper guarantees

1. Before mouse-down: `AXUIElementCopyElementAtPosition` at `press` resolves to `pid`'s
   element; otherwise `aborted: hit_test_mismatch`.
2. Before mouse-up: `drop` is inside `bar`; otherwise the drag returns to `press` and
   ends with `aborted: drop_outside_bar`.
3. Hardware mouse or keyboard input during a step aborts it (`user_input`). Detected by
   comparing `CGEventSourceCounterForEventType` on the `.hidSystemState` source before
   and after each phase of the drag, while the helper posts from a private event source;
   no event tap, so no Input Monitoring (**verify** in #21).
4. Every step ends with a left-mouse-up and a flags-changed event with no modifiers,
   whatever happened; the pointer returns to `restore_pointer` and is shown again.
5. stdin EOF (the app died or aborted) or `SIGTERM`: release (4) and exit.
6. No step runs longer than 2 s; a stuck step is released and reported as `timeout`.

## App guarantees

- A dispatch process source on the helper's pid: if it exits without `done` or
  `aborted`, the app itself posts the release events (4) and restores the pointer.
- One helper at a time; layout edits are refused while one runs.
- The pointer moves only inside an `apply` the person started, after the notice
  (FR-018).
