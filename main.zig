const std = @import("std");
const x11lib = @import("x11lib");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const display = try x11lib.Display.init(null);
    defer display.deinit();

    std.debug.print("Display name = {s}\n", .{display.getName()});
    std.debug.print("Has shm extension = {}\n", .{display.hasShmExtension()});
    const window = try display.createWindow("X11 2 demo", 0, 0, 1024, 768);

    const ctx = try x11lib.Context.init(window);

    var data: [640 * 480 * 4]u8 = undefined;
    @memset(&data, 255);
    const image = try window.createImage(x11lib.c.ZPixmap, 0, &data, 640, 480, 4 * 8, 640 * 4);
    defer image.deinit() catch {};

    window.selectInput(x11lib.c.KeyPressMask);

    try window.show();

    var profiler = x11lib.Profiler.init("Frame");
    loop: while (true) {
        const fps = x11lib.FPS.init(io, 20);
        defer fps.deinit(io);
        while (display.hasPendingEvents()) {
            std.debug.print("Pending events {}!\n", .{display.nbPendingEvents()});
            var event = display.nextEvent();
            switch (event.type) {
                x11lib.c.KeyPress => if (x11lib.key(&event.xkey, 0) == 'q') {
                    break :loop;
                },
                x11lib.c.ClientMessage => if (event.xclient.data.l[0] == display.wm_delete_window) {
                    break :loop;
                },
                else => {},
            }
        }
        {
            var prof = profiler.start(io);
            defer prof.deinit(io, true);
            try ctx.drawImage(window.ptr, image, 0, 0, 100, 100, 640, 480);
        }
    }
}
