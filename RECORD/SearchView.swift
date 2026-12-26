//
//  SearchView.swift
//  RECORD
//
//  Created by Amir Rashidov on 30.06.2026.
//

import Foundation
import SwiftUI

struct SearchView: View {
    @State private var query = ""
    @State private var outcome = SongSearchResult.found([])
    @State private var searchedFor = ""     // the words the outcome belongs to
    @State private var searchTask: Task<Void, Never>?
    @Binding var path: NavigationPath
    
    private var results: [Song] {
        if case .found(let songs) = outcome { songs } else { [] }
    }

    private var emptyLine: String {
        if query.trimmingCharacters(in: .whitespaces).isEmpty { return "One song. Make it today’s." }
        guard searchedFor == query else { return "Looking for it" }
        switch outcome {
        case .found:   return "Can’t find that one. Try the artist’s name."
        case .offline: return "There’s no internet connection."
        case .failed:  return "Search isn’t working right now."
        }
    }

    var body: some View {
        ZStack {
            Color.recordBG
                .ignoresSafeArea()
            
            VStack (alignment: .leading, spacing: 16) {
                
                Text("Find your record")
                    .font(.display(34))
                    .foregroundStyle(Color.recordText)
                
                // SEARCH FIELD
                TextField("", text: $query, prompt: Text("Song or artist").foregroundColor(.recordSecondary))
                    .font(.sans(17))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(16)
                    .background(Color.recordField)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(Color.recordText)
                    .onChange(of: query) {
                        //cancel any in-flight search, then debounce
                        searchTask?.cancel()
                        searchTask = Task {
                            try? await Task.sleep(for: .milliseconds(300))
                            if Task .isCancelled { return }
                            let words = query
                            let found = await searchSongs(query: words)
                            if Task.isCancelled { return }
                            outcome = found
                            searchedFor = words
                        }
                    }
                // NOTHING TO SHOW: the eye waits, or looks for your song
                if results.isEmpty {
                    VStack(spacing: 20) {
                        RecordEye()
                        Text(emptyLine)
                            .font(.sans(16))
                            .foregroundStyle(Color.recordSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 48)
                }

                // RESULTS LIST
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(results) { song in
                            NavigationLink(value: song) {
                                HStack(spacing: 14) {
                                    AsyncImage(url: coverURL(song.artworkUrl100, pixels: 200)) { image in image.resizable()
                                    } placeholder: {
                                        Color.recordSeparator
                                    }
                                    .frame(width: 58, height: 58)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(song.trackName)
                                            .font(.sans(17))
                                            .foregroundStyle(Color.recordText)
                                            .lineLimit(1)
                                        Text(song.artistName)
                                            .font(.sans(14))
                                            .foregroundStyle(Color.recordSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 9)
                                .overlay(alignment: .bottom) {
                                    Rectangle()
                                        .fill(Color.recordSeparator)
                                        .frame(height: 1)
                                        .padding(.leading, 72)     // starts under the text
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .clearsTabBar()
                }
                
                Spacer()
            }
            .padding(.horizontal, 24)
        }
    }
}
#if DEBUG
#Preview {
    NavigationStack {
        SearchView(path: .constant(NavigationPath()))
    }
}
#endif
