import LiquidGlassMaterialKit
import SwiftUI

struct Mail: Identifiable {
    let id: Int
    let sender: String
    let subject: String
    let preview: String
    let time: String
    var pictures: [String] = []
    var isUnread = false
    var isStarred = false

    static let samples = [
        Mail(id: 0, sender: "Mira", subject: "Photos from the lake", preview: "The light on the second morning was unreal. Picked my favorites:", time: "9:41", pictures: ["moraine", "dusk", "lofoten"], isUnread: true, isStarred: true),
        Mail(id: 1, sender: "Studio Kiln", subject: "Cover art, round two", preview: "Four directions this time. The warm one gets my vote.", time: "9:12", pictures: ["cover1", "cover3", "cover2"], isUnread: true),
        Mail(id: 2, sender: "Jonas", subject: "Dinner on Friday?", preview: "The new place by the harbour finally has a table free.", time: "8:30"),
        Mail(id: 3, sender: "Trailhead", subject: "Your route is ready", preview: "14 km, 620 m of climbing and three good spots for lunch.", time: "Yesterday", pictures: ["dawn", "lofoten"], isStarred: true),
        Mail(id: 4, sender: "Ada", subject: "Notes from today", preview: "Short version: we ship on Tuesday, and the FAB stays.", time: "Yesterday", isUnread: true),
        Mail(id: 5, sender: "Low Harbour", subject: "New single out now", preview: "Tidewater is here. Turn it up and tell us what you think.", time: "Mon", pictures: ["cover2", "cover4"]),
        Mail(id: 6, sender: "Leo", subject: "Keys", preview: "Left them with the neighbour on the second floor.", time: "Mon"),
        Mail(id: 7, sender: "Library", subject: "Two books are waiting", preview: "We'll hold them at the front desk until Saturday.", time: "Sun", isStarred: true),
        Mail(id: 8, sender: "Noor", subject: "Re: Moving day", preview: "I can bring the van at ten. Coffee is on you.", time: "Sun"),
        Mail(id: 9, sender: "Glasshouse", subject: "Tour dates", preview: "Eleven cities this spring, starting up north.", time: "Sat", pictures: ["cover4", "dusk"]),
    ]
}

@MainActor
@Observable
final class Inbox {
    var mails = Mail.samples
    var filter = 0
    var query = ""

    static let filters = ["All", "Unread", "Starred"]

    var visible: [Mail] {
        mails.filter { mail in
            (filter == 0 || (filter == 1 ? mail.isUnread : mail.isStarred))
                && (query.isEmpty || "\(mail.sender) \(mail.subject) \(mail.preview)".localizedCaseInsensitiveContains(query))
        }
    }

    func toggleRead(_ id: Int) { change(id) { $0.isUnread.toggle() } }
    func toggleStar(_ id: Int) { change(id) { $0.isStarred.toggle() } }
    func markAllRead() { for index in mails.indices { mails[index].isUnread = false } }

    private func change(_ id: Int, _ edit: (inout Mail) -> Void) {
        guard let index = mails.firstIndex(where: { $0.id == id }) else { return }
        edit(&mails[index])
    }
}

/// The list the glass floats over. It scrolls, so it goes in a
/// `GlassScrollView`.
struct InboxBackdrop: View {
    let inbox: Inbox
    @Environment(\.materialColors) private var colors

    var body: some View {
        GlassScrollView(background: colors.surface.color) {
            VStack(alignment: .leading, spacing: 0) {
                if inbox.visible.isEmpty {
                    Text("Nothing here. Try another filter.")
                        .materialTextStyle(\.bodyLarge)
                        .foregroundStyle(colors.onSurfaceVariant.color)
                        .padding(20)
                }
                ForEach(inbox.visible) { MailRow(mail: $0, inbox: inbox) }
            }
            .frame(maxWidth: 720)
            .padding(.top, 128)
            .padding(.bottom, 180)
        }
    }
}

