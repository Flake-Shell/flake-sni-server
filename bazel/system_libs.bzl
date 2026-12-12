"""Finds the system Qt 6 and KF6 libraries, tools, and D-Bus XML interfaces.

The `system_libs` repository rule queries pkg-config (and well-known system
include/data paths for KF6 packages that ship no .pc file), then generates one
cc_library per dependency. Include directories are symlinked into the
repository so Bazel's header checks accept them, Qt code generators (moc,
qdbusxml2cpp) are exposed under `bin/`, and KF6 D-Bus interface XML files are
exposed under `dbus_interfaces/`.

Point PKG_CONFIG_PATH at another prefix to build against a non-system Qt/KF6.
"""

# pkg-config modules, by target name.
_PKG_CONFIG = {
    "qt_core": ["Qt6Core"],
    "qt_dbus": ["Qt6DBus"],
}

# KF6 libraries: target name -> (header subdir under KF6/, link library, optional pkg-config name).
_KF6_LIBS = {
    "kf6_coreaddons": ("KCoreAddons", "-lKF6CoreAddons", "KF6CoreAddons"),
    "kf6_crash": ("KCrash", "-lKF6Crash", None),
    "kf6_dbusaddons": ("KDBusAddons", "-lKF6DBusAddons", None),
}

# Qt tools: file name under bin/ -> candidate executable names.
_QT_TOOLS = {
    "moc": ["moc", "moc-qt6", "moc6"],
    "qdbusxml2cpp": ["qdbusxml2cpp", "qdbusxml2cpp-qt6", "qdbusxml2cpp6"],
}

# D-Bus interface XML files provided by KF6 StatusNotifierItem.
_DBUS_INTERFACES = [
    "kf6_org.kde.StatusNotifierWatcher.xml",
    "kf6_org.kde.StatusNotifierItem.xml",
]

# The compiler searches these anyway, so they are neither symlinked nor added.
_BUILTIN_INCLUDE_DIRS = ["/usr/include", "/usr/local/include"]

_CC_LIBRARY = """
cc_library(
    name = "{name}",
    hdrs = {hdrs},
    includes = {includes},
    defines = {defines},
    linkopts = {linkopts},
    deps = {deps},
)
"""

def _execute(rctx, args):
    result = rctx.execute(args)
    if result.return_code != 0:
        return None
    return result.stdout.strip()

def _pkg_config(rctx, args):
    pkg_config = rctx.which("pkg-config") or rctx.which("pkgconf")
    if pkg_config == None:
        fail("pkg-config was not found on PATH. Install pkg-config (or pkgconf).")
    return _execute(rctx, [pkg_config] + args)

def _include_dir(rctx, path, state):
    """Symlinks @path into the repository; returns the repository path."""
    path = path.rstrip("/")
    if path in state["dirs"]:
        return state["dirs"][path]
    local = "include/" + path.lstrip("/").replace("/", "_")
    rctx.symlink(path, local)
    state["dirs"][path] = local
    return local

def _library(rctx, name, cflags, libs, state, deps = []):
    includes = []
    defines = []
    for flag in cflags:
        if flag.startswith("-I"):
            path = flag[2:]
            if path.rstrip("/") in _BUILTIN_INCLUDE_DIRS:
                continue
            if not rctx.path(path).exists:
                continue
            local = _include_dir(rctx, path, state)
            if local not in includes:
                includes.append(local)
        elif flag.startswith("-D"):
            defines.append(flag[2:])
    linkopts = [flag for flag in libs if flag.startswith(("-l", "-L", "-pthread", "-Wl,"))]
    return _CC_LIBRARY.format(
        name = name,
        hdrs = "glob({}, allow_empty = True)".format(repr([d + "/**" for d in includes])),
        includes = repr(includes),
        defines = repr(defines),
        linkopts = repr(linkopts),
        deps = repr(deps),
    )

def _pkg_config_library(rctx, name, modules, state):
    cflags = _pkg_config(rctx, ["--cflags"] + modules)
    libs = _pkg_config(rctx, ["--libs"] + modules)
    if cflags == None or libs == None:
        fail(
            "{} not found by pkg-config ({}). Install its development package or set PKG_CONFIG_PATH.".format(
                name,
                " ".join(modules),
            ),
        )
    return _library(rctx, name, cflags.split(" "), libs.split(" "), state)

def _include_roots(rctx):
    roots = list(_BUILTIN_INCLUDE_DIRS)
    cc = rctx.which("cc") or rctx.which("gcc") or rctx.which("clang")
    if cc != None:
        multiarch = _execute(rctx, [cc, "-print-multiarch"])
        if multiarch:
            roots.append("/usr/include/" + multiarch)
    qt_prefix = _pkg_config(rctx, ["--variable=prefix", "Qt6Core"])
    if qt_prefix:
        prefix_inc = qt_prefix.rstrip("/") + "/include"
        if prefix_inc not in roots:
            roots.append(prefix_inc)
    return roots

def _find_header_dir(rctx, roots, relative):
    for root in roots:
        if rctx.path(root + "/" + relative).exists:
            return root + "/" + relative
    return None

