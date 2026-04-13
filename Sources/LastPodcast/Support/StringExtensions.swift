import Foundation

extension Optional where Wrapped == String {
    var nilIfEmpty: String? {
        guard let self else {
            return nil
        }

        let trimmed = self.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
