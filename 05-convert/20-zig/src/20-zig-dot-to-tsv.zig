/// src/20-zig-dot-to-tsv.zig
// Задание 20. Zig — Graphviz DOT → матрица смежности TSV.
// Адаптировано под Zig 0.15.2:
//   * std.ArrayList(T) теперь unmanaged (.empty + allocator в методах);
//   * вывод в консоль через std.debug.print (std.io.getStdOut удалён).

const std = @import("std");

// ---------------------------------------------------------------------------
// Токены
// ---------------------------------------------------------------------------
const Token = union(enum) {
    ident: []const u8,
    string_lit: []const u8,
    arrow_dir: void,
    arrow_undir: void,
    lbrace: void,
    rbrace: void,
    lbracket: void,
    rbracket: void,
    semicolon: void,
    comma: void,
    equals: void,
    eof: void,
};

// ---------------------------------------------------------------------------
// Лексер DOT
// ---------------------------------------------------------------------------
const Lexer = struct {
    src: []const u8,
    pos: usize = 0,

    fn skipWs(self: *Lexer) void {
        while (self.pos < self.src.len) {
            const c = self.src[self.pos];
            if (c == ' ' or c == '\t' or c == '\r' or c == '\n') {
                self.pos += 1;
            } else if (c == '/' and self.pos + 1 < self.src.len and
                self.src[self.pos + 1] == '/')
            {
                while (self.pos < self.src.len and self.src[self.pos] != '\n')
                    self.pos += 1;
            } else if (c == '/' and self.pos + 1 < self.src.len and
                self.src[self.pos + 1] == '*')
            {
                self.pos += 2;
                while (self.pos + 1 < self.src.len) {
                    if (self.src[self.pos] == '*' and
                        self.src[self.pos + 1] == '/')
                    {
                        self.pos += 2;
                        break;
                    }
                    self.pos += 1;
                }
            } else if (c == '#') {
                while (self.pos < self.src.len and self.src[self.pos] != '\n')
                    self.pos += 1;
            } else break;
        }
    }

    fn next(self: *Lexer) Token {
        self.skipWs();
        if (self.pos >= self.src.len) return .eof;
        const c = self.src[self.pos];

        switch (c) {
            '{' => { self.pos += 1; return .lbrace; },
            '}' => { self.pos += 1; return .rbrace; },
            '[' => { self.pos += 1; return .lbracket; },
            ']' => { self.pos += 1; return .rbracket; },
            ';' => { self.pos += 1; return .semicolon; },
            ',' => { self.pos += 1; return .comma; },
            '=' => { self.pos += 1; return .equals; },
            '-' => {
                if (self.pos + 1 < self.src.len) {
                    if (self.src[self.pos + 1] == '>') {
                        self.pos += 2;
                        return .arrow_dir;
                    }
                    if (self.src[self.pos + 1] == '-') {
                        self.pos += 2;
                        return .arrow_undir;
                    }
                }
                self.pos += 1;
                return self.next();
            },
            '"' => {
                self.pos += 1;
                const start = self.pos;
                while (self.pos < self.src.len) {
                    const cc = self.src[self.pos];
                    if (cc == '\\' and self.pos + 1 < self.src.len) {
                        self.pos += 2;
                        continue;
                    }
                    if (cc == '"') break;
                    self.pos += 1;
                }
                const content = self.src[start..self.pos];
                if (self.pos < self.src.len) self.pos += 1;
                return .{ .string_lit = content };
            },
            else => {},
        }

        const start = self.pos;
        while (self.pos < self.src.len) {
            const cc = self.src[self.pos];
            if ((cc >= 'a' and cc <= 'z') or
                (cc >= 'A' and cc <= 'Z') or
                (cc >= '0' and cc <= '9') or cc == '_' or cc == '.')
            {
                self.pos += 1;
            } else break;
        }
        if (self.pos == start) {
            self.pos += 1;
            return self.next();
        }
        return .{ .ident = self.src[start..self.pos] };
    }
};

