# ghostty-release-kit

Builds, tests and releases [Ghostty](https://ghostty.org) for **Windows** (x64 and Arm64): an
early, unofficial port. The Ghostty code lives in the fork,
[congzhangzh/ghostty](https://github.com/congzhangzh/ghostty); this repository holds only what
turns a commit of it into a release: the pin, the build, the tests and the release notes.
[docs/PLAN.md](docs/PLAN.md) is the technical roadmap: what upstream already had, what the port
adds, and which parts have landed; [docs/DESIGN.md](docs/DESIGN.md) is how it works.

## Install

Take the newest [release](../../releases/latest) and run
`ghostty-<version>-windows-x86_64-setup.exe` (or `-aarch64-setup.exe` on Windows on Arm): it
installs for you alone, with no admin rights, into `%LOCALAPPDATA%\Programs\Ghostty`, adds
Ghostty to the Start menu and "Open Ghostty here" to folders in Explorer, and uninstalls from
Settings > Apps. It is not signed yet, so SmartScreen says "Windows protected your PC" the first
time: More info, then Run anyway. Or unzip `ghostty-<version>-windows-x86_64.zip` (`-aarch64`)
anywhere and run `ghostty.exe`; the `README.txt` beside it says what works and what does not
yet. With the zip or with PyPI (`uv tool install ghostty-for-windows`), `ghostty +setup --yes`
adds the Start menu shortcut and "Open Ghostty here" as the setup does (`--remove` takes them out
again), and `ghostty +doctor` checks an install.

Ghostty opens in the folder it is started from: type `ghostty` in Explorer's address bar or in a
shell. From the Start menu, Win+R or a double-click it opens in your user folder. To always open
in one place, set `working-directory` in the config.

Ghostty for Windows opens a local stats pipe (`\\.\pipe\ghostty-<pid>.stats`) for your own
tools: frame timings, CPU and memory, tab titles. Only processes of your own user on this
machine can open it, and it never carries what is on the screen. GHOSTTY_STATS_IPC=off turns it
off.

## Feature families

Recorded by CI on a clean GitHub Windows runner (`ci/demo/`), and looked at frame by frame before
they are published. These are from release 20261205.2.

**Workspace**: tabs, splits you can drag and zoom, and a cheat sheet of the keys (Ctrl+Shift+?).

![workspace](../../releases/download/20261205.2/demo-workspace.gif)

**Look**: the window menu's themes and fonts, and light and dark pairs (Ctrl+Shift+F12).

![look](../../releases/download/20261205.2/demo-look.gif)

**Focus**: full screen (F11), with the bar back when the mouse goes to the top.

![focus](../../releases/download/20261205.2/demo-focus.gif)

**Commands**: the command palette (Ctrl+Shift+P): type what you want, and it runs.

![commands](../../releases/download/20261205.2/demo-commands.gif)

**Speed**: the stats overlay (Ctrl+Shift+I) while 20000 lines scroll. A cloud runner has no GPU,
so this shows the overlay, not the speed.

![speed](../../releases/download/20261205.2/demo-speed.gif)

**Agents**: what a program running in a tab tells you, as on macOS: a thin progress bar along its
pane (red on an error), and a bell on its tab until you look at it.

![agents](../../releases/download/20261205.2/demo-agents.gif)

## Translations

The Windows host's menus, hints and dialogs are translated into Simplified and Traditional
Chinese, Japanese and French by machine. To correct one, edit `windows/i18n/<lang>.txt` in
[the fork](https://github.com/congzhangzh/ghostty/tree/integration-windows/windows/i18n) and send
a pull request, or open an issue with the line and the fix; `windows/i18n/README.md` says how.

## What the port is

Upstream Ghostty already had the parts under the app on Windows (ConPTY, fonts, libghostty-vt)
but no app. The port adds, on upstream `main`:

- an OpenGL renderer path through **WGL** (upstream's renderer only knew surfaceless EGL);
- a Windows platform in libghostty's embedded runtime, and a call for hosts to take the
  rendered frames;
- `windows/`, **`ghostty.exe`**: a Win32 host on libghostty, as the macOS app is a Swift host
  on it;
- fixes to Windows paths upstream never ran: the C API's start, the pty read thread's
  shutdown, an LLP64 ABI slip in the OpenGL bindings, unwind tables in release builds.

## From a fix to a release

| Where | What |
|---|---|
| fork, `feature-windows` | The port, one commit per part, on upstream `main` |
| fork, `integration-windows` | upstream `main` plus the feature branches, rebuilt whenever one of them or the base moves |
| kit, run with `ref` | Tests a fork branch before it is picked: `gh workflow run kit.yml -R congzhangzh/ghostty-release-kit -f ref=integration-windows` |
| fork, `release-YYYYMMDD.N` | A tested `integration-windows` commit, picked as a release; never moves |
| kit, `sources.lock` | Pins that commit; the push to `main` builds and tests it and publishes the rolling release |

**Rolling releases**, as our other kits make them: every push to `main` that passes publishes
the release `<YYYYMMDD>.<N>`, as GitHub's latest release, once, never replaced. A push that
changes nothing the packages are made of (a pin line of `sources.lock`, `ci/build.sh`,
`ci/about.py`, `ci/README.txt`, the notices, `installer/ghostty.iss`) publishes nothing: a
change to the other scripts or the workflow is built and tested only, and docs build nothing.
[`ci/changes.sh`](ci/changes.sh) decides, and the notes of each release carry a `kit-key`
naming those inputs. Pull requests and runs with `ref` only build and test.

The version is `<upstream version>+r<YYYYMMDD>.<N>`, e.g. `1.4.1-dev+r20261122.1`, where
`r<YYYYMMDD>.<N>` names the fork's release branch.

## What a run does

[`.github/workflows/kit.yml`](.github/workflows/kit.yml), on `ubuntu-latest`:

1. [`ci/resolve.sh`](ci/resolve.sh) reads [`sources.lock`](sources.lock), fetches the fork and
   checks the pin: the pinned commit must still be the tip of its release branch, and the
   pinned upstream base an ancestor of it.
2. [`ci/build.sh`](ci/build.sh) cross-compiles with Zig, for `x86_64-windows-gnu` and
   `aarch64-windows-gnu`: libghostty (ReleaseFast), then `ghostty.exe` linked against its
   static library, zipped with Ghostty's license and [`ci/README.txt`](ci/README.txt).
3. [`ci/test-wine.sh`](ci/test-wine.sh) runs the x64 build under Wine on a virtual X server,
   with OpenGL from Mesa's llvmpipe, and checks one layer at a time: the window appears; typed
   keys reach `cmd.exe` through ConPTY (the command writes a marker file); the renderer drew
   the text (the screenshot gains text pixels); `exit` closes the window and ends the process;
   [`ci/wine/run-all.sh`](ci/wine/run-all.sh) runs it first, then the rest of `ci/wine/` (tabs,
   themes, the stats pipe, notifications…).
4. [`ci/test-windows.ps1`](ci/test-windows.ps1) runs both builds on GitHub's Windows virtual
   machines, `windows-latest` (x64) and `windows-11-arm` (Arm64), with Mesa's llvmpipe since
   they have no GPU driver. Beside it: the setup (`installer`, `installer-test`), the PyPI
   wheels (`pypi`, `pypi-test`), a throughput bench, py-screen inside Ghostty (`pys`) and the
   feature demos (`demo`); the bench, `pys` and the demos are reported, not required. The tests run Ghostty in batch mode (`GHOSTTY_BATCH=1`), so nothing opens by
   itself. The `gate` job gives the run one verdict: the build, `wine-x64` and `windows` must
   pass.
5. On `main`, for the pin only, and only when the gate and the setup test passed,
   [`ci/publish-release.py`](ci/publish-release.py) publishes the rolling release unless its
   inputs or its version are already released: a draft with the assets first, then the
   release, which creates the tag, so a failure leaves at most a draft. Every run also keeps
   its build, the test log and the screenshots as a workflow artifact.

The same runs locally on Linux with Zig, Wine, Xvfb, xdotool and ImageMagick:

```sh
eval "$(ci/resolve.sh . /some/work/ghostty)"
git -C /some/work/ghostty checkout -q "$SHA"
ci/build.sh /some/work/ghostty "$VERSION" out x86_64 aarch64
xvfb-run -a ci/test-wine.sh "out/work/pkg-x86_64/ghostty-$VERSION-windows-x86_64/ghostty.exe" out/test
```

## Upstream

Ghostty's [AI usage policy](https://github.com/ghostty-org/ghostty/blob/main/AI_POLICY.md)
asks for full disclosure and a human who fully understands every change. Nothing here is
submitted upstream by an agent; what is worth offering upstream is taken there by a person,
in their own words and code.

## License

The kit's own files (`ci/`, `.github/`, `docs/`, this README) are under the Apache License 2.0
([`LICENSE`](LICENSE)). Ghostty is MIT licensed; each zip carries its license.
