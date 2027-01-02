import AppDesignSystem
import QuickLook
import SwiftUI

/// What people say about an item, and the bar to join in.
struct WorkComments: View {
    let item: WorkItem

    @Environment(WorkStore.self) private var store
    /// The comment that people are asked about before it is gone.
    @State private var deleted: WorkItem.Note.ID?
    /// What was just sent, to scroll there.
    @State private var newest: WorkItem.Note.ID?
    /// The same, as long as the title of the page can push it out of sight.
    @State private var hidden: WorkItem.Note.ID?
    @State private var preview: URL?

    var body: some View {
        ScrollViewReader { list in
            List {
                ForEach(threads, id: \.first?.id) { notes in
                    CommentThread(notes) { row($0) }
                }
            }
            .columnMargins()
            // As far as in Messages (`conversation-sent`) between the newest one and the composer, where the list
            // scrolls to it.
            .safeAreaPadding(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .contentState(
                item.notes.isEmpty
                    ? .empty(
                        "沒有留言", systemImage: "text.bubble",
                        description: store.canEdit ? "有新發現就寫在這裡。" : "有人留言時，會出現在這裡。"
                    )
                    : .ready
            )
            .quickLookPreview($preview)
            .replyThread(item: answered) { note in
                CommentThread(threads.first { $0.contains(note) } ?? [note]) { comment($0) }
            }
            .safeAreaBar(edge: .bottom) {
                if store.canEdit { composer }
            }
            // Also when it could not be sent: what to do about it makes the row higher.
            .onChange(of: sent) { _, note in
                guard let note else { return }
                hidden = note.id
                // The list has to know the new row first.
                Task { withAnimation { list.scrollTo(note.id, anchor: .bottom) } }
            }
            // On an iPhone Duo the title of the page can come back then, also when nothing had to scroll because the row
            // only got lower. It pushes the comment under the composer: `team-work-discuss`.
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.top } action: { before, now in
                guard now > before, let note = hidden else { return }
                hidden = nil
                Task { withAnimation { list.scrollTo(note, anchor: .bottom) } }
            }
            // Whoever scrolls looks for something else.
            .onScrollPhaseChange { _, now in
                if now == .interacting { hidden = nil }
            }
        }
    }

    private var composer: some View {
        // Of now: iOS writes the last letters again when a reply is closed, and a photo can come later still.
        let answered = item.draft.answered
        let text = Binding { new.text } set: { text in write(to: answered) { $0.text = text } }
        return CommentComposer(text: text, isReply: answered != nil, send: submit) {
            AddPhotosMenu("加入照片", remaining: WorkPhotos.limit - new.pictures.count) { files in
                files.forEach { attach($0, to: answered) }
            }
        } attachments: {
            ForEach(new.pictures) { photo in
                AttachmentThumbnail(
                    photo.name, status: status(of: photo) { read(photo) },
                    remove: { write(to: answered) { $0.pictures.removeAll { $0.id == photo.id } } }
                ) {
                    WorkPicture(photo: photo).aspectRatio(photo.proportions, contentMode: .fit)
                }
            }
        }
        .disabled(item.draft.edited != nil)
    }

    private var new: WorkItem.Draft.New { item.draft.new[item.draft.answered] ?? .init() }

    private func write(to answered: WorkItem.Note.ID?, _ change: (inout WorkItem.Draft.New) -> Void) {
        draft { change(&$0.new[answered, default: .init()]) }
    }

    private func attach(_ picked: PickedFile, to answered: WorkItem.Note.ID?) {
        let photo = store.photo(picked)
        withAnimation { write(to: answered) { $0.pictures.append(photo) } }
        read(photo)
    }

    private func read(_ photo: WorkItem.Photo) {
        change(photo.id) { $0.state = .uploading }
        Task { await finish(photo) }
    }

    /// Says whether the photo is there now.
    @discardableResult
    private func finish(_ photo: WorkItem.Photo) async -> Bool {
        let url = await store.file(of: photo)
        withAnimation {
            change(photo.id) {
                $0.url = url
                $0.state = url == nil ? .failed : .ready
            }
        }
        return url != nil
    }

    /// The comment can have been sent while its photo was still on its way.
    private func change(_ id: WorkItem.Photo.ID, _ change: (inout WorkItem.Photo) -> Void) {
        draft { for note in $0.new.keys { $0.new[note]?.pictures.change(id, change) } }
        update { notes in
            for index in notes.indices { notes[index].pictures.change(id, change) }
        }
    }

    private func status(of photo: WorkItem.Photo, retry: @escaping @MainActor () -> Void) -> AttachmentStatus {
        switch photo.state {
        case .ready: .ready
        case .uploading: .uploading(nil)
        case .failed: .failed(reason: "無法讀取照片", retry: retry)
        }
    }

    private var sent: WorkItem.Note? { item.notes.first { $0.id == newest } }

    private var answered: Binding<WorkItem.Note?> {
        Binding {
            item.notes.first { $0.id == item.draft.answered }
        } set: { note in
            draft { $0.answered = note?.id }
        }
    }

    private func draft(_ change: (inout WorkItem.Draft) -> Void) {
        store.update(item.id) { change(&$0.draft) }
    }

    /// Each comment, and with it the replies.
    private var threads: [[WorkItem.Note]] {
        item.notes.reduce(into: []) { threads, note in
            if note.isReply, let last = threads.indices.last {
                threads[last].append(note)
            } else {
                threads.append([note])
            }
        }
    }

