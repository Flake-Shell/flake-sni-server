# Flake SNI Server

## 介绍
这是Flake SNI Server，基于Plasma workspace v6.3.4，Commit ID`c46ef35d7976e3d70eca56e506469cd132493a14`。本程序提供`StatusNotifierWatcher` 支持以让托盘图标工作。



## 一些笔记

请注意本程序仅支持Wayland会话，原Plasma Workspace的代码已被修改，移除了对`KDED`的依赖。



## 编译

### 使用 Bazel

```bash
# 构建
$ bazel build --config=release //:flake-sni-server

# 安装（默认 prefix 为 /usr/local）
$ bazel run --config=release //:install -- --prefix=/usr --destdir=/path/to/stage
```

### 生成 DEB 包

```bash
# 生成DEB包
$ chmod a+x ./build-deb
$ ./build-deb -d

# 备份好DEB包后执行清理
$ ./build-deb -c
```





### 生成 FreeBSD 安装包

在 FreeBSD 15（amd64）上，从 `latest` 软件包仓库安装构建依赖，再在项目源码目录下打包。

```sh
# 以 root 身份安装构建依赖
pkg install bazel9 bash pkgconf qt6-base kf6-kcoreaddons kf6-kcrash kf6-kdbusaddons kf6-kstatusnotifieritem

# 在 dist/ 下生成 .pkg
./build-freebsd

# 以 root 身份安装生成的包
pkg install ./dist/flake-sni-server-*-freebsd15-$(uname -m).pkg
```

运行 `./update-pkgver` 可将本地 Arch 和 FreeBSD 打包版本同步到 `debian/changelog` 中的版本。FreeBSD 使用整数修订号，例如 `1.0.0_4`。

## 原版README

原版README可以在[这里](./README.original.md)找到。



## 许可证

Copyright (C) 2026 CharOfString

This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with this program. If not, see <https://www.gnu.org/licenses/>.
