//
//  PhotoStorageManager.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 5/12/26.
//

import SwiftUI

@Observable
class PhotoStorageManager {
    /// The IDs of completed photos. We only store IDs because loading the photos may be expensive.
    ///
    /// Sorted oldest first, newest last.
    private(set) var completedPhotoIDs: [Photo.ID] = []

    /// A cache of loaded photos
    private var photoCache: [Photo.ID: Photo] = [:]

    func loadFromFileSystem() {
        completedPhotoIDs = (FileSystem.contentsOf(relativePath: "photos") ?? []).compactMap { UUID(uuidString: $0.replacingOccurrences(of: ".json", with: "")) }
    }

    // Create
    func add(photo: Photo) {
        completedPhotoIDs.append(photo.id)
        photoCache[photo.id] = photo
        FileSystem.write(relativePath: "photos/" + photo.id.uuidString + ".json", value: photo)
    }

    // Read
    func photoFor(id: Photo.ID) -> Photo? {
        if let cached = photoCache[id] {
            return cached
        } else {
            let photo = FileSystem.read(relativePath: "photos/" + id.uuidString + ".json", as: Photo.self)
            photoCache[id] = photo
            return photo
        }
    }

    // Delete
    func delete(id: Photo.ID) {
        completedPhotoIDs.removeAll(where: { $0 == id })
        photoCache[id] = nil
        FileSystem.delete(relativePath: "photos/" + id.uuidString + ".json")
    }
}


enum FileSystem {
    static func read<T: Decodable>(relativePath: String, as _: T.Type) -> T? {
        let url = urlFor(relativePath: relativePath)
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(T.self, from: data)

            return decoded
        } catch {
            print("Could not decode file at [\(url.path())]: \(error)")
            return nil
        }
    }

    static func write<T: Encodable>(relativePath: String, value: T) {
        let url = urlFor(relativePath: relativePath)
        guard let encoded = try? JSONEncoder().encode(value)
        else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoded.write(to: url)
        } catch {
            print("Could not write file at [\(url.path())]: \(error)")
        }
    }

    static func exists(relativePath: String) -> Bool {
        let url = urlFor(relativePath: relativePath)
        return FileManager.default.fileExists(atPath: url.path())
    }

    static func delete(relativePath: String) {
        let url = urlFor(relativePath: relativePath)
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            print("Could not delete file at [\(url.path())]: \(error)")
        }
    }

    static func contentsOf(relativePath: String) -> [String]? {
        let url = urlFor(relativePath: relativePath)
        do {
            let contents = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.creationDateKey])
            let sorted = contents
                .compactMap { (child) -> (child: URL, date: Date)? in
                    guard let creationDate = try? child.resourceValues(forKeys: [.creationDateKey]).creationDate else { return nil }
                    return (child: child, date: creationDate)
                }
                .sorted {
                    $0.date < $1.date // earliest item first
                }
                .map { $0.child.lastPathComponent }

            return sorted
        } catch {
            print("Could not get contents of directory at [\(url.path())]: \(error)")
            return nil
        }
    }

    static func urlFor(relativePath: String) -> URL {
        docsDir().appending(path: relativePath)
    }

    static func docsDir() -> URL {
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return urls[0]
    }
}

struct Photo: Identifiable, Codable, Hashable {
    var id: UUID = .init()
    var completedImage: CodableImage
    var clusters: [ImageColorCluster]
    var completionDate: Date

    var completionDateDescription: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: completionDate)
    }

    enum Keys: String, CodingKey {
        case id
        case completedImage
        case cluster
        case completionDate
    }
}

class CodableImage: UIImage, Codable, @unchecked Sendable {
    public func encode(to encoder: any Encoder) throws {
        guard let data = self.pngData() else {
            throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath, debugDescription: "Could not get PNG data from the image"))
        }
        try data.encode(to: encoder)
    }

    required public convenience init(from decoder: any Decoder) throws {
        let data = try Data(from: decoder)
        self.init(data: data)!
    }
}
