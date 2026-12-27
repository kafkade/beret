import Foundation

// beret-mover performs layout moves in its own process so a crash of either side
// leaves the other to release input (contracts/mover-protocol.md). Built with spec
// 001 task T050; until then it refuses to run.
FileHandle.standardError.write(Data("beret-mover: not implemented yet (spec 001, task T050)\n".utf8))
exit(64)
