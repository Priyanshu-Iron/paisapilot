import Foundation
import Testing
@testable import Runner

struct RunnerTests {
  @Test func ledgerAndSidecarsAreExcluded() throws {
    let manager = FileManager.default
    let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try manager.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? manager.removeItem(at: directory) }
    try LedgerBackup.exclude(directory: directory)
    let files = ["", "-journal", "-wal", "-shm"].map {
      directory.appendingPathComponent("ledger.db" + $0)
    }
    for file in files { try Data("synthetic".utf8).write(to: file) }
    try LedgerBackup.exclude(directory: directory)
    for item in [directory] + files {
      let values = try item.resourceValues(forKeys: [.isExcludedFromBackupKey])
      #expect(values.isExcludedFromBackup == true)
    }
  }
}
