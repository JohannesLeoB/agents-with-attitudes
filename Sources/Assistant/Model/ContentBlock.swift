import Estimate
import Foundation
import Hub

public enum ContentBlock: Codable, Sendable, Equatable {
    case text(String)
    case toolUse(id: String, name: String, inputJSON: Data)
    case toolResult(toolUseID: String, summary: String, isError: Bool)
    case toolActivity(label: String, isError: Bool)
    case toolStep(label: String, isError: Bool, seconds: Double?)
    case calendarLink(url: String)
    case contactDraft(ContactDraft)
    case mailDraft(MailDraft)
    case driveFiles([DriveLink])
    case estimate(estimateID: String, projectID: String, minNet: Double, maxNet: Double, midNet: Double,
                  confidence: Double, evidenceCount: Int)
    case estimateBreakdown(estimateID: String, lines: [EstimateBreakdownLine], excludes: [Notice])
    case airtableContactDraft(AirtableContactDraft)
    case taskChangeDraft(ClickUpChangeDraft)
    case appointmentDraft(AppointmentDraft)
    case cartDraft(CartDraft)
    case fileDraft(FileDraft)
    case stockChange(StockChange)
    case proposal(Proposal)
    case toolRunning(label: String)
    case handout(Handout)
    case image(AttachmentRef)
    case document(AttachmentRef)
    case unreadable
    case verbatim(Data)
    case sources([WebSource])
    case answerFile(AnswerFile)
}
