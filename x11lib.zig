//! # X11 for zig
//!
//! Human friendly interface to X11 in zig.
//!
//! The high level structures are `Device`, `Capture`, `Frame` and `Controls`.

const std = @import("std");
const x11 = @import("cx11");

pub const c = x11;

fn errorCheck(value: c_int) !void {
    if (value == 0) {
        return error.X11;
    }
}

pub const Display = struct {
    ptr: *x11.Display,
    address: ?[]const u8 = null,
    wm_delete_window: x11.Atom,

    pub fn init(address: ?[]const u8) !Display {
        if (x11.XOpenDisplay(if (address) |a| a.ptr else null)) |ptr| {
            return .{ .ptr = ptr, .address = address, .wm_delete_window = x11.XInternAtom(ptr, "WM_DELETE_WINDOW", 0) };
        }

        return error.CannotCreateDisplay;
    }

    pub fn deinit(self: Display) void {
        _ = x11.XCloseDisplay(self.ptr);
    }

    pub fn xRootWindow(self: Display) x11.Window {
        return x11.XDefaultRootWindow(self.ptr);
    }

    pub fn xCreateWindow(self: Display, x: i32, y: i32, w: u32, h: u32) !x11.Window {
        const window = x11.XCreateSimpleWindow(self.ptr, self.xRootWindow(), x, y, w, h, 1, 0, 0);
        return if (window != 0) window else error.CannotCreateWindow;
    }

    pub fn createWindow(self: Display, name: ?[]const u8, x: i32, y: i32, w: u32, h: u32) !Window {
        return Window.init(self, name, x, y, w, h);
    }

    pub fn hasShmExtension(self: Display) bool {
        return x11.XShmQueryExtension(self.ptr) != 0;
    }

    pub fn nbPendingEvents(self: Display) i32 {
        return x11.XPending(self.ptr);
    }

    pub fn hasPendingEvents(self: Display) bool {
        return self.nbPendingEvents() > 0;
    }

    pub fn nextEvent(self: Display) x11.XEvent {
        var event = x11.XEvent{ .type = -1 };
        _ = x11.XNextEvent(self.ptr, &event);
        return event;
    }

    pub fn getName(self: Display) []const u8 {
        const r = x11.XDisplayName(if (self.address) |a| a.ptr else null);
        return std.mem.span(r);
    }
};

pub const Window = struct {
    ptr: x11.Window,
    display: Display,

    pub fn init(display: Display, name: ?[]const u8, x: i32, y: i32, w: u32, h: u32) !Window {
        const xWindow = try display.xCreateWindow(x, y, w, h);

        // set window title
        if (name) |n| {
            _ = x11.XStoreName(display.ptr, xWindow, n.ptr);
        }

        // delete window
        var delete_window = display.wm_delete_window;
        _ = x11.XSetWMProtocols(display.ptr, xWindow, &delete_window, 1);

        return .{ .ptr = xWindow, .display = display };
    }

    pub fn deinit(self: Window) !void {
        try errorCheck(x11.XDestroyWindow(self.display.ptr, self.ptr));
    }

    pub fn show(self: Window) !void {
        try errorCheck(x11.XMapWindow(self.display.ptr, self.ptr));
    }

    pub fn hide(self: Window) !void {
        try errorCheck(x11.XUnmapWindow(self.display.ptr, self.ptr));
    }

    pub fn clear(self: Window) !void {
        try errorCheck(x11.XClearWindow(self.display.ptr, self.ptr));
    }

    pub fn selectInput(self: Window, flag: c_long) void {
        _ = x11.XSelectInput(self.display.ptr, self.ptr, flag);
    }

    pub fn getAttributes(self: Window) !x11.XWindowAttributes {
        var wa = x11.XWindowAttributes{};
        try errorCheck(x11.XGetWindowAttributes(self.display.ptr, self.ptr, &wa));
        return wa;
    }

    pub fn createPixmap(self: Window, w: u32, h: u32, depth: u32) Pixmap {
        return .init(self, w, h, depth);
    }

    pub fn createImage(self: Window, format: i32, offset: i32, data: [*c]u8, w: u32, h: u32, bitmap_pad: i32, bytes_per_line: i32) !Image {
        const attr = try self.getAttributes();
        const ptr = x11.XCreateImage(self.display.ptr, attr.visual, @intCast(attr.depth), format, offset, data, w, h, bitmap_pad, bytes_per_line);
        if (ptr) |img| {
            return .{ .window = self, .ptr = img };
        }
        return error.CreateImageError;
    }
};

pub const Pixmap = struct {
    context: Context,
    ptr: x11.Pixmap,

    pub fn init(context: Context, w: u32, h: u32, depth: u32) Pixmap {
        const wnd = context.window;
        const ptr = x11.XCreatePixmap(wnd.display.ptr, wnd.ptr, w, h, depth);
        return .{ .context = context, .ptr = ptr };
    }

    pub fn deinit(self: Pixmap) !void {
        try errorCheck(x11.XFreePixmap(self.context.window.display.ptr, self.ptr));
    }

    pub fn copyArea(self: Pixmap, dest: x11.Drawable, src_x: i32, src_y: i32, w: u32, h: u32, dest_x: i32, dest_y: i32) !void {
        try self.context.copyArea(self.ptr, dest, src_x, src_y, w, h, dest_x, dest_y);
    }

    pub fn rect(self: Pixmap, x: i32, y: i32, w: u32, h: u32) !void {
        try self.context.rect(self.ptr, x, y, w, h);
    }
};

