const std = @import("std");

const x11lib = @import("x11lib");

const width = 640;
const height = 480;

pub fn main(init: std.process.Init) !void {
    const display = try x11lib.Display.init(null);
    defer display.deinit();

    const window = try display.createWindow("X11 V4L2 demo", 0, 0, width, height);
    defer window.deinit() catch {
        std.log.err("Failed to destroy window", .{});
    };

    try window.show();
    try init.io.sleep(.fromSeconds(10), .real);
}