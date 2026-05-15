const std = @import("std");

const v4l2 = @import("v4l2");
const x11lib = @import("x11lib");

const width = 640;
const height = 480;

pub fn main() !void {
    const dev = try v4l2.Device.fromId(10);
    defer dev.deinit();

    const capture = v4l2.Capture.init(dev);
    try capture.setFormat(width, height, .grey);
    try capture.setFPS(10);

    const display = try x11lib.Display.init(null);
    defer display.deinit();

    const window = try display.createWindow("X11 V4L2 demo", 0, 0, width, height);
    defer window.deinit() catch {
        std.log.err("Failed to destroy window", .{});
    };

    try window.show();
}