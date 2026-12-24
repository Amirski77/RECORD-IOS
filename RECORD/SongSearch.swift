//
//  SongSearch.swift
//  RECORD
//
//  Created by Amir Rashidov on 29.06.2026.
//

import Foundation

/// "Found nothing" and "couldn't look" are different, so the page can say which.
enum SongSearchResult {
    case found([Song])     // can be empty
    case offline
    case failed
}

func searchSongs(query: String) async -> SongSearchResult {
    guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
        return .found([])
    }
    
    var components = URLComponents(string: "https://itunes.apple.com/search")!
    components.queryItems = [
        URLQueryItem(name: "term", value: query),
        URLQueryItem(name: "media", value: "music"),
        URLQueryItem(name: "entity", value: "song"),
        URLQueryItem(name: "limit", value: "25")
    ]
    
    guard let url = components.url else { return .failed }
    
    do {
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(iTunesResponse.self, from: data)
        return .found(response.results)
    } catch let error as URLError where isOffline(error) {
        AppLog.loud("song search", error, say: "Couldn't search songs. Check your connection.")
        return .offline
    } catch {
        AppLog.loud("song search", error, say: "Couldn't search songs. Try again.")
        return .failed
    }
}

private func isOffline(_ error: URLError) -> Bool {
    switch error.code {
    case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
         .dnsLookupFailed, .timedOut, .dataNotAllowed, .internationalRoamingOff:
        true
    default:
        false
    }
}
