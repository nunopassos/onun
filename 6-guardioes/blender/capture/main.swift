// BuildScan: turn a folder of overlapping photos into a 3D model with Apple Object Capture
// (RealityKit PhotogrammetrySession; macOS 12+ on Apple silicon).
//   ./build_scan.sh <photo_folder> <output.usdz|output_folder> [full|raw|medium|reduced|preview] [masks]
// "raw" keeps every triangle; "full" is Apple's highest processed detail. An output folder gets an OBJ (with textures).
import Foundation
import RealityKit

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: BuildScan <photo_folder> <output.usdz | output_folder> [full|raw|medium|reduced|preview] [masks]")
    exit(2)
}
let input = URL(fileURLWithPath: args[1], isDirectory: true)
let output = URL(fileURLWithPath: args[2])
let levels: [String: PhotogrammetrySession.Request.Detail] = ["preview": .preview, "reduced": .reduced, "medium": .medium, "full": .full, "raw": .raw]
let detail = levels[args.count > 3 ? args[3] : "full"] ?? .full
var config = PhotogrammetrySession.Configuration()
config.featureSensitivity = .high
config.sampleOrdering = .unordered
if args.contains("masks") { config.isObjectMaskingEnabled = true }

guard PhotogrammetrySession.isSupported else {
    print("Object Capture is not supported on this Mac (needs Apple silicon or a supported GPU, macOS 12+)."); exit(1)
}
let session: PhotogrammetrySession
do { session = try PhotogrammetrySession(input: input, configuration: config) }
catch { print("could not open the photo folder: \(error)"); exit(1) }

let started = Date()
let waiter = Task {
    do {
        for try await out in session.outputs {
            switch out {
            case .requestProgress(_, let f): print(String(format: "progress %.0f%%", f * 100))
            case .requestComplete(_, let r):
                if case .modelFile(let url) = r { print("model written: \(url.path)") }
            case .requestError(_, let e): print("failed: \(e)"); exit(1)
            case .processingComplete:
                print(String(format: "done in %.0f s", Date().timeIntervalSince(started))); exit(0)
            case .invalidSample(let id, let why): print("skipped photo \(id): \(why)")
            case .skippedSample(let id): print("skipped photo \(id)")
            case .automaticDownsampling: print("note: images were downsampled to fit memory")
            default: break
            }
        }
    } catch { print("session error: \(error)"); exit(1) }
}
do { try session.process(requests: [.modelFile(url: output, detail: detail)]) }
catch { print("could not start: \(error)"); exit(1) }
withExtendedLifetime(waiter) { RunLoop.main.run() }