// ---------------------------------------------------------------------------
// Граф
// ---------------------------------------------------------------------------
const Graph = struct {
    allocator: std.mem.Allocator,
    nodes: std.ArrayList([]const u8),
    node_index: std.StringHashMap(usize),
    edges: std.ArrayList([2]usize),
    edge_count: usize = 0,
    is_directed: bool = true,

    fn init(alloc: std.mem.Allocator) Graph {
        return .{
            .allocator = alloc,
            .nodes = .empty,
            .node_index = std.StringHashMap(usize).init(alloc),
            .edges = .empty,
        };
    }

    fn deinit(self: *Graph) void {
        self.nodes.deinit(self.allocator);
        self.node_index.deinit();
        self.edges.deinit(self.allocator);
    }

    fn addNode(self: *Graph, name: []const u8) !usize {
        if (self.node_index.get(name)) |idx| return idx;
        const idx = self.nodes.items.len;
        try self.nodes.append(self.allocator, name);
        try self.node_index.put(name, idx);
        return idx;
    }

    fn addEdge(self: *Graph, from: usize, to: usize) !void {
        try self.edges.append(self.allocator, .{ from, to });
        if (!self.is_directed) {
            try self.edges.append(self.allocator, .{ to, from });
        }
        self.edge_count += 1;
    }
};

// ---------------------------------------------------------------------------
// Парсер
// ---------------------------------------------------------------------------
const Parser = struct {
    tokens: []const Token,
    idx: usize = 0,

    fn peek(self: *Parser) Token {
        if (self.idx >= self.tokens.len) return .eof;
        return self.tokens[self.idx];
    }

    fn advance(self: *Parser) Token {
        const t = self.peek();
        if (self.idx < self.tokens.len) self.idx += 1;
        return t;
    }
};

fn tokenize(alloc: std.mem.Allocator, src: []const u8) ![]Token {
    var list: std.ArrayList(Token) = .empty;
    errdefer list.deinit(alloc);
    var lex = Lexer{ .src = src };
    while (true) {
        const t = lex.next();
        try list.append(alloc, t);
        switch (t) {
            .eof => break,
            else => {},
        }
    }
    return list.toOwnedSlice(alloc);
}

fn parseDot(alloc: std.mem.Allocator, src: []const u8) !Graph {
    var g = Graph.init(alloc);
    errdefer g.deinit();

    const tokens = try tokenize(alloc, src);
    defer alloc.free(tokens);

    var p = Parser{ .tokens = tokens };

    var kw: []const u8 = undefined;
    switch (p.advance()) {
        .ident => |id| kw = id,
        else => return error.NotADotFile,
    }
    if (std.mem.eql(u8, kw, "strict")) {
        switch (p.advance()) {
            .ident => |id| kw = id,
            else => return error.NotADotFile,
        }
    }
    if (std.mem.eql(u8, kw, "digraph")) {
        g.is_directed = true;
    } else if (std.mem.eql(u8, kw, "graph")) {
        g.is_directed = false;
    } else {
        return error.NotADotFile;
    }

    switch (p.peek()) {
        .ident, .string_lit => _ = p.advance(),
        else => {},
    }

    switch (p.advance()) {
        .lbrace => {},
        else => return error.InvalidDot,
    }

    try parseBody(&g, &p);
    return g;
}

fn parseBody(g: *Graph, p: *Parser) !void {
    while (true) {
        const t = p.advance();
        switch (t) {
            .eof, .rbrace => return,
            .semicolon => continue,
            .ident => |id| try parseStatement(g, p, id),
            .string_lit => |s| try parseStatement(g, p, s),
            else => {},
        }
    }
}

fn parseStatement(g: *Graph, p: *Parser, first: []const u8) !void {
    var prev_idx = try g.addNode(first);

    while (true) {
        switch (p.peek()) {
            .arrow_dir, .arrow_undir => {
                _ = p.advance();
                const target = p.advance();
                const tidx = try nodeFromToken(g, target);
                try g.addEdge(prev_idx, tidx);
                prev_idx = tidx;
            },
            .lbracket => {
                _ = p.advance();
                skipAttributes(p);
            },
            .semicolon => {
                _ = p.advance();
                return;
            },
            .rbrace, .eof => return,
            .comma => {
                _ = p.advance();
            },
            else => return,
        }
    }
}

fn nodeFromToken(g: *Graph, t: Token) !usize {
    switch (t) {
        .ident => |id| return try g.addNode(id),
        .string_lit => |s| return try g.addNode(s),
        else => return error.InvalidDot,
    }
}

