# 0009: No library validation until there is a Developer ID

- Status: accepted
- Date: 2026-12-22

## Context

Versions 0.1.0 and 0.1.1 did not open. The app and the Finder preview both load
`BrudCore.framework` and both use the hardened runtime, which only loads
libraries signed by the same Apple developer team. The project has no Apple
developer account, so everything is signed ad hoc, without a team, and macOS
stopped the app at launch ("mapping process and mapped file have different Team
IDs").

Nothing caught it: tests and daily use ran Debug builds, which Xcode signs
without the hardened runtime.

## Decision

Give the app and the preview extension the entitlement
`com.apple.security.cs.disable-library-validation`. Both need it: started
directly, the old preview stopped with the same error.

Turning the hardened runtime off would also have worked, but it would have
dropped its other protections as well. Linking the framework's code into both
programs would have doubled the grammars in the download (roadmap P19).

`scripts/check-launch.sh` opens an app and requires a window, the loaded
framework and a preview that can load it. `scripts/release.sh` runs it on the
app from the finished zip and disk image, and CI runs that script.

## Consequences

- The app may load libraries from other signers. It has no plugins and loads
  only its own framework.
- With a Developer ID the parts share a team. Then remove the entitlement from
  `App/BrudText.entitlements` and `QuickLook/QuickLook.entitlements`.
- The check doesn't cover Intel Macs unless it runs on one, nor the first-open
  confirmation macOS shows for apps that aren't notarized.
