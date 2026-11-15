import Testing
@testable import Unreel

// The Screen Time selection protection needs (owner, build 90): exactly one app, Instagram, and no
// categories. A website picked with it is accepted, never required: the picker lists only websites in
// Screen Time's history, and the web filter blocks instagram.com by name anyway.
struct ProtectionSetupTests {
    @Test func oneApp() {
        #expect(Protection.isSetUp(isApproved: true, apps: 1, categories: 0, websites: 0))
    }

    @Test func appAndWebsite() {
        #expect(Protection.isSetUp(isApproved: true, apps: 1, categories: 0, websites: 1))
    }

    @Test func categories() {
        #expect(!Protection.isSetUp(isApproved: true, apps: 1, categories: 1, websites: 0))
        #expect(!Protection.isSetUp(isApproved: true, apps: 0, categories: 2, websites: 1))
    }

    @Test func twoApps() {
        #expect(!Protection.isSetUp(isApproved: true, apps: 2, categories: 0, websites: 1))
    }

    @Test func nothingSelected() {
        #expect(!Protection.isSetUp(isApproved: true, apps: 0, categories: 0, websites: 0))
        // A website alone isn't Instagram the app.
        #expect(!Protection.isSetUp(isApproved: true, apps: 0, categories: 0, websites: 1))
    }

    // Set up without the Instagram app (owner, 2026-11-15): no app is right, and categories still aren't.
    @Test func withoutApp() {
        #expect(Protection.isSetUp(isApproved: true, apps: 0, categories: 0, websites: 0, withoutApp: true))
        #expect(Protection.isSetUp(isApproved: true, apps: 1, categories: 0, websites: 0, withoutApp: true))
        #expect(!Protection.isSetUp(isApproved: true, apps: 0, categories: 1, websites: 0, withoutApp: true))
        #expect(!Protection.isSetUp(isApproved: false, apps: 0, categories: 0, websites: 0, withoutApp: true))
    }

    @Test func screenTimeNotAllowed() {
        #expect(!Protection.isSetUp(isApproved: false, apps: 1, categories: 0, websites: 0))
    }
}
