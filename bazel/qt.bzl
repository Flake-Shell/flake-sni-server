"""Qt code generation for Bazel: moc, qdbusxml2cpp adaptor and interface."""

load("@system_libs//:defs.bzl", "MOC_FLAGS")

_MOC = "@system_libs//:bin/moc"
_QDBUSXML2CPP = "@system_libs//:bin/qdbusxml2cpp"
_MOC_PREDEFS = Label("//bazel:moc_predefs.h")

def _dirname(path):
    return path.rpartition("/")[0]

def _stem(path):
    return path.rpartition("/")[2].rpartition(".")[0]

def _join(directory, name):
    return directory + "/" + name if directory else name

def _rule_name(path):
    return path.replace("/", "_").replace(".", "_").replace("-", "_")

def qt_moc(name, hdrs, out_dir = None, defines = []):
    """Runs moc on each header and returns the generated files.

    For a header dir/foo.h the output is dir/moc_foo.cpp, or out_dir/moc_foo.cpp
    when out_dir is given.

    Args:
      name: prefix for the generated rule names.
      hdrs: headers to run moc on, as paths relative to the package.
      out_dir: directory, relative to the package, for every output.
      defines: extra preprocessor defines (without -D) passed to moc.

    Returns:
      The output paths, relative to the package.
    """
    package = native.package_name()
    extra_defines = ["-D" + d for d in defines]
    outs = []
    for hdr in hdrs:
        out = _join(out_dir if out_dir != None else _dirname(hdr), "moc_" + _stem(hdr) + ".cpp")
        native.genrule(
            name = name + "_moc_" + _rule_name(hdr),
            srcs = [hdr, _MOC_PREDEFS],
            outs = [out],
            tools = [_MOC],
            cmd = " ".join([
                "$(execpath {})".format(_MOC),
                "--include $(execpath {})".format(_MOC_PREDEFS),
                " ".join(["'{}'".format(flag) for flag in MOC_FLAGS + extra_defines]),
                "-f" + _join(package, hdr),
                "-nn",
                "-o $@",
                "$(execpath {})".format(hdr),
            ]),
        )
        outs.append(out)
    return outs

def qt_dbus_adaptor(name, xml, parent_header, parent_class, basename, out_dir = ""):
    """Generates a D-Bus adaptor the way qt_add_dbus_adaptor does.

    Args:
      name: name of the generating rule.
      xml: the D-Bus interface description.
      parent_header: header of parent_class, as the adaptor should include it.
      parent_class: the class the adaptor forwards to.
      basename: base name of the generated .h and .cpp files.
      out_dir: directory, relative to the package, for the outputs.

    Returns:
      A struct with the generated header and source paths.
    """
    header = _join(out_dir, basename + ".h")
    source = _join(out_dir, basename + ".cpp")
    native.genrule(
        name = name,
        srcs = [xml],
        outs = [header, source],
        tools = [_QDBUSXML2CPP],
        cmd = " && ".join([
            "root=$$PWD",
            "cd $(RULEDIR)/{}".format(out_dir or "."),
            " ".join([
                "$$root/$(execpath {})".format(_QDBUSXML2CPP),
                "-m",
                "-a " + basename,
                "-i " + parent_header,
                "-l " + parent_class,
                "$$root/$(execpath {})".format(xml),
            ]),
        ]),
    )
    return struct(header = header, source = source)

def qt_dbus_interface(name, xml, basename, classname = "", include = "", no_namespace = False, out_dir = ""):
    """Generates a D-Bus interface proxy the way qt_add_dbus_interface does.

    Args:
      name: name of the generating rule.
      xml: the D-Bus interface description.
      basename: base name of the generated .h and .cpp files.
      classname: optional explicit C++ class name (-c).
      include: optional header to #include in the generated header (-i).
      no_namespace: if True, passes -N to omit the D-Bus namespace wrapper.
      out_dir: directory, relative to the package, for the outputs.

    Returns:
      A struct with the generated header and source paths.
    """
    header = _join(out_dir, basename + ".h")
    source = _join(out_dir, basename + ".cpp")
    args = [
        "$$root/$(execpath {})".format(_QDBUSXML2CPP),
        "-m",
    ]
    if no_namespace:
        args.append("-N")
    if classname:
        args.append("-c " + classname)
    if include:
        args.append("-i " + include)
    args.extend([
        "-p " + basename,
        "$$root/$(execpath {})".format(xml),
    ])
    native.genrule(
        name = name,
        srcs = [xml],
        outs = [header, source],
        tools = [_QDBUSXML2CPP],
        cmd = " && ".join([
            "root=$$PWD",
            "cd $(RULEDIR)/{}".format(out_dir or "."),
            " ".join(args),
        ]),
    )
    return struct(header = header, source = source)