    private func comment<Actions: View>(
        _ note: WorkItem.Note, @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) -> some View {
        Comment(note.text, by: note.author.item, at: note.date, status: status(of: note), actions: actions) {
            if !note.pictures.isEmpty {
                AttachmentGrid {
                    ForEach(note.pictures) { photo in
                        AttachmentThumbnail(
                            photo.name, status: status(of: photo) { send(note.id) }, open: { preview = photo.file }
                        ) {
                            WorkPicture(photo: photo).aspectRatio(photo.proportions, contentMode: .fill)
                        }
                    }
                }
            }
        }
    }

    private func row(_ note: WorkItem.Note) -> some View {
        comment(note) {
            actions(for: note)
        }
        .disabled(item.draft.edited != nil && item.draft.edited != note.id)
        .confirmationDialog(
            "要刪除這則留言嗎？",
            isPresented: Binding { deleted == note.id } set: { if !$0 { deleted = nil } },
            titleVisibility: .visible
        ) {
            Button("刪除", role: .destructive) {
                withAnimation { delete(note) }
            }
        } message: {
            // As in Pages, a comment takes its replies with it, and a reply goes alone.
            let replies = lost(with: note).count - 1
            Text(replies > 0 ? "下面的\(replies)則回覆也會刪除。此動作無法還原。" : "此動作無法還原。")
        }
    }

    private func status(of note: WorkItem.Note) -> CommentStatus {
        let earlier = note.earlier.map { AttributedString($0) }
        if note.id == item.draft.edited {
            let words = Binding { item.draft.newWords } set: { words in draft { $0.newWords = words } }
            return .editing(words, earlier: earlier, send: saveEdit) { draft { $0.edited = nil } }
        }
        return switch note.state {
        case .sent: earlier.isEmpty ? .posted : .edited(earlier: earlier)
        case .sending: .sending
        case .failed: .failed { send(note.id) }
        }
    }

    @ViewBuilder
    private func actions(for note: WorkItem.Note) -> some View {
        if !store.canEdit {
            EmptyView()
        } else {
            Button("回覆", systemImage: "arrowshape.turn.up.backward") {
                draft {
                    $0.edited = nil
                    $0.answered = note.id
                }
            }
            if note.author == WorkData.me {
                Button("編輯", systemImage: "pencil") {
                    draft {
                        $0.edited = note.id
                        $0.newWords = note.text
                    }
                }
            }
        }
        Button("拷貝", systemImage: "document.on.document") {
            UIPasteboard.general.string = note.text
        }
        if note.author == WorkData.me, store.canEdit {
            Divider()
            Button("刪除", systemImage: "trash", role: .destructive) { deleted = note.id }
        }
    }

    private func saveEdit() {
        let text = item.draft.newWords.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = item.draft.edited
        draft { $0.edited = nil }
        update { notes in
            for index in notes.indices where notes[index].id == id && notes[index].text != text {
                notes[index].earlier.append(notes[index].text)
                notes[index].text = text
            }
        }
    }

    private func submit() {
        let note = WorkItem.Note(
            id: UUID().uuidString, author: WorkData.me, date: store.now,
            text: new.text.trimmingCharacters(in: .whitespacesAndNewlines), state: .sending,
            isReply: item.draft.answered != nil, pictures: new.pictures
        )
        // Every second new comment gets lost on the first try, to show what people see then.
        let isLost = item.notes.count { $0.author == WorkData.me }.isMultiple(of: 2)
        withAnimation { update { $0.insert(note, at: place(for: note, in: $0)) } }
        newest = note.id
        draft {
            $0.new[$0.answered] = nil
            $0.answered = nil
        }
        send(note.id, isLost: isLost)
    }

    /// A reply goes below the replies that are there already, everything else at the end.
    private func place(for note: WorkItem.Note, in notes: [WorkItem.Note]) -> Int {
        guard note.isReply, let index = notes.firstIndex(where: { $0.id == item.draft.answered }) else {
            return notes.endIndex
        }
        return notes[(index + 1)...].firstIndex { !$0.isReply } ?? notes.endIndex
    }

    private func lost(with note: WorkItem.Note) -> [WorkItem.Note] {
        threads.first { $0.first == note } ?? [note]
    }

    private func delete(_ note: WorkItem.Note) {
        let lost = lost(with: note).map(\.id)
        draft {
            if lost.contains($0.edited ?? "") { $0.edited = nil }
            if lost.contains($0.answered ?? "") { $0.answered = nil }
            for note in lost { $0.new[note] = nil }
        }
        withAnimation { update { $0.removeAll { lost.contains($0.id) } } }
    }

    private func send(_ id: WorkItem.Note.ID, isLost: Bool = false) {
        set(id, .sending)
        Task {
            try? await WorkNetwork.wait()
            // It goes with all of its photos, or not at all.
            var isComplete = !isLost
            let photos = store.item(item.id)?.notes.first { $0.id == id }?.pictures ?? []
            for photo in photos where photo.state != .ready { isComplete = await finish(photo) && isComplete }
            set(id, isComplete ? .sent : .failed)
        }
    }

    private func set(_ id: WorkItem.Note.ID, _ state: WorkItem.Note.State) {
        update { notes in
            for index in notes.indices where notes[index].id == id { notes[index].state = state }
        }
    }

    private func update(_ change: (inout [WorkItem.Note]) -> Void) {
        store.update(item.id) { change(&$0.notes) }
    }
}
