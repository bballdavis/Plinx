import Foundation

struct Hub: Identifiable, Hashable, Codable {
    let id: String
    let key: String
    let hubKey: String?
    let title: String
    let size: Int
    let more: Bool?
    let items: [MediaDisplayItem]
    /// Server of a provider hub; `nil` for rows merged across servers.
    var server: ServerIdentity? = nil

    var hasItems: Bool {
        !items.isEmpty
    }

    var hasMoreItems: Bool {
        more == true
    }

    /// Rows merged across servers have no server to load more items from. A
    /// row without a key (one Plinx assembled itself) pages the items it
    /// holds, so it opens only when it has some: an empty key would otherwise
    /// parse as the server root and open an empty page.
    var canOpenDetail: Bool {
        guard server != nil else { return false }
        return key.isEmpty ? hasItems : PlexEndpoint(key: key) != nil
    }

    var canShowViewAll: Bool {
        hasMoreItems && canOpenDetail
    }
}
