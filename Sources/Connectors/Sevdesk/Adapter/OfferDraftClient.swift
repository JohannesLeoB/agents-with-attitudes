import Assistant
import Core
import Foundation
import Hub

public struct OfferDraftClient: OfferDraftPort {
    static let draftStatus = 100
    static let fatal: [TenantFinding.Gap] = [.noOffer, .noOfferForNumber, .contactPersonMissing, .addressCountryMissing, .unitsMissing,
                                             .nextNumberUnavailable]

    private let client: SevdeskClient
    private let text: any TextPort
    private let today: @Sendable () -> Date

    public init(credentials: any CredentialsPort, http: any HttpPort, text: any TextPort, today: @escaping @Sendable () -> Date = { Date() }) {
        client = SevdeskClient(credentials: credentials, http: http)
        self.text = text
        self.today = today
    }

    public func save(_ draft: OfferDraft) async throws -> String {
        do {
            let contact = try await contact(draft.customer)
            let tenant = try await client.tenant()
            let gaps = tenant.gaps.filter { Self.fatal.contains($0) }
            let taxRate = tenant.positionTaxRate ?? tenant.template?.taxRate
            guard gaps.isEmpty, let template = tenant.template, let person = template.contactPersonID,
                  let country = template.addressCountryID, let unit = tenant.units.first, let number = tenant.nextNumber,
                  let taxRate else {
                let missing = (gaps.isEmpty ? [.taxRateMissing] : gaps).map { text.text($0.key, $0.arguments) }
                throw PortFailure.failed(text.text("sevdesk.offer.gaps", [missing.joined(separator: " ")]))
            }
            var order: [String: Any] = [
                "objectName": "Order", "mapAll": true, "orderNumber": number, "orderType": SevdeskClient.offerType,
                "contact": ["id": contact, "objectName": "Contact"], "contactPerson": ["id": person, "objectName": "SevUser"],
                "addressCountry": ["id": country, "objectName": "StaticCountry"], "orderDate": Self.day(today()),
                "status": Self.draftStatus, "header": draft.title, "version": 0, "taxRate": taxRate,
                "currency": template.currency ?? "EUR",
            ]
            if let rule = template.taxRuleID {
                order["taxRule"] = ["id": rule, "objectName": "TaxRule"]
            } else {
                order["taxType"] = template.taxType ?? "default"
            }
            let positions: [[String: Any]] = draft.positions.map { position in
                ["objectName": "OrderPos", "mapAll": true, "quantity": 1, "price": position.amountNet, "name": position.label,
                 "unity": ["id": unit.id, "objectName": "Unity"], "taxRate": taxRate]
            }
            let saved = try await client.saveOrder(["order": order, "orderPosSave": positions])
            return text.text("sevdesk.offer.saved", [saved ?? number])
        } catch let failure as SevdeskFailure {
            throw failure == .notConnected ? PortFailure.notConnected : PortFailure.failed(failure.detail)
        }
    }

    private func contact(_ customer: String) async throws -> String {
        var match = try await client.contact(customerNumber: customer)
        if match == .none { match = try await client.contact(name: customer) }
        switch match {
        case .unique(let id, _): return id
        case .none: throw PortFailure.failed(text.text("sevdesk.offer.noContact", [customer]))
        case .contactPersonOnly(let person): throw PortFailure.failed(text.text("sevdesk.offer.personOnly", [person.name ?? customer]))
        case .ambiguous(let candidates):
            throw PortFailure.failed(text.text("sevdesk.offer.manyContacts", [customer, candidates.compactMap(\.name).joined(separator: ", ")]))
        }
    }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
