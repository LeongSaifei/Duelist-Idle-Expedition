import Foundation
import CoreImage
import CoreGraphics

enum ToneError: Error { case invalidInput(String) }
struct FilterSpec: Decodable {
    let name: String
    let parameters: [String: Double]
}
struct Profile: Decodable { let filters: [FilterSpec] }
struct Job: Decodable {
    let input: String
    let output: String
    let density: Double
}
struct Request: Decodable {
    let profile: Profile
    let jobs: [Job]
}

func main() throws {
    guard CommandLine.arguments.count == 2 else {
        throw ToneError.invalidInput("Usage: apply_tone request.json")
    }
    let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
    let request = try JSONDecoder().decode(Request.self, from: data)
    guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
          let linear = CGColorSpace(name: CGColorSpace.extendedLinearSRGB) else {
        throw ToneError.invalidInput("Cannot initialize sRGB color spaces")
    }
    let context = CIContext(options: [.workingColorSpace: linear,
                                      .outputColorSpace: srgb,
                                      .cacheIntermediates: false])
    for (index, job) in request.jobs.enumerated() {
        try autoreleasepool {
            guard let source = CIImage(contentsOf: URL(fileURLWithPath: job.input),
                                       options: [.colorSpace: srgb, .applyOrientationProperty: false]) else {
                throw ToneError.invalidInput("Cannot load \(job.input)")
            }
            var result = source
            for spec in request.profile.filters {
                guard let filter = CIFilter(name: spec.name) else {
                    throw ToneError.invalidInput("Unknown Core Image filter \(spec.name)")
                }
                filter.setValue(result, forKey: kCIInputImageKey)
                for (name, value) in spec.parameters {
                    if name == "inputAngleDegrees" {
                        filter.setValue(value * .pi / 180.0, forKey: kCIInputAngleKey)
                    } else if name == kCIInputRadiusKey {
                        filter.setValue(value * job.density, forKey: name)
                    } else {
                        filter.setValue(value, forKey: name)
                    }
                }
                guard let output = filter.outputImage else {
                    throw ToneError.invalidInput("No output from \(spec.name)")
                }
                result = output
            }
            try context.writePNGRepresentation(of: result.cropped(to: source.extent),
                                                to: URL(fileURLWithPath: job.output),
                                                format: .RGBA8, colorSpace: srgb)
        }
        if (index + 1) % 100 == 0 || index + 1 == request.jobs.count {
            print("Core Image: \(index + 1)/\(request.jobs.count)")
            fflush(stdout)
        }
    }
}

do { try main() }
catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
