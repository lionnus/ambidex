# ambidex

ambidex switches your mouse between left- and right-handed. On macOS and GNOME
it adds a button to the top bar that shows L or R, and one click switches hands.
On other Linux desktops you run the `ambidex` command from a terminal or a
keyboard shortcut.

## Install on macOS

1. Download `ambidex-macos.zip` from the
   [latest release](https://github.com/lionnus/ambidex/releases/latest), unzip it
   and move Ambidex to your Applications folder.
2. Open it. The app is not notarized by Apple, so macOS blocks it the first time.
   Go to System Settings > Privacy & Security and click Open Anyway.
3. Right-click the button in the menu bar and choose Open at Login.

Click the button to switch hands, or right-click it for the menu. It needs macOS
13 or later and no Accessibility permission. It swaps the mouse or trackball; on
the MacBook it was tested on, the built-in trackpad kept its normal click.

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

## Desktop support

ambidex checks the session it runs in and uses the first match:

| Session | How ambidex switches |
|---|---|
| macOS | the button mode of the macOS input system (`IOHIDSetMouseButtonMode`) |
| GNOME on X11 or Wayland (Ubuntu, Fedora, Debian, RHEL and others) | the GNOME mouse setting, which GNOME keeps across logins |
| sway | `swaymsg input type:pointer left_handed`, and the same for `type:touchpad` |
| Hyprland | `hyprctl keyword input:left_handed` |
| any other X11 session (KDE on X11, Xfce, Cinnamon, MATE, i3) | `xinput` on each pointer device |

On macOS the app saves the hand and sets it again when it starts, when the Mac
wakes and when a mouse connects. The sway and Hyprland changes last until the next config reload or login. The
`xinput` change lasts until you plug the mouse in again or log out. KDE Plasma
on Wayland is not supported yet.

The top-bar button needs GNOME 3.32 or later. GNOME 45 changed the extension
format, so there are two copies of the button: `gnome-extension-legacy` for
GNOME 3.32 to 44 and `gnome-extension` for 45 and later. `install.sh` picks the
right one.

## Testing

The macOS app is tested on macOS 27 with Apple silicon and a Kensington Orbit
trackball. The Linux version is tested on AlmaLinux 8 with GNOME 3.32, at the desk and over
TigerVNC. `./test.sh` checks the X11 code on a private Xvnc server; it needs
`Xvnc` from TigerVNC and `xinput`. The button for GNOME 45 and later and the
sway and Hyprland code are untested, so reports are welcome.

## Releasing

`./release.sh` builds both downloads into `dist/` on a Mac. Pushing a tag such as
`v1.0.0` builds them on GitHub and publishes the release.

## License

MIT, see [LICENSE](LICENSE).
