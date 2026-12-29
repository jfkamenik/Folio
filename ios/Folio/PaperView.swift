import SwiftUI

struct PaperLabel: View {
    let item: Recommendation
    var showScore = true
    var selected = false
    @Environment(Reader.self) private var reader

    @ViewBuilder private var score: some View {
        if showScore {
            let badge = Text("\(item.score) pts").fontWeight(.semibold)
                .padding(.horizontal, 7).padding(.vertical, 3)
            if selected {
                badge.foregroundStyle(.primary).background(.primary.opacity(0.14), in: Capsule())
            } else {
                badge.foregroundStyle(Color.folioAccent)
                    .background(Color.folioAccent.opacity(0.13), in: Capsule())
            }
        }
    }

    @ViewBuilder private var metadata: some View {
        Text(item.paper.categories.first ?? "arXiv")
        if let date = item.paper.date {
            Text(date.formatted(Date.FormatStyle(timeZone: .gmt).month().day()))
        }
    }

    @ViewBuilder private func indicators(_ mark: Mark?) -> some View {
        if let mark {
            if mark.vote != 0 {
                Image(systemName: mark.vote > 0 ? "hand.thumbsup.fill" : "hand.thumbsdown.fill")
                    .accessibilityLabel(mark.vote > 0 ? "Interesting" : "Less relevant")
            }
            if mark.saved { Image(systemName: "bookmark.fill").accessibilityLabel("Saved") }
        }
    }

    var body: some View {
        let paper = item.paper
        let mark = reader.library.marks[item.id]
        VStack(alignment: .leading, spacing: 7) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    score
                    metadata
                    Spacer()
                    indicators(mark)
                }
                VStack(alignment: .leading, spacing: 6) {
                    if showScore || mark != nil {
                        HStack {
                            score
                            Spacer()
                            indicators(mark)
                        }
                    }
                    HStack { metadata }
                }
            }
            .font(.caption).foregroundStyle(.primary.opacity(0.66))
            Text(paper.title.paperText).font(.system(.headline, design: .serif))
            if !paper.byline.isEmpty {
                Text(paper.byline).font(.caption).foregroundStyle(.primary.opacity(0.66)).lineLimit(2)
            }
            Text(paper.abstract.paperText).font(.subheadline).lineLimit(3).foregroundStyle(.primary.opacity(0.79))
        }
        .padding(.vertical, 8)
    }
}

#if os(iOS)
struct PaperRow: View {
    let item: Recommendation
    var showScore = true

    var body: some View {
        NavigationLink {
            PaperDetail(item: item, showScore: showScore)
        } label: {
            PaperLabel(item: item, showScore: showScore)
        }
        .modifier(PaperActions(paper: item.paper))
    }
}

struct PaperActions: ViewModifier {
    let paper: Paper
    @Environment(Reader.self) private var reader

    func body(content: Content) -> some View {
        let saved = reader.library.marks[paper.id]?.saved == true
        content
            .swipeActions(edge: .trailing) {
                Button(saved ? "Unsave" : "Save", systemImage: saved ? "bookmark.slash" : "bookmark") {
                    reader.mark(paper)
                }.tint(.indigo)
            }
            .swipeActions(edge: .leading) {
                Button("Interesting", systemImage: "hand.thumbsup") { reader.mark(paper, vote: 1) }.tint(.teal)
                Button("Less relevant", systemImage: "hand.thumbsdown") { reader.mark(paper, vote: -1) }.tint(.orange)
            }
    }
}

#endif

struct PaperDetail: View {
    let item: Recommendation
    let showScore: Bool
    @Environment(Reader.self) private var reader
    @State private var allAuthors = false
    #if os(macOS)
    @State private var explain = true
    private let titleStyle = Font.TextStyle.title
    #else
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var explain = false
    private var titleStyle: Font.TextStyle { sizeClass == .regular ? .title : .title2 }
    #endif

    var body: some View {
        let paper = item.paper
        let mark = reader.library.marks[paper.id]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(paper.categories.joined(separator: "  ·  ")).font(.caption.bold()).foregroundStyle(Color.folioAccent)
                Text(paper.title.paperText).font(.system(titleStyle, design: .serif, weight: .bold)).textSelection(.enabled)
                if !paper.authors.isEmpty {
                    Text(allAuthors ? paper.authors.joined(separator: ", ") : paper.byline)
                        .font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
                    if paper.authors.count > 3 {
                        Button(allAuthors ? "Show fewer" : "All \(paper.authors.count) authors") { allAuthors.toggle() }
                    }
                }
                if showScore {
                    DisclosureGroup("\(item.score) points · Why this paper?", isExpanded: $explain) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(item.reasons, id: \.self) { reason in Text(reason.paperText) }
                            Text("Points measure affinity with your publications and interests. They are not probabilities.")
                                .foregroundStyle(.secondary)
                        }
                        .font(.subheadline).padding(.top, 6)
                    }
                    .padding(12)
                    .background(Color.folioAccent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                }
                SummaryPanel(item: item)
                    #if os(macOS)
                    .font(.system(size: 15))
                    #endif
                HStack {
                    Link("arXiv record", destination: paper.url)
                    Spacer()
                    Link("Open PDF", destination: URL(string: "https://arxiv.org/pdf/\(paper.id)")!)
                }
                .buttonStyle(.bordered)
            }
            #if os(macOS)
            .frame(maxWidth: 720, alignment: .leading)
            .padding(32)
            #else
            .frame(maxWidth: 680, alignment: .leading)
            .padding(sizeClass == .regular ? 32 : 20)
            .frame(maxWidth: .infinity)
            #endif
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                vote(1, label: "Interesting", icon: "hand.thumbsup")
                Spacer()
                vote(-1, label: "Less relevant", icon: "hand.thumbsdown")
            }
            #if os(iOS)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            #endif
            .padding(.horizontal).padding(.vertical, 8).background(.bar)
        }
        #if os(iOS)
        .navigationTitle("arXiv:\(paper.id)")
        .navigationBarTitleDisplayMode(.inline)
        #else
        .navigationSubtitle("arXiv:\(paper.id)")
        #endif
        .toolbar {
            Button(mark?.saved == true ? "Remove bookmark" : "Save",
                   systemImage: mark?.saved == true ? "bookmark.fill" : "bookmark") { reader.mark(paper) }
            ShareLink(item: paper.url)
        }
    }

    private func vote(_ value: Int, label: String, icon: String) -> some View {
        let selected = reader.library.marks[item.id]?.vote == value
        return Button { reader.mark(item.paper, vote: value) } label: {
            Label(label, systemImage: selected ? icon + ".fill" : icon)
                #if os(iOS)
                .font(.subheadline).frame(minHeight: 40)
                #endif
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
