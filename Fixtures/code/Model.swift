import Foundation

/// A book on a shelf.
struct Book: Codable, Identifiable {
    let id: Int
    var title: String
    var pages: Int
    var rating: Double?

    /// About 1.5 minutes per page.
    var readingHours: Double {
        Double(pages) * 1.5 / 60
    }
}

enum ShelfError: Error {
    case full(limit: Int)
}

final class Shelf {
    private(set) var books: [Book] = []
    private let limit = 3

    func add(_ book: Book) throws {
        guard books.count < limit else { throw ShelfError.full(limit: limit) }
        books.append(book)
    }

    func longest() -> Book? {
        books.max { $0.pages < $1.pages }
    }
}

let shelf = Shelf()
try? shelf.add(Book(id: 1, title: "The Quiet Harbour", pages: 320, rating: 4.5))
print(shelf.longest()?.title ?? "Empty shelf")
