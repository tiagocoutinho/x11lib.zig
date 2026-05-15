const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const cx11lib = b.addTranslateC(.{
        .root_source_file = b.path("x11lib.c"),
        .target = target,
        .optimize = optimize,
    });
    cx11lib.linkSystemLibrary("X11", .{});
    cx11lib.linkSystemLibrary("Xrandr", .{});
    cx11lib.linkSystemLibrary("Xext", .{});

    const x11_module = b.addModule("x11lib", .{
        .root_source_file = b.path("x11lib.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{
                .name = "cx11",
                .module = cx11lib.createModule(),
            },
        },
    });
    x11_module.linkSystemLibrary("X11", .{});
    x11_module.linkSystemLibrary("Xrandr", .{});
    x11_module.linkSystemLibrary("Xext", .{});

    const lib = b.addLibrary(.{
        .name = "x11lib",
        .root_module = x11_module,
        .linkage = .dynamic,
    });
    b.installArtifact(lib);

    const docs_step = b.step("docs", "Generate documentation");
    const install_docs = b.addInstallDirectory(.{
        .source_dir = lib.getEmittedDocs(),
        .install_dir = .prefix,
        .install_subdir = "docs",
    });
    docs_step.dependOn(&install_docs.step);

    const exe = b.addExecutable(.{
        .name = "x11lib-main",
        .root_module = b.createModule(.{
            .root_source_file = b.path("main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "x11lib", .module = x11_module },
            },
        }),
    });
    b.installArtifact(exe);
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}
