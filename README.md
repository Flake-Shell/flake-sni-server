# Flake SNI Server

## Introduction

This is Flake SNI Server, its source code is adapted from Plasma workspace v6.3.4, commit id `c46ef35d7976e3d70eca56e506469cd132493a14`. This software provides `StatusNotifierWatcher` support that provide the tray icons.



## Note

Please note that this shim only supports Wayland. Original code has been modified so the this package is no longer depending on `KDED`.



## Compiling

### Bazel

```bash
# Build
$ bazel build --config=release //:flake-sni-server

# Install (default prefix: /usr/local)
$ bazel run --config=release //:install -- --prefix=/usr --destdir=/path/to/stage
```

### Debian Package

```bash
# Generate package
$ chmod a+x ./build-deb
$ ./build-deb -d

# Cleanup when you copied away the artifacts
$ ./build-deb -c
```





### FreeBSD Package

On FreeBSD 15 (amd64), install the build dependencies from the `latest` package repository and build from the repository checkout.

```sh
# As root
pkg install bazel9 bash pkgconf qt6-base kf6-kcoreaddons kf6-kcrash kf6-kdbusaddons kf6-kstatusnotifieritem

# Build the .pkg in dist/
./build-freebsd

# Install the generated package as root
pkg install ./dist/flake-sni-server-*-freebsd15-$(uname -m).pkg
```

Run `./update-pkgver` to sync the local Arch and FreeBSD package versions with `debian/changelog`. The FreeBSD package uses an integer revision, for example `1.0.0_4`.

## Original README

Original README could be found [here](./README.original.md).



## Copying

Copyright (C) 2026 CharOfString

This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with this program. If not, see <https://www.gnu.org/licenses/>.
