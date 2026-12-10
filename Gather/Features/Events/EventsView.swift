import SwiftUI

struct EventsView: View {
    @Environment(Session.self) private var session
    @State private var events: [Event] = []
    @State private var categories: [String] = ["All"]
    @State private var category = "All"
    @State private var query = ""
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    chips
                    if loading && events.isEmpty {
                        ForEach(0..<3, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 26).fill(Theme.surface).frame(height: 200).redacted(reason: .placeholder)
                        }
                    } else if let error, events.isEmpty {
                        ErrorBanner(message: error) { Task { await load() } }
                    } else if events.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        if let featured = events.first(where: { $0.isToday }) ?? events.first, query.isEmpty, category == "All" {
                            NavigationLink(value: featured) { FeaturedCard(event: featured) }
                                .buttonStyle(.plain)
                        }
                        Text(query.isEmpty ? "Upcoming" : "Results").font(.title3.bold())
                        LazyVStack(spacing: 14) {
                            ForEach(events) { e in
                                NavigationLink(value: e) { EventRow(event: e) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(Theme.bg)
            .searchable(text: $query, prompt: "Search events, speakers…")
            .refreshable { await load() }
            .navigationDestination(for: Event.self) { EventDetailView(eventId: $0.id, preview: $0) }
            .task(id: "\(category)|\(query)|\(session.ticketsVersion)") {
                if !query.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
                await load()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hi, \(session.user?.name.split(separator: " ").first.map(String.init) ?? "there")")
                .foregroundStyle(.secondary)
            Text("Find your next\nevent in Jakarta")
                .font(.system(size: 30, weight: .bold, design: .rounded))
        }
        .padding(.top, 8)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { c in
                    Button {
                        withAnimation(.snappy) { category = c }
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        Label(c, systemImage: c == "All" ? "square.grid.2x2.fill" : symbol(for: c))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(category == c ? Theme.accent : Theme.surface, in: Capsule())
                            .foregroundStyle(category == c ? .white : .secondary)
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let r = try await session.api.events(category: category, query: query)
            withAnimation(.snappy) {
                events = r.data
                categories = r.categories
                error = nil
            }
        } catch is CancellationError {
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct FeaturedCard: View {
    let event: Event
    var body: some View {
        let c = Color(hex: event.coverColor)
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [c, c.opacity(0.55), Theme.bg], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol(for: event.category))
                .font(.system(size: 150, weight: .bold))
                .foregroundStyle(.white.opacity(0.12))
                .rotationEffect(.degrees(-12))
                .offset(x: 170, y: -40)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(event.isToday ? "TODAY" : event.startsAt.weekdayDayMonth.uppercased())
                        .font(.caption.weight(.heavy))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.white.opacity(0.2), in: Capsule())
                    if event.myStatus != nil {
                        Label("Registered", systemImage: "checkmark.seal.fill").font(.caption.weight(.bold))
                    }
                }
                Text(event.title).font(.title2.bold()).multilineTextAlignment(.leading)
                Text("\(event.speaker) · \(event.venue)").font(.subheadline).foregroundStyle(.white.opacity(0.8))
                HStack {
                    Label(event.startsAt.time, systemImage: "clock")
                    Spacer()
                    Text(event.isFree ? "Free" : event.price.rupiah).fontWeight(.bold)
                }
                .font(.subheadline)
            }
            .padding(20)
        }
        .foregroundStyle(.white)
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: c.opacity(0.35), radius: 24, y: 12)
    }
}

struct EventRow: View {
    let event: Event
    var body: some View {
        let c = Color(hex: event.coverColor)
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(event.startsAt.formatted(.dateTime.day())).font(.title2.bold())
                Text(event.startsAt.formatted(.dateTime.month(.abbreviated)).uppercased()).font(.caption.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(width: 62, height: 72)
            .background(c.gradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(event.category.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(c)
                Text(event.title).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text("\(event.startsAt.time) · \(event.venue)").lineLimit(1)
                }
                .font(.caption).foregroundStyle(.secondary)
                SeatsBar(event: event)
            }
            Spacer(minLength: 0)
            if event.myStatus != nil {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.green)
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line))
    }
}

struct SeatsBar: View {
    let event: Event
    var body: some View {
        HStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(color).frame(width: g.size.width * min(1, event.fillRatio))
                }
            }
            .frame(height: 4)
            Text(event.isFull ? "Full" : "\(event.seatsLeft) left")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(event.isFull ? Theme.red : .secondary)
                .fixedSize()
        }
    }
    private var color: Color { event.fillRatio > 0.85 ? Theme.red : (event.fillRatio > 0.6 ? Theme.amber : Theme.green) }
}
