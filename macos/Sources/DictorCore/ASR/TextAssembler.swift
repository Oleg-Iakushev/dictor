import Foundation

public struct ASRWord: Decodable, Equatable, Sendable {
    public let text: String
    public let start: Double
    public let end: Double
    public let join: Bool?

    public init(text: String, start: Double, end: Double, join: Bool? = nil) {
        self.text = text
        self.start = start
        self.end = end
        self.join = join
    }
}

public enum TextAssembler {
    public static func parseJSON(_ json: String) throws -> [ASRWord] {
        guard let data = json.data(using: .utf8) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid UTF-8 string"))
        }
        return try JSONDecoder().decode([ASRWord].self, from: data)
    }

    public static func assemble(_ words: [ASRWord]) -> String {
        var out = ""
        out.reserveCapacity(words.count * 8)

        for word in words {
            if word.join == true {
                out.append(word.text)
            } else if !out.isEmpty && !out.hasSuffix("\n") {
                out.append(" ")
                out.append(word.text)
            } else {
                out.append(word.text)
            }
        }

        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
