# CI on the self-hosted Mac

beret's `Apple` CI job needs Xcode 27 (the macOS 27 SDK). It runs on the maintainer's Mac
through a switch shared with the other kafkade apps; without it, the job uses GitHub's
`macos-latest` image and fails clearly if that has no Xcode 27. The jobs, their names
and the `CI Pass` gate are the same either way, so branch protection
(`kafkade/github-infra`) needs no change.

## How the switch works

- The repository variable `MACOS_RUNNER` holds the runner's labels as a JSON list
  (`["self-hosted", "macOS", "ARM64", "beret-mac"]`). The `Choose the macOS runner` job
  reads it once per run and logs its choice.
- **Pushes to `main`, runs started by hand, and pull requests from this repository's own
  branches** run on the Mac. Unlike the other apps, pushes go there too, because GitHub's
  images may not have Xcode 27 and a push to `main` is the maintainer's merged code.
- **A fork's pull request always runs on GitHub's machines.** The repository is public,
  and a self-hosted runner would run the pull request's code on the maintainer's Mac as
  the maintainer. Outside contributors' runs also need approval
  (`all_external_contributors`), a second guard.
- Before it tests, the job waits up to 30 minutes for other projects' `xcodebuild test`
  runs on the Mac to finish (`.github/scripts/wait-for-xcodebuild.sh`): test runs share
  testmanagerd and fail each other.
- beret's unit tests use the app as their host but never touch the menu bar, and there
  are no UI tests, so a CI run never moves the pointer or changes the maintainer's bar.

## Turning it on and off

`mac-runners` (in `kafkade/github-infra` `tools/`) manages every app's runner:

```sh
mac-runners check beret   # is everything in place? changes nothing
mac-runners on beret      # start the runner and set MACOS_RUNNER
mac-runners off beret     # unset MACOS_RUNNER first, then stop the runner
```

`on` refuses until the workflow on `main` reads `MACOS_RUNNER` and keeps forks off the
Mac.

After turning the runner on or off, re-run **all** jobs of a run (`gh run rerun <id>`),
not only the failed ones: `--failed` reuses the earlier `Choose the macOS runner`
result, so the Apple job goes back to the runner chosen before the change.

## Set up (done 2026-12-26)

The runner lives in `~/dev/kafkade/.runners/beret-runner`, registered as `beret-mac` with
the label `beret-mac`, and keeps its own cargo and rustup folders (`mac-runners env
beret`). To set it up again on another Mac, `mac-runners setup beret` prints the steps.
