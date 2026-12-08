import Foundation
import SwiftData

nonisolated enum EventExporter {
  static let prefix = "FiveMinuteExplorer-events-"

  /// Runs off the UI actor with its own context. Enumerating one ordered fetch
  /// keeps a consistent set of row IDs without retaining all decoded models.
  static func write(
    container: ModelContainer,
    catalogVersion: String,
    recommendationVersion: String,
    now: Date,
    directory: URL
  ) throws -> URL {
    let fm = FileManager.default
    let stamp = ISO8601DateFormatter().string(from: now)
    let name = prefix + stamp.replacingOccurrences(of: ":", with: "-") + "-" + UUID().uuidString
    let pending = directory.appendingPathComponent(name).appendingPathExtension("partial")
    let url = directory.appendingPathComponent(name).appendingPathExtension("json")
    try Task.checkCancellation()
    guard fm.createFile(atPath: pending.path, contents: nil) else {
      throw CocoaError(.fileWriteUnknown)
    }
    var committed = false
    defer { if !committed { try? fm.removeItem(at: pending) } }
    let stream = try FileHandle(forWritingTo: pending)
    defer { try? stream.close() }
    let metadata = [
      "schemaVersion": "v0.2", "catalogVersion": catalogVersion,
      "recommendationVersion": recommendationVersion, "exportedAt": stamp,
      "appVersion": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
      "buildNumber": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown",
    ]
    // JSONSerialization escapes every metadata value before we open the event array.
    var buffer = try JSONSerialization.data(withJSONObject: metadata, options: [.sortedKeys])
    buffer.removeLast()
    buffer.append(contentsOf: ",\"events\":[\n".utf8)
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let context = ModelContext(container)
    var first = true
    let descriptor = FetchDescriptor<QuestEventRecord>(sortBy: [SortDescriptor(\.timestamp)])
    try context.enumerate(descriptor, batchSize: 128) { record in
      try Task.checkCancellation()
      if !first { buffer.append(contentsOf: ",\n".utf8) }
      first = false
      buffer.append(try encoder.encode(QuestEventExport(record)))
      if buffer.count >= 65536 {
        try stream.write(contentsOf: buffer)
        buffer.removeAll(keepingCapacity: true)
      }
    }
    buffer.append(contentsOf: "\n]}\n".utf8)
    try stream.write(contentsOf: buffer)
    try stream.close()
    try Task.checkCancellation()
    try fm.moveItem(at: pending, to: url)
    committed = true
    return url
  }

  static func removeExports(in directory: URL) throws {
    for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    where url.lastPathComponent.hasPrefix(prefix) && ["json", "partial"].contains(url.pathExtension) {
      if try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
        try FileManager.default.removeItem(at: url)
      }
    }
  }
}
