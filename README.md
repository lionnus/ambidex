# ambidex

[![Test](https://github.com/lionnus/ambidex/actions/workflows/test.yml/badge.svg)](https://github.com/lionnus/ambidex/actions/workflows/test.yml)

Switch your mouse between left- and right-handed with one click, on macOS and
Linux.

ambidex is made for trackballs and other mice that fit either hand. Swap hands
when one gets tired, or let `ambidex daily` alternate them for you. If you always
use your mouse left-handed, set it once and leave it.

- **One click.** A button in the macOS menu bar or the GNOME top bar shows L or R.
  Click it to switch.
- **A real switch.** ambidex changes the system's own button setting. It does not
  intercept your clicks, so it adds no delay and needs no Accessibility permission.
- **A command too.** Use `ambidex` in scripts and keyboard shortcuts, also on
  sway, Hyprland and other X11 desktops.

## Install on macOS

Needs macOS 13 or later, on Apple silicon or Intel.

1. Download `ambidex-macos.zip` from the
   [latest release](https://github.com/lionnus/ambidex/releases/latest), unzip it
   and move Ambidex to your Applications folder.
2. Open it. The app is not notarized by Apple, so macOS blocks it the first time.
   Go to System Settings > Privacy & Security and click Open Anyway.
3. Right-click the button in the menu bar and choose Open at Login. macOS forgets
   the setting at restart, and the app sets it again when it opens.

For the `ambidex` command, link it into a folder on your `PATH`:

```sh
mkdir -p ~/.local/bin
ln -s /Applications/Ambidex.app/Contents/MacOS/Ambidex ~/.local/bin/ambidex
```

To uninstall, switch to right-handed, turn off Open at Login, quit the app, and
delete it and the link.

## Install on Linux

Download `ambidex-linux.tar.gz` from the
[latest release](https://github.com/lionnus/ambidex/releases/latest), then:

```sh
tar xzf ambidex-linux.tar.gz
cd ambidex-linux
./install.sh
```

The script copies `ambidex` to `~/.local/bin` and adds a "Switch Mouse Hand"
entry to your app menu. On GNOME it also installs the top-bar button and turns
it on. GNOME loads a new extension only after you log out and back in (on X11,
Alt+F2, `r`, Enter also works).

`./install.sh --uninstall` removes the installed files and the `ambidex daily`
autostart entry described below.

## Use

Click the button to switch hands. On macOS, right-click it for the menu. In a
terminal:

```sh
ambidex          # switch to the other hand
ambidex left     # the right button is the primary button
ambidex right    # the left button is the primary button
ambidex status   # print left or right
ambidex daily    # one hand today, the other tomorrow
```

Each command prints the hand that is active afterwards.

If you alternate hands to spread the strain, let `ambidex daily` pick the hand
at each login. On Linux with sway, i3 or Hyprland, add one line to the config:

```
exec ~/.local/bin/ambidex daily                   # sway
exec --no-startup-id ~/.local/bin/ambidex daily   # i3
exec-once = ~/.local/bin/ambidex daily            # Hyprland
```

On other Linux desktops, add an autostart entry:

```sh
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/ambidex-daily.desktop <<EOF
[Desktop Entry]
Type=Application
Name=ambidex daily
Exec=$HOME/.local/bin/ambidex daily
EOF
```

## How it works

| Session | How ambidex switches |
|---|---|
| macOS | the button mode of the input system, with [`IOHIDSetMouseButtonMode`](https://github.com/apple-oss-distributions/IOKitUser/blob/main/hidsystem.subproj/IOHIDLib.h) |
| GNOME on X11 or Wayland (Ubuntu, Fedora, Debian, RHEL and others) | the GNOME mouse setting, which GNOME keeps across logins |
| sway | `swaymsg input type:pointer left_handed`, and the same for `type:touchpad` |
| Hyprland | `hyprctl keyword input:left_handed` |
| any other X11 session (KDE on X11, Xfce, Cinnamon, MATE, i3) | `xinput` on each pointer device |

The top-bar button needs GNOME 3.32 or later. GNOME 45 changed the extension
format, so there are two copies of the button: `gnome-extension-legacy` for
GNOME 3.32 to 44 and `gnome-extension` for 45 and later. `install.sh` picks the
right one.

## Limitations

On macOS:

- The setting applies to every mouse at once. You cannot have one mouse
  left-handed and another right-handed. The built-in trackpad of a MacBook keeps
  its normal click, because it
  [tells macOS not to swap it](https://github.com/apple-oss-distributions/IOHIDFamily/blob/main/IOHIDSystem/IOHIPointing.cpp).
- Apple has deprecated `IOHIDSetMouseButtonMode`. It works on macOS 27, but a
  later version could remove it.
- Turn off button swapping in other tools, such as Logi Options+. Two swaps cancel
  each other out.
- The pointer still points to the left.

On Linux:

- The sway and Hyprland changes last until the next config reload or login. The
  `xinput` change lasts until you plug the mouse in again or log out.
- KDE Plasma on Wayland is not supported yet.

## Development

The macOS app is one file, `macos/ambidex.swift`, and the Linux command is the
`ambidex` script.

```sh
macos/test.sh   # macOS: switches your real mouse setting, then puts it back
./test.sh       # Linux: checks the X11 code; needs Xvnc from TigerVNC and xinput
./release.sh    # macOS: builds both downloads into dist/
```

GitHub runs both tests on every push. Pushing a tag such as `v1.0.0` publishes a
release with both downloads.

The macOS app is used on macOS 27 with a Kensington Orbit trackball, and the Linux
version on AlmaLinux 8 with GNOME 3.32. The menu bar button, the button for GNOME
45 and later and the sway and Hyprland code have no automatic tests, so reports
are welcome.

## License

MIT, see [LICENSE](LICENSE).
