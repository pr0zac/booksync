# T18C starting position on a slow reader

The starting-position chooser sometimes accepted a tap before the EPUB finished
restoring its saved location. On the iPhone 18 Pro Max simulator (iOS 27.2),
fixture-only diagnostics showed that BookSync received **Use reading position**
while restoration was active. The request expired after 5.03 seconds. The
reader finished restoring 9.03 seconds after the tap, leaving the chooser
on screen.

BookSync now shows restoration progress in that space and offers both saved
positions after the reader's initial restoration attempt ends. The chooser
uses the same readiness signal as the adoption action. BookSync offers recovery
options during a later explicit switch at an unmapped passage.

## Simulator evidence

Use the generated reader-control and switching fixtures from the
[README](../../README.md). Run the `BookSyncSwipeTests` scheme in Debug
with parallel testing disabled. Select `ProgressSwitchingUITests` and
`ReaderControlsUITests/testContentsAppearanceSelectionRotationAndReopen`.

- At `814e5f9`, the iPhone 18 Pro simulator passed all four focused UI cases.
  The Pro Max reproduced the chooser failure in a separate run and again with
  temporary fixture diagnostics. The traces used the generated EPUB and
  artificial timing map. See `Remaining-UI-Baseline.xcresult`,
  `Remaining-UI-ProMax-live-log.txt`, and `Chooser-Instrumented-live-events.log`
  under `LocalReports/T18-Acceptance/`.
- An initial verification run on the reused Pro Max reached the restoration
  indicator. The WebKit content process crashed, replacement processes failed
  to launch, and the load timed out. The chooser assertion stopped during
  restoration. The failing UI trace and the simulator's WebKit events are in
  `Chooser-Fix-ProMax-live-log.txt` and
  `Chooser-Fix-ProMax-Web-process.txt`.
- The fixed build passed all four focused UI cases on the iPhone 18 Pro
  simulator (iOS 27.2), with zero failures or skips. The test waited for the
  chooser, tapped once, and verified the saved reading position and explicit
  listening recovery. See `Chooser-Fix-Pro.xcresult` and
  `Chooser-Fix-Pro-summary.json`. XCTest spent about five minutes per case
  collecting crash logs after the UI interactions.
- The chooser and explicit recovery case also passed on a fresh iPhone 18 Pro
  Max simulator running iOS 27.2, with zero failures or skips. See
  `Chooser-Fix-Clean-ProMax.xcresult` and
  `Chooser-Fix-Clean-ProMax-summary.json`.
- The four cases cover first adoption and explicit gap recovery, independent
  reading and listening on a mismatched pair, exact resume and backward
  switching across chapters and relaunch, and reader selection, rotation, and
  reopen.

## Earlier failures in the other cases

In the earlier result bundle, the exact-resume test timed out waiting for its
generated library row before opening either format. The mismatched-pair test
reached the independent reader and its final frame still showed the EPUB loading
indicator. The rotation test's failure attachment showed **Lantern Bend** and
the expected sentence. A separate Vision check recognized **Lantern Bend** in
that saved frame. The underlying causes of the three failures remain
unconfirmed.
