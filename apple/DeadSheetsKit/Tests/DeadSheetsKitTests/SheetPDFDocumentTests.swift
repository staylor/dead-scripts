import CoreGraphics
import Foundation
import Testing

@testable import DeadSheetsKit

struct SheetPDFDocumentTests {
    @Test func `Cropped and rotated pages share a reading width`() throws {
        let sheet = try openFixture()
        // The 80 × 80 crop is followed by a six-point gutter and a rotated 60 × 30 crop fitted to 80 × 40.
        #expect(sheet.size == CGSize(width: 80, height: 126))
    }

    @Test func `Tiles draw the correct side of each page and the gutter`() throws {
        let sheet = try openFixture()
        // Draw a narrow tile spanning both pages, as well as a tile entirely inside the second page.
        let strip = try pixels(in: sheet, from: 30, height: 90)
        #expect(strip[0] == 0)
        #expect(strip[45] == 255)
        #expect((210...225).contains(strip[52]))
        #expect((60...68).contains(strip[60]))
        #expect((162...170).contains(strip[88]))
        #expect(try pixels(in: sheet, from: 115, height: 1) == [strip[85]])
    }

    private func openFixture() throws -> SheetPDFDocument {
        let url = try #require(Bundle.module.url(forResource: "MixedPageSizes", withExtension: "pdf"))
        let pdf = try #require(CGPDFDocument(url as CFURL))
        return try #require(SheetPDFDocument(pdf))
    }

    private func pixels(in sheet: SheetPDFDocument, from y: Int, height: Int) throws -> [UInt8] {
        let context = try #require(
            CGContext(
                data: nil, width: 1, height: height, bitsPerComponent: 8, bytesPerRow: 1,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.translateBy(x: -40, y: CGFloat(height + y))
        context.scaleBy(x: 1, y: -1)
        sheet.draw(in: context)
        let data = try #require(context.data)
        return Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: height))
    }
}
