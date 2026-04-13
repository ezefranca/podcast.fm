import Foundation

enum PathUtilities {
    static func fileURL(from path: String) -> URL {
        URL(fileURLWithPath: NSString(string: path).expandingTildeInPath).standardizedFileURL
    }
}
