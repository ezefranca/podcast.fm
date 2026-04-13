import Foundation

protocol PlayerProvider {
    var descriptor: PlayerDescriptor { get }
    func loadSnapshot(configuration: SourceConfiguration) throws -> PlayerSnapshot
}
