enum OAuthScope: String, Sendable {
    case drive = "https://www.googleapis.com/auth/drive"
    case calendarReadonly = "https://www.googleapis.com/auth/calendar.readonly"
    case calendarEvents = "https://www.googleapis.com/auth/calendar.events"
    case gmailModify = "https://www.googleapis.com/auth/gmail.modify"
    case contacts = "https://www.googleapis.com/auth/contacts"
    case directoryReadonly = "https://www.googleapis.com/auth/directory.readonly"
    case userinfoEmail = "https://www.googleapis.com/auth/userinfo.email"
    case userinfoProfile = "https://www.googleapis.com/auth/userinfo.profile"
}
