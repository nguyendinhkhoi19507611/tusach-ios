import SwiftUI

/// Màn hình đọc sách EPUB và TXT.
struct WebReaderScreen: View {
    @EnvironmentObject private var library: LibraryStore
    @AppStorage("reader.fontScale") private var fontScale: Double = 1.0
    @AppStorage("reader.theme") private var themeRaw: String = ReaderTheme.light.rawValue
    @AppStorage("reader.serif") private var serif: Bool = true

    let book: Book
    private let initialRatio: Double
    @State private var chapterIndex: Int
    @State private var showSettings = false

    init(book: Book) {
        self.book = book
        let maxIndex = max(book.chapters.count - 1, 0)
        _chapterIndex = State(initialValue: min(max(book.chapterIndex, 0), maxIndex))
        initialRatio = book.scrollRatio
    }

    private var theme: ReaderTheme { ReaderTheme(rawValue: themeRaw) ?? .light }
    private var style: ReaderStyle { ReaderStyle(fontScale: fontScale, theme: theme, serif: serif) }

    private var chapterURL: URL? {
        guard book.chapters.indices.contains(chapterIndex) else { return nil }
        return library.fileURL(for: book, path: book.chapters[chapterIndex])
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if let chapterURL {
                WebReaderView(rootURL: library.folder(for: book),
                              chapterURL: chapterURL,
                              initialRatio: initialRatio,
                              style: style,
                              onScroll: { ratio in persist(ratio: ratio) },
                              onOpenFile: openLinkedFile)
            } else {
                Text("Sách không có nội dung để hiển thị.")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.background, for: .navigationBar, .bottomBar)
        .toolbarBackground(.visible, for: .navigationBar, .bottomBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar, .bottomBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "textformat.size")
                }
                .accessibilityLabel("Tùy chỉnh hiển thị")
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button {
                    goTo(chapterIndex - 1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(chapterIndex <= 0)
                .accessibilityLabel("Phần trước")

                Spacer()
                chapterIndicator
                Spacer()

                Button {
                    goTo(chapterIndex + 1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(chapterIndex >= book.chapters.count - 1)
                .accessibilityLabel("Phần tiếp theo")
            }
        }
        .overlay(alignment: .bottom) {
            if showSettings {
                ReaderSettingsPanel(fontScale: $fontScale,
                                    themeRaw: $themeRaw,
                                    serif: $serif,
                                    onClose: { showSettings = false })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showSettings)
    }

    @ViewBuilder
    private var chapterIndicator: some View {
        let progressText = "\(Int((book.progress * 100).rounded()))%"
        if book.chapters.count > 1 {
            Menu {
                ForEach(book.chapters.indices, id: \.self) { index in
                    Button {
                        goTo(index)
                    } label: {
                        if index == chapterIndex {
                            Label("Phần \(index + 1)", systemImage: "checkmark")
                        } else {
                            Text("Phần \(index + 1)")
                        }
                    }
                }
            } label: {
                Text("Phần \(chapterIndex + 1)/\(book.chapters.count) · \(progressText)")
                    .font(.footnote.monospacedDigit())
            }
        } else {
            Text(progressText)
                .font(.footnote.monospacedDigit())
        }
    }

    private func goTo(_ index: Int) {
        guard book.chapters.indices.contains(index), index != chapterIndex else { return }
        chapterIndex = index
        persist(ratio: 0)
    }

    private func persist(ratio: Double) {
        guard var current = library.book(withID: book.id) else { return }
        current.chapterIndex = chapterIndex
        current.scrollRatio = ratio
        library.update(current)
    }

    /// Người dùng chạm vào liên kết tới chương khác trong sách.
    private func openLinkedFile(_ url: URL) {
        let target = url.resolvingSymlinksInPath().path
        if let index = book.chapters.firstIndex(where: {
            library.fileURL(for: book, path: $0).resolvingSymlinksInPath().path == target
        }) {
            goTo(index)
        }
    }
}
