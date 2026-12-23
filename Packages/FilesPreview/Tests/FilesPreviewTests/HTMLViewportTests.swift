@testable import FilesPreview
import Testing

struct HTMLViewportTests {
    private static let tag = #"<meta name="viewport" content="width=device-width, initial-scale=1">"#

    @Test("A page without a viewport gets one where a head allows it, after any doctype", arguments: [
        ("<!DOCTYPE html><html><head lang=\"en\"><p>", "<!DOCTYPE html><html><head lang=\"en\">\(tag)<p>"),
        ("<!doctype html><html lang=\"en\"><p>", "<!doctype html><html lang=\"en\">\(tag)<p>"),
        ("<!doctype html><header>Hi</header>", "<!doctype html>\(tag)<header>Hi</header>"),
        ("<p>Hi</p>", "\(tag)<p>Hi</p>"),
    ])
    func added(html: String, expected: String) {
        #expect(HTMLViewport.added(to: html) == expected)
    }

    @Test("A page that sets its own viewport stays as it is", arguments: [
        #"<head><meta name="viewport" content="width=600"></head>"#,
        "<head><META content='width=600' NAME='viewport'></head>",
        "<head><meta name=viewport content=x></head>",
    ])
    func kept(html: String) {
        #expect(HTMLViewport.added(to: html) == html)
    }
}
