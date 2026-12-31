# session-gpd

[![ci](https://github.com/goabonga/session-gpd/actions/workflows/ci.yml/badge.svg)](https://github.com/goabonga/session-gpd/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/goabonga/session-gpd)](https://github.com/goabonga/session-gpd/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A kiosk terminal session for a small Linux machine: cage runs foot, which runs tmux.

## Requirements

- [cage](https://github.com/cage-kiosk/cage) and
  [foot](https://codeberg.org/dnkl/foot) at run time, and a POSIX shell;
- `wlr-randr` to rotate the screen;
- [tmux](https://github.com/tmux/tmux) and `bash`, for the session inside
  the terminal (the configuration is written for tmux 3.8), and a Nerd Font
  for its status line (the packaged terminal configuration names
  `MesloLGS Nerd Font Mono`);
- OpenSSH for `tmux-ssh` and the Remote SSH menu;
- optionally `mixer` ([mixer-gpd](https://github.com/goabonga/mixer-gpd)) or
  `amixer` (alsa-utils), for the volume in the status line;
- optionally `iwd`, for the Wi-Fi menu;
- optionally `openvpn`, for the VPN menu;
- optionally `bluetooth`
  ([bluetooth-gpd](https://github.com/goabonga/bluetooth-gpd)) and `mixer`
  (mixer-gpd), for their items of the session menu;
- optionally `remote-i3`, for Remote VNC;
- optionally [keyd](https://github.com/rvaiya/keyd), for the long press on
  Super;
- `make` to install; `make test` also needs `foot` and `tmux`.

## Installation

```bash
make PREFIX=/usr
sudo make install PREFIX=/usr
```

`make` writes the installation paths into the files, in `build/`: use the
same `PREFIX` and `SYSCONFDIR` for `make` and `make install`. `make install`
honours `DESTDIR` and installs, under `$(PREFIX)` (default `/usr/local`):

- `bin/session-gpd`, the launcher;
- `bin/tmux-ssh`;
- `lib/session-gpd/`, the helpers the session runs;
- `share/session-gpd/foot.ini` and `share/session-gpd/tmux.conf`, the
  configurations of the terminal and of tmux;
- `share/session-gpd/examples/`, files to copy and adapt;
- `share/man/man1/session-gpd.1`, the manual page;

and `$(SYSCONFDIR)/session-gpd.conf` (default `/etc`), a commented
configuration that changes nothing.

`make uninstall` removes these files, `session-gpd.conf` included.

`make help` lists the targets and the options.

## Starting the session

```bash
session-gpd
session-gpd --help
session-gpd --version
```

`session-gpd` starts the cage compositor, which shows one program full
screen: the foot terminal, which runs tmux. It returns when the terminal is
closed, with the status of cage. Switching to another virtual terminal with
Ctrl+Alt+Fn stays possible. What cage and foot print goes to
`~/.cache/session-gpd.log`.

A package cannot change a login shell: to start the session after a login
on a virtual terminal, add this to `~/.zprofile`, `~/.bash_profile` or
`~/.profile`:

```sh
# Start session-gpd after a login on a tty. Leaving the session logs out;
# if it fails, the shell stays.
if [ -z "$WAYLAND_DISPLAY" ]; then
  case $(tty) in
    /dev/tty[0-9]*)
      session-gpd && exit
      echo 'session-gpd failed, see ~/.cache/session-gpd.log' >&2
      ;;
  esac
fi
```

## Screen rotation

The screen is rotated when the session starts if an output and a transform
are configured, in `/etc/session-gpd.conf` or, taking precedence key by key,
in `~/.config/session-gpd/session.conf`:

```
OUTPUT=DSI-1
TRANSFORM=270
```

These are the values for the GPD Pocket, whose panel is a portrait one.
`OUTPUT` is the name of the output as `wlr-randr` lists it inside the
session; `TRANSFORM` is `normal`, `90`, `180`, `270`, `flipped`,
`flipped-90`, `flipped-180` or `flipped-270`. Nothing is rotated while one
of them is unset, which is the default; an empty value in the user file
clears the one of the system file.

The files hold `KEY=value` lines; blank lines and lines starting with `#`
are skipped, the value may be quoted. An unknown key or an invalid value is
reported in the log and ignored.

## Terminal

foot is started with `--config`, on the packaged
`share/session-gpd/foot.ini`: the foot configuration of the user and
`/etc/xdg/foot/foot.ini` are not read. To change a setting, create
`~/.config/session-gpd/foot.ini`: when it exists it replaces the packaged
file. It can include it and override only what differs:

```ini
include=/usr/share/session-gpd/foot.ini
font=monospace:size=12
```

## tmux

When tmux is installed, the terminal runs it: the most recent session is
attached, else a session named `main` is created with the packaged
`share/session-gpd/tmux.conf`. The sessions outlive the terminal, so
logging in again comes back to them. Without tmux, the terminal runs the
shell.

The prefix is `Ctrl+a`. Windows and panes are numbered from 1, the mouse is
enabled and copy mode uses the vi keys. After the prefix:

| Key | Action |
| --- | --- |
| `Ctrl+a` | send the prefix to the program |
| `r` | reload the configuration |
| `c` | new window, in the directory of the pane |
| `\|`, `-` | split, the new pane on the right or below |
| `Left`, `Right` | previous or next window |
| `Shift+Left`, `Shift+Right` | move the window left or right |
| `Ctrl+arrow`, `h` `j` `k` `l` | select the pane in that direction |
| `Ctrl+Shift+arrow` | move the pane in that direction |

The other keys of tmux keep their default bindings.

To add options and bindings, write them in
`~/.config/session-gpd/tmux.conf`: the packaged file reads it when it
exists. A tmux server started outside the session (over SSH for instance)
does not read the packaged file; to get the same configuration there, put
this in `~/.tmux.conf`:

```
source-file /usr/share/session-gpd/tmux.conf
```

`share/session-gpd/examples/tmux.conf` is an example of such a user file: it
binds Alt+key combinations that type the accented letters and the symbols a
US keyboard lacks.

### Super key

In the session, these combinations work without the prefix:

| Key | Action |
| --- | --- |
| `Super+Shift+N` | new window |
| `Super+Shift+Left`, `Super+Shift+Right` | previous or next window |
| `Super+N` | split along the longest side of the pane |
| `Super+Enter`, `Super+Shift+Enter` | split, the new pane on the right or below |
| `Super+arrow` | select the pane in that direction |
| `Super+PageUp`, `Super+PageDown` | move the pane up or down |
| `Super+Home`, `Super+End` | move the pane left or right |
| `Menu` | session menu |
| `Super` held alone | applications menu (needs keyd, see below) |

Every other `Super+key` is the prefix followed by the key: `Super+c` is
`Ctrl+a c`, `Super+Shift+d` is `Ctrl+a D`. The terminal holds one binding
per key of the prefix table of tmux. After adding prefix bindings in the
user file, regenerate them from inside the session, in a copy of the
packaged foot.ini, then log in again:

```bash
cp /usr/share/session-gpd/foot.ini ~/.config/session-gpd/foot.ini
/usr/lib/session-gpd/foot-super-keys.sh
```

### Command prompt

`Ctrl+a :` opens a command prompt in the status line. While typing, the
first word is checked against the commands of tmux and their aliases, and
the end of the first matching command is suggested. `Tab` completes the
first word, and again goes through the other matches. `Up` and `Down` walk
through the commands run before (kept in
`~/.local/state/tmux/prompt-history`, the last 500). `Ctrl+w` erases a
word, `Ctrl+u` the line. `Enter` runs the command, `Esc`, `Ctrl+c` or
`Ctrl+g` leave the prompt.

### Key help

`Ctrl+a /` then a key shows in the status line what that key does after
the prefix, for a few seconds: its description, or its command when it has
none. `Esc` leaves the help. A key that is not bound after the prefix says
so, as it does when pressed after the prefix.

### Status line

The status line shows the windows, then on the right the address of this
machine when the terminal is connected to it over SSH, the date, the
time, the volume, the battery and the host name.
The volume is the one of the `Master` control, read with `amixer`; on the
GPD Pocket sound card it is the one of the `DAC1` control, read with `mixer`
when it is installed. It is absent without a mixer program.
The battery shows its level, whether the charger is plugged in, and an
alert below 20 %; it is absent on a machine without a battery.

## Menus

The `Menu` key opens the session menu:

- **Network** opens the Wi-Fi and VPN menus;
- **Bluetooth** and **Mixer** open `bluetooth` (bluetooth-gpd) and `mixer`
  (mixer-gpd) in a popup;
- **SSH** lists the SSH connections left open by Remote SSH: choosing one
  comes back to it;
- **Logout** closes the terminal, which ends the session and logs out; the
  tmux sessions keep running;
- **Shut down** powers the machine off, after a confirmation.

An item whose program is not installed is disabled.

**Wi-Fi** lists the networks in range, best signal first, through iwd:
choosing the connected one disconnects from it, choosing a network already
used connects to it. A network never used is listed but cannot be chosen:
give its passphrase once with `iwctl`. The user must be allowed to talk to
iwd (group `wheel` or `netdev`).

**VPN** lists the OpenVPN clients, one per
`/etc/openvpn/client/<name>.conf`, and starts or stops the unit
`openvpn-client@<name>` of the chosen one. The user must be able to list
that directory (an ACL for instance) and to start the units (polkit).

A long press on `Super` opens the applications menu:

- **Editor** opens a new window running `editor` when such a command
  exists, else `$VISUAL`, else `$EDITOR`;
- **Remote** offers **Remote SSH** and **Remote VNC**.

**Remote SSH** lists the hosts of `~/.ssh/config` with the user and the
address ssh resolves for them. Choosing one runs ssh in place of the
session, in a tmux server dedicated to the SSH connections (`tmux -L ssh`,
one session per host): when ssh ends, or when that session is detached,
the session comes back, and the connection stays open in the background.
`~/.config/session-gpd/ssh.conf`, when it exists, is the configuration of
that server.
**Other host...** asks an address and a user in a form; its **Permanent**
checkbox adds the host to `~/.ssh/config`. In a form, `Tab`, `Down` and
`Up` move between the fields and the buttons, `Space` toggles a checkbox,
`Enter` goes to the next field or presses the button, `Esc` cancels.

**Remote VNC** starts the `remote-i3` viewer on a machine saved in
`~/.config/remote-vnc/<name>.conf` (`REMOTE`, `REMOTE_PORT`,
`REMOTE_DISPLAY`), or on another one through a form whose **Permanent**
checkbox saves it there. The SSH access to the machine is checked first,
then the viewer runs in the background as the user unit `remote-i3`; while
it runs, the menu offers to stop it.

## tmux-ssh

```bash
tmux-ssh [ssh options] host [command]
```

Inside tmux, `tmux-ssh` runs ssh in place of the tmux client instead of
inside a pane, so that a tmux running on the remote host is not nested in
the local one; when ssh ends, the local session is attached again. Outside
tmux it is plain ssh. The remote side gets `TERM=xterm-256color`, or the
value of `TMUX_SSH_TERM`.

## keyd

The applications menu opens on a long press on `Super`, which needs
[keyd](https://github.com/rvaiya/keyd): held alone for half a second,
`Super` sends F13, and it stays a modifier otherwise. Install the example
as the keyd configuration, or merge it into yours:

```bash
sudo install -Dm644 /usr/share/session-gpd/examples/keyd.conf /etc/keyd/default.conf
sudo systemctl enable --now keyd
```

## Tests

```bash
make test
```

The tests install the files in a staging tree under `build/` and run them
there, with stub programs in place of cage and of the system tools and a
private tmux server: they need no display, no sound card, no battery and no
network, and leave the home directory and the running tmux server alone.

## Code quality

```bash
make format-check   # shell syntax and whitespace
make lint           # shellcheck
```

`make format-check` only needs a shell; `make lint` needs
[shellcheck](https://www.shellcheck.net/).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
