import Foundation

struct User: Codable, Equatable {
    let id: Int
    let name: String
    let email: String
    let role: String

    var isStaff: Bool { role == "staff" }
    var initials: String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}

struct AuthResponse: Decodable {
    let token: String
    let user: User
}

struct MeResponse: Decodable {
    struct Stats: Decodable { let tickets: Int; let attended: Int }
    let user: User
    let stats: Stats
}

struct MyTicketRef: Decodable, Hashable {
    let code: String
    let status: String
}

struct Event: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let category: String
    let description: String
    let speaker: String
    let speakerTitle: String
    let venue: String
    let address: String
    let city: String
    let latitude: Double?
    let longitude: Double?
    let startsAt: Date
    let endsAt: Date
    let capacity: Int
    let registered: Int
    let seatsLeft: Int
    let price: Int
    let coverColor: String
    let myStatus: String?
    let myTicket: MyTicketRef?

    var isFree: Bool { price == 0 }
    var isFull: Bool { seatsLeft == 0 }
    var hasEnded: Bool { endsAt < .now }
    var isToday: Bool { Calendar.current.isDateInToday(startsAt) }
    var fillRatio: Double { capacity == 0 ? 0 : Double(registered) / Double(capacity) }
}

struct EventList: Decodable {
    let categories: [String]
    let data: [Event]
}

struct DataEnvelope<T: Decodable>: Decodable {
    let data: T
}

struct TicketEvent: Decodable, Hashable {
    let id: Int
    let title: String
    let category: String
    let venue: String
    let address: String
    let city: String
    let startsAt: Date
    let endsAt: Date
    let speaker: String
    let coverColor: String
    let price: Int
}

struct Ticket: Decodable, Identifiable, Hashable {
    let code: String
    let status: String
    let qr: String?
    let checkedInAt: Date?
    let createdAt: Date
    let event: TicketEvent

    var id: String { code }
    var isUpcoming: Bool { event.endsAt >= .now }
    var isCancelled: Bool { status == "cancelled" }
    var isCheckedIn: Bool { status == "checked_in" }
}

struct StaffEvent: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let venue: String
    let startsAt: Date
    let endsAt: Date
    let capacity: Int
    let coverColor: String
    let registered: Int
    let checkedIn: Int

    var isToday: Bool { Calendar.current.isDateInToday(startsAt) }
}

struct Attendee: Decodable, Identifiable, Hashable {
    let code: String
    let status: String
    let checkedInAt: Date?
    let name: String
    let email: String
    var id: String { code }
}

struct CheckInResponse: Decodable {
    struct Person: Decodable { let name: String; let email: String }
    struct Counts: Decodable { let registered: Int; let checkedIn: Int }
    let result: String          // "ok" or "already"
    let message: String
    let attendee: Person
    let code: String
    let checkedInAt: Date?
    let counts: Counts
}