pub const Image = struct {
    window: Window,
    ptr: *x11.XImage,

    pub fn deinit(_: Image) !void {
        //try errorCheck(x11.XDestroyWindow(self.ptr));
    }
};

pub const Context = struct {
    ptr: x11.GC,
    window: Window,

    pub fn init(window: Window) !Context {
        if (x11.XCreateGC(window.display.ptr, window.ptr, 0, null)) |gc| {
            return .{ .ptr = gc, .window = window };
        } else {
            return error.CannotCreateContext;
        }
    }

    pub fn copyArea(self: Context, src: x11.Drawable, dest: x11.Drawable, src_x: i32, src_y: i32, w: u32, h: u32, dest_x: i32, dest_y: i32) !void {
        try errorCheck(x11.XCopyArea(self.window.display.ptr, src, dest, self.ptr, src_x, src_y, w, h, dest_x, dest_y));
    }

    pub fn setForeground(self: Context, fg: u32) !void {
        try errorCheck(x11.XSetForeground(self.window.display.ptr, self.ptr, fg));
    }

    pub fn rect(self: Context, canvas: x11.Drawable, x: i32, y: i32, w: u32, h: u32) !void {
        try errorCheck(x11.XDrawRectangle(self.window.display.ptr, canvas, self.ptr, x, y, w, h));
    }

    pub fn fillRect(self: Context, canvas: x11.Drawable, x: i32, y: i32, w: u32, h: u32) !void {
        try errorCheck(x11.XFillRectangle(self.window.display.ptr, canvas, self.ptr, x, y, w, h));
    }

    pub fn drawImage(self: Context, canvas: x11.Drawable, image: Image, src_x: i32, src_y: i32, dest_x: i32, dest_y: i32, w: u32, h: u32) !void {
        _ = x11.XPutImage(self.window.display.ptr, canvas, self.ptr, image.ptr, src_x, src_y, dest_x, dest_y, w, h);
    }
};

pub fn key(event: *x11.XKeyEvent, index: i32) x11.KeySym {
    return x11.XLookupKeysym(event, index);
}

pub fn errorHandler(_: ?*x11.Display, event: [*c]x11.XErrorEvent) callconv(.c) i32 {
    std.debug.print("ERROR: {*}\n", .{event});
    return 0;
}

pub const Profiler = struct {
    name: []const u8,
    calls: i64 = 0,
    cum: i96 = 0,
    max: i96 = 0,
    last: i96 = 0,

    pub const Trigger = struct {
        profiler: *Profiler,
        start: std.Io.Timestamp,

        pub fn init(io: std.Io, profiler: *Profiler) Trigger {
            return .{ .profiler = profiler, .start = std.Io.Clock.now(.real, io) };
        }

        pub fn deinit(self: Trigger, io: std.Io, stats: bool) void {
            const dt = self.start.untilNow(io, .real);
            self.profiler.calls += 1;
            self.profiler.cum += dt.nanoseconds;
            self.profiler.last = dt.nanoseconds;
            self.profiler.max = @max(self.profiler.max, dt.nanoseconds);
            if (stats) {
                self.profiler.dump();
            }
        }
    };

    pub fn init(name: []const u8) Profiler {
        return .{ .name = name };
    }

    pub fn start(self: *Profiler, io: std.Io) Trigger {
        return Trigger.init(io, self);
    }

    pub fn dump(self: Profiler) void {
        const ms: f64 = @as(f64, @floatFromInt(self.cum)) * 1e-6;
        const avg: f64 = ms / @as(f64, @floatFromInt(self.calls));
        const max: f64 = @as(f64, @floatFromInt(self.max)) * 1e-6;
        std.debug.print("                            Profile {s}: calls={:>6} avg={:6.3}ms max={:6.3}ms\r", .{ self.name, self.calls, avg, max });
    }
};

pub const FPS = struct {
    period_ns: i96,
    start: std.Io.Timestamp,

    pub fn init(io: std.Io, fps: f64) FPS {
        return .{ .start = std.Io.Clock.now(.real, io), .period_ns = @intFromFloat(1e9 / fps) };
    }

    pub fn deinit(self: FPS, io: std.Io) void {
        var dt = self.start.untilNow(io, .real);
        const remaining = std.Io.Duration{ .nanoseconds = self.period_ns - dt.toNanoseconds() };
        if (remaining.nanoseconds > 0) {
            std.Io.sleep(io, remaining, .real) catch |err| {
                std.log.err("Failed to sleep: {}\n", .{err});
            };
        } else {
            std.log.info("overrun!", .{});
        }
    }
};