def _kf6_library(rctx, name, module, linkopt, pc_name, roots, state):
    if pc_name:
        cflags = _pkg_config(rctx, ["--cflags", pc_name])
        libs = _pkg_config(rctx, ["--libs", pc_name])
        if cflags != None and libs != None:
            return _library(rctx, name, cflags.split(" "), libs.split(" "), state)

    path = _find_header_dir(rctx, roots, "KF6/" + module)
    if path == None:
        fail(
            "KF6 {} headers were not found (looked for KF6/{} in {}). ".format(module, module, roots) +
            "Install the KF6 {} development package.".format(module),
        )
    return _library(rctx, name, ["-I" + path], [linkopt], state)

def _find_tool(rctx, names, dirs):
    for directory in dirs:
        if not directory:
            continue
        for tool in names:
            path = rctx.path(directory + "/" + tool)
            if path.exists:
                return path
    for tool in names:
        path = rctx.which(tool)
        if path != None:
            return path
    return None

def _find_dbus_interface(rctx, filename, data_dirs):
    for directory in data_dirs:
        if not directory:
            continue
        path = rctx.path(directory.rstrip("/") + "/dbus-1/interfaces/" + filename)
        if path.exists:
            return path
    return None

def _system_libs_impl(rctx):
    state = {"dirs": {}}
    build = ['package(default_visibility = ["//visibility:public"])', ""]

    for name, modules in _PKG_CONFIG.items():
        build.append(_pkg_config_library(rctx, name, modules, state))

    roots = _include_roots(rctx)
    for name, (module, linkopt, pc_name) in _KF6_LIBS.items():
        build.append(_kf6_library(rctx, name, module, linkopt, pc_name, roots, state))

    qt_version = _pkg_config(rctx, ["--modversion", "Qt6Core"])

    # Qt code generators.
    tool_dirs = [
        _pkg_config(rctx, ["--variable=libexecdir", "Qt6Core"]),
        _pkg_config(rctx, ["--variable=bindir", "Qt6Core"]),
    ]
    qt_libdir = _pkg_config(rctx, ["--variable=libdir", "Qt6Core"])
    qt_prefix = _pkg_config(rctx, ["--variable=prefix", "Qt6Core"])
    for base in [qt_libdir, qt_prefix + "/lib" if qt_prefix else None]:
        if base:
            tool_dirs += [base + "/qt6/libexec", base + "/qt6/bin", base + "/qt6"]
    for tool, names in _QT_TOOLS.items():
        path = _find_tool(rctx, names, tool_dirs)
        if path == None:
            fail("Qt tool {} was not found in {} or on PATH.".format(tool, tool_dirs))
        rctx.symlink(path, "bin/" + tool)
    build.append('exports_files(glob(["bin/*"]))')

    # KF6 StatusNotifierItem D-Bus interface XMLs.
    data_dirs = []
    xdg_data_dirs = rctx.os.environ.get("XDG_DATA_DIRS", "")
    if xdg_data_dirs:
        data_dirs.extend(xdg_data_dirs.split(":"))
    if qt_prefix:
        data_dirs.append(qt_prefix.rstrip("/") + "/share")
    data_dirs.extend(["/usr/share", "/usr/local/share"])

    for xml in _DBUS_INTERFACES:
        path = _find_dbus_interface(rctx, xml, data_dirs)
        if path == None:
            fail(
                "D-Bus interface XML {} was not found under {}/dbus-1/interfaces. ".format(xml, data_dirs) +
                "Install kstatusnotifieritem / libkf6statusnotifieritem-dev.",
            )
        rctx.symlink(path, "dbus_interfaces/" + xml)
    build.append('exports_files(glob(["dbus_interfaces/*.xml"]))')

    # Flags for moc, so that it sees the macros and headers the compiler sees.
    moc_flags = []
    for flag in _pkg_config(rctx, ["--cflags"] + _PKG_CONFIG["qt_core"] + _PKG_CONFIG["qt_dbus"]).split(" "):
        if flag.startswith(("-I", "-D")) and flag not in moc_flags:
            moc_flags.append(flag)
    rctx.file("defs.bzl", "\n".join([
        '"""Generated by //bazel:system_libs.bzl."""',
        "",
        "QT_VERSION = {}".format(repr(qt_version)),
        "MOC_FLAGS = {}".format(repr(moc_flags)),
        "",
    ]))

    build.insert(0, 'load("@rules_cc//cc:cc_library.bzl", "cc_library")\n')
    rctx.file("BUILD.bazel", "\n".join(build))

system_libs = repository_rule(
    implementation = _system_libs_impl,
    local = True,
    configure = True,
    environ = [
        "PATH",
        "PKG_CONFIG",
        "PKG_CONFIG_PATH",
        "PKG_CONFIG_LIBDIR",
        "PKG_CONFIG_SYSROOT_DIR",
        "XDG_DATA_DIRS",
    ],
    doc = "Wraps system Qt 6, KF6, Qt code generators, and KStatusNotifierItem D-Bus XMLs.",
)