fn skipAttributes(p: *Parser) void {
    var depth: usize = 1;
    while (depth > 0) {
        switch (p.advance()) {
            .lbracket => depth += 1,
            .rbracket => depth -= 1,
            .eof => return,
            else => {},
        }
    }
}

// ---------------------------------------------------------------------------
// Вывод матрицы смежности в TSV
// ---------------------------------------------------------------------------
fn writeMatrix(
    g: *const Graph,
    out: *std.ArrayList(u8),
    alloc: std.mem.Allocator,
) !void {
    const n = g.nodes.items.len;
    if (n == 0) return;

    try out.append(alloc, '\t');
    for (g.nodes.items, 0..) |name, i| {
        if (i > 0) try out.append(alloc, '\t');
        try out.appendSlice(alloc, name);
    }
    try out.append(alloc, '\n');

    const adj = try g.allocator.alloc(u8, n * n);
    defer g.allocator.free(adj);
    @memset(adj, 0);
    for (g.edges.items) |e| {
        adj[e[0] * n + e[1]] = 1;
    }

    for (0..n) |i| {
        try out.appendSlice(alloc, g.nodes.items[i]);
        for (0..n) |j| {
            try out.append(alloc, '\t');
            try out.append(alloc, if (adj[i * n + j] != 0) '1' else '0');
        }
        try out.append(alloc, '\n');
    }
}

// ---------------------------------------------------------------------------
// Демо-набор
// ---------------------------------------------------------------------------
const demo_dot =
    \\digraph example {
    \\    // Directed graph with attributes and an isolated node
    \\    a -> b;
    \\    b -> c;
    \\    c -> a;
    \\    a -> c [color=red];
    \\    d;
    \\    a -> d;
    \\    e -> e;
    \\}
    \\
;

fn readFileOrDemo(alloc: std.mem.Allocator, filename: []const u8) ![]u8 {
    return std.fs.cwd().readFileAlloc(alloc, filename, 1024 * 1024) catch |err| {
        if (err == error.FileNotFound) {
            const stdout_file = std.fs.File.stdout();
            var buf: [256]u8 = undefined;
            try stdout_file.writeAll(try std.fmt.bufPrint(&buf,
                "File {s} not found — generating demo.\n", .{filename}));

            const cf = try std.fs.cwd().createFile(filename, .{});
            defer cf.close();
            try cf.writeAll(demo_dot);
            return try alloc.dupe(u8, demo_dot);
        }
        return err;
    };
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const alloc = gpa.allocator();

    const args = try std.process.argsAlloc(alloc);
    defer std.process.argsFree(alloc, args);

    const input_file = if (args.len > 1) args[1] else "graph.dot";
    const output_file = "adjacency.tsv";

    const src = readFileOrDemo(alloc, input_file) catch |err| {
        const stderr_file = std.fs.File.stderr();
        var buf: [256]u8 = undefined;
        stderr_file.writeAll(std.fmt.bufPrint(&buf,
            "Error reading {s}: {}\n", .{ input_file, err }) catch "error\n") catch {};
        return err;
    };
    defer alloc.free(src);

    var g = try parseDot(alloc, src);
    defer g.deinit();

    var out_buf: std.ArrayList(u8) = .empty;
    defer out_buf.deinit(alloc);
    try writeMatrix(&g, &out_buf, alloc);

    const f = try std.fs.cwd().createFile(output_file, .{});
    defer f.close();
    try f.writeAll(out_buf.items);

    const stdout_file = std.fs.File.stdout();
    var buf: [256]u8 = undefined;
    try stdout_file.writeAll(try std.fmt.bufPrint(&buf,
        "Nodes: {d}\n", .{g.nodes.items.len}));
    try stdout_file.writeAll(try std.fmt.bufPrint(&buf,
        "Edges: {d}\n", .{g.edge_count}));
    try stdout_file.writeAll(try std.fmt.bufPrint(&buf,
        "Directed: {}\n", .{g.is_directed}));
    try stdout_file.writeAll(try std.fmt.bufPrint(&buf,
        "Written to {s}\n\n", .{output_file}));
    try stdout_file.writeAll(out_buf.items);
}