private struct MailRow: View {
    let mail: Mail
    let inbox: Inbox
    @Environment(\.materialColors) private var colors

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(mail.sender.prefix(1))
                .materialTextStyle(\.titleMediumEmphasized)
                .foregroundStyle(badge.content.color)
                .frame(width: 44, height: 44)
                .background(badge.fill.color, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    if mail.isUnread { Circle().fill(colors.primary.color).frame(width: 8, height: 8) }
                    Text(mail.sender).materialTextStyle(mail.isUnread ? \.titleMediumEmphasized : \.titleMedium)
                    Spacer(minLength: 8)
                    Text(mail.time).materialTextStyle(\.labelMedium).foregroundStyle(colors.onSurfaceVariant.color)
                }
                Text(mail.subject).materialTextStyle(mail.isUnread ? \.bodyLargeEmphasized : \.bodyLarge)
                Text(mail.preview)
                    .materialTextStyle(\.bodyMedium)
                    .foregroundStyle(colors.onSurfaceVariant.color)
                    .lineLimit(2)
                if !mail.pictures.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(mail.pictures, id: \.self) { Thumbnail(name: $0) }
                    }
                    .padding(.top, 10)
                }
            }
            .lineLimit(1)
            Button { inbox.toggleStar(mail.id) } label: {
                Image(systemName: mail.isStarred ? "star.fill" : "star")
                    .foregroundStyle((mail.isStarred ? colors.tertiary : colors.outline).color)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(mail.isStarred ? "Remove star" : "Star")
        }
        .foregroundStyle(colors.onSurface.color)
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .onTapGesture { inbox.toggleRead(mail.id) }
        .accessibilityElement(children: .contain)
        .accessibilityValue(mail.isUnread ? "Unread" : "Read")
    }

    private var badge: (fill: MaterialColor, content: MaterialColor) {
        switch mail.id % 3 {
        case 0: (colors.primaryContainer, colors.onPrimaryContainer)
        case 1: (colors.tertiaryContainer, colors.onTertiaryContainer)
        default: (colors.secondaryContainer, colors.onSecondaryContainer)
        }
    }
}

private struct Thumbnail: View {
    let name: String

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .overlay {
                if let image = Art.image(Art.Cut(name: name, pixels: 480)) { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct InboxPage: View {
    @Bindable var inbox: Inbox
    @State private var isMenuOpen = false
    @Environment(\.materialColors) private var colors

    var body: some View {
        ZStack {
            // Keeps the mail from running through the status bar.
            VStack(spacing: 0) {
                Color.clear.frame(height: 0).background(colors.surface.color)
                LinearGradient(
                    colors: [colors.surface.color, colors.surface.opacity(0).color], startPoint: .top, endPoint: .bottom
                )
                .frame(height: 12)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").accessibilityHidden(true)
                    TextField("Search mail", text: $inbox.query)
                        .textFieldStyle(.plain)
                        .materialTextStyle(\.bodyLarge)
                }
                .foregroundStyle(colors.onSurface.color)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .glass(
                    cornerRadius: 22, tint: colors.surfaceContainerHigh.opacity(0.95),
                    appearance: GlassAppearance().sized(for: 44)
                )
                // The settings button is in this corner.
                .padding(.trailing, 52)
                GlassButtonGroup(selection: $inbox.filter, count: Inbox.filters.count, size: .small) { index in
                    Text(Inbox.filters[index])
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // Text runs under these, so they're less clear than elsewhere.
            .glassTintOpacity(0.92)

            GlassFabMenu(
                isExpanded: $isMenuOpen,
                items: [
                    .init("New message", icon: .symbol("square.and.pencil")) { isMenuOpen = false },
                    .init("Scan a document", icon: .symbol("doc.viewfinder")) { isMenuOpen = false },
                    .init("Mark all read", icon: .symbol("envelope.open.fill")) {
                        isMenuOpen = false
                        inbox.markAllRead()
                    },
                ]
            )
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }
}
