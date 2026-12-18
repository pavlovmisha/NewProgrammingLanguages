#!/usr/bin/env swift
// Task 4. Swift -- Parallel assembly of event chains from logs.
//
// Several logs (files) from different subsystems; each line:
//     <op_id>, <stage>, <timestamp>
// Logs are processed in parallel via DispatchQueue (DispatchGroup +
// concurrent queue). Records are grouped by op_id, for each operation
// the actual chain of stages is built (sorted by timestamp), and the
// missing stages from the reference sequence are determined.
// Result: map "operation -> [missing stages]" -- to console and chains.txt.

import Foundation

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

struct Event {
    let opId: String
    let stage: String
    let timestamp: Double
}

struct OpResult {
    let chain: [String]      // actual sequence of stages
    let missing: [String]    // stages from reference that are absent
}

/// Reference sequence of operation processing stages.
let referenceStages = ["start", "validate", "process", "commit", "notify"]

// ---------------------------------------------------------------------------
// Log parsing
// ---------------------------------------------------------------------------

func parseLine(_ line: String) -> Event? {
    let parts = line.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.count == 3, let ts = Double(parts[2]) else { return nil }
    return Event(opId: parts[0], stage: parts[1], timestamp: ts)
}

func readLog(_ path: String) -> [Event] {
    guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
        return []
    }
    return content
        .split(separator: "\n")
        .compactMap { parseLine(String($0)) }
}

// ---------------------------------------------------------------------------
// Demo dataset: 4 subsystems, 5 operations with different "gaps"
// ---------------------------------------------------------------------------

func generateDemoLogs() {
    let logs: [(String, String)] = [
        ("orders.log", """
        OP-001, start,    1000.0
        OP-001, validate, 1001.0
        OP-002, start,    2000.0
        OP-004, start,    4000.0
        OP-004, validate, 4001.0
        OP-005, start,    5000.0
        OP-005, validate, 5001.0
        """),

        ("payments.log", """
        OP-001, process, 1002.0
        OP-001, commit,  1003.0
        OP-002, process, 2001.0
        OP-002, commit,  2002.0
        OP-003, process, 3000.0
        OP-004, process, 4002.0
        OP-004, commit,  4003.0
        OP-005, process, 5002.0
        """),

        ("notifications.log", """
        OP-001, notify, 1004.0
        OP-002, notify, 2003.0
        OP-003, notify, 3001.0
        """),

        ("delivery.log", """
        OP-006, start,    6000.0
        OP-006, validate, 6001.0
        """)
    ]
    for (name, content) in logs {
        try? content.write(toFile: name, atomically: true, encoding: .utf8)
    }
}

// ---------------------------------------------------------------------------
// Parallel log processing
// ---------------------------------------------------------------------------

func processLogs(_ files: [String], reference: [String]) -> [String: OpResult] {
    let lock = NSLock()
    var byOp: [String: [Event]] = [:]

    // Concurrent queue + DispatchGroup: each file is read independently
    // in its own block; merging into the shared dictionary is protected
    // by NSLock.
    let queue = DispatchQueue(label: "log.processing", attributes: .concurrent)
    let group = DispatchGroup()

    for file in files {
        group.enter()
        queue.async {
            let events = readLog(file)
            lock.lock()
            for e in events {
                byOp[e.opId, default: []].append(e)
            }
            lock.unlock()
            group.leave()
        }
    }
    group.wait()

    // Group by op_id, sort by timestamp, build chain and
    // compute missing reference stages.
    var result: [String: OpResult] = [:]
    for (opId, events) in byOp {
        let sorted = events.sorted { $0.timestamp < $1.timestamp }
        let chain  = sorted.map { $0.stage }
        let missing = reference.filter { !chain.contains($0) }
        result[opId] = OpResult(chain: chain, missing: missing)
    }
    return result
}

// ---------------------------------------------------------------------------
// Output
// ---------------------------------------------------------------------------

func reportChains(_ result: [String: OpResult], toFile filename: String) {
    let sortedIds = result.keys.sorted()

    var lines: [String] = []
    lines.append("=== Event chains by operation ===")
    lines.append(String(repeating: "-", count: 70))

    for opId in sortedIds {
        let r = result[opId]!
        let chainStr = r.chain.joined(separator: " -> ")
        let missingStr = r.missing.isEmpty
            ? "--"
            : r.missing.joined(separator: ", ")
        lines.append("\(opId): [\(chainStr)] | missing: \(missingStr)")
    }

    let text = lines.joined(separator: "\n")
    print(text)

    do {
        try text.write(toFile: filename, atomically: true, encoding: .utf8)
        print("\nResult written to \(filename)")
    } catch {
        print("Failed to write \(filename): \(error)")
    }
}

// ---------------------------------------------------------------------------
// main
// ---------------------------------------------------------------------------

let args = Array(CommandLine.arguments.dropFirst())
let inputFiles: [String]
if args.isEmpty {
    inputFiles = ["orders.log", "payments.log", "notifications.log", "delivery.log"]
} else {
    inputFiles = args
}

if inputFiles.contains(where: { !FileManager.default.fileExists(atPath: $0) }) {
    print("Input logs not found -- generating demo dataset.")
    generateDemoLogs()
}

let result = processLogs(inputFiles, reference: referenceStages)
reportChains(result, toFile: "chains.txt")