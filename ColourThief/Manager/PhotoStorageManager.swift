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
    var completedPhotoIDs: [Photo.ID] = []
    /// A cache of loaded photos
    private var photoCache: [Photo.ID: Photo] = [:]

    func photoFor(id: Photo.ID) -> Photo? {
        nil
    }
}

struct Photo: Identifiable, Codable {
    var id: UUID = .init()
    var completedImage: CodableImage
    var clusters: [ImageColorCluster]
    var completionDate: Date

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
