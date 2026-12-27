import CoreModels
import Foundation

extension FilesService {
    struct CreateShareBody: Encodable {
        let request: CreateShareLinkRequest

        enum CodingKeys: String, CodingKey {
            case sourcePath, label, accessMode, sharingType, password, userIds, expiresAt
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(request.sourcePath, forKey: .sourcePath)
            try container.encodeIfPresent(request.label, forKey: .label)
            try container.encode(request.accessMode, forKey: .accessMode)
            try container.encode(request.target, forKey: .sharingType)
            try container.encodeIfPresent(request.password, forKey: .password)
            try container.encode(request.target == .users ? request.userIds : [], forKey: .userIds)
            try container.encodeIfPresent(request.expiresAt.map(FilesService.formatShareExpiry), forKey: .expiresAt)
            try request.permissions?.encode(to: encoder)
        }
    }

    /// Body for `PUT /api/shares/:id`. `label` / `expiresAt` are always written (`null`
    /// included: that's how the server clears them); `userIds` only when it's a users share;
    /// `password` only when the caller is actually changing or removing it.
    struct UpdateShareBody: Encodable {
        let request: UpdateShareRequest

        enum CodingKeys: String, CodingKey {
            case label, accessMode, sharingType, expiresAt, userIds, password
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(request.label, forKey: .label)
            try container.encode(request.accessMode, forKey: .accessMode)
            try container.encode(request.target, forKey: .sharingType)
            try container.encode(request.expiresAt.map(FilesService.formatShareExpiry), forKey: .expiresAt)
            if request.target == .users {
                try container.encode(request.userIds, forKey: .userIds)
            }
            switch request.password {
            case .keep:
                break
            case .remove:
                try container.encodeNil(forKey: .password)
            case let .set(value):
                try container.encode(value, forKey: .password)
            }
            try request.permissions?.encode(to: encoder)
        }
    }

    struct ShareLinksEnvelope: Decodable {
        let shares: [Share]
    }

    struct ShareableUsersEnvelope: Decodable {
        let users: [User]
    }
}
