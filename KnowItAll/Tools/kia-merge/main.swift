import Foundation
@testable import KnowItAllCore

// kia-merge: the Mac mini's merge step. It runs the same ProgressMerge the app and the tests use.
// Usage: kia-merge <server-envelope.json | -> < device-envelope.json   (merged envelope on stdout)
// Pass "-" when the mini has nothing stored yet. Exit 2 on a bad envelope, 3 on a newer schema.
let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write(Data("usage: kia-merge <server-envelope.json|-> < device-envelope.json\n".utf8))
    exit(2)
}
let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601; encoder.outputFormatting = [.sortedKeys]
do {
    let device = try decoder.decode(SyncEnvelope.self, from: FileHandle.standardInput.readDataToEndOfFile())
    var server: SyncEnvelope?
    if args[1] != "-" { server = try decoder.decode(SyncEnvelope.self, from: Data(contentsOf: URL(fileURLWithPath: args[1]))) }
    if device.schema > SyncEnvelope.currentSchema || (server?.schema ?? 0) > SyncEnvelope.currentSchema { exit(3) }
    FileHandle.standardOutput.write(try encoder.encode(ProgressMerge.merge(server: server, device: device)))
} catch {
    FileHandle.standardError.write(Data("kia-merge: \(error)\n".utf8))
    exit(2)
}
