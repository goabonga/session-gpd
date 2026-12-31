# session-gpd

A kiosk terminal session for a small Linux machine: cage runs foot, which runs tmux.

## Requirements

- [cage](https://github.com/cage-kiosk/cage) and
  [foot](https://codeberg.org/dnkl/foot) at run time, and a POSIX shell;
- `make` to install; `make test` needs nothing more than a shell and the
  usual text tools.

## Installation

```bash
make PREFIX=/usr
sudo make install PREFIX=/usr
```

`make` copies the files to install into `build/`. `make install` honours
`DESTDIR` and installs, under `$(PREFIX)` (default `/usr/local`):

- `bin/session-gpd`, the launcher;
- `share/man/man1/session-gpd.1`, the manual page.

`make help` lists the targets and the options.

## Starting the session

```bash
session-gpd
session-gpd --help
session-gpd --version
```

`session-gpd` starts the cage compositor, which shows one program full
screen: the foot terminal. It returns when the terminal is closed, with the
status of cage. Switching to another virtual terminal with Ctrl+Alt+Fn stays
possible. What cage and foot print goes to `~/.cache/session-gpd.log`.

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

## Tests

```bash
make test
```

The tests install the files in a staging tree under `build/` and run them
there with stub programs in place of cage and foot: they need no display
and leave the home directory alone.

## Code quality

```bash
make format-check   # shell syntax and whitespace
make lint           # shellcheck
```

`make format-check` only needs a shell; `make lint` needs
[shellcheck](https://www.shellcheck.net/).
