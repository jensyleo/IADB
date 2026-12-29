import Foundation
import Testing
@testable import IADBCore

@Test func readsTextAndBinarySTL() {
    let text = "solid a\nfacet normal 0 0 1\nouter loop\nvertex 0 0 0\nvertex 1 0 0\nvertex 0 1 0\nendloop\nendfacet\nendsolid a\n"
    #expect(STL.triangles(Data(text.utf8)) == [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(0, 1, 0)])

    var binary = Data("solid but binary".utf8)
    binary.append(Data(count: 80 - binary.count))
    withUnsafeBytes(of: UInt32(1)) { binary.append(contentsOf: $0) }
    for value: Float in [0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 2, 0] {
        withUnsafeBytes(of: value) { binary.append(contentsOf: $0) }
    }
    binary.append(Data(count: 2))
    #expect(STL.triangles(binary) == [SIMD3(0, 0, 0), SIMD3(2, 0, 0), SIMD3(0, 2, 0)])
    #expect(STL.triangles(Data()).isEmpty)
}

@Test func sortsModelsByKind() {
    #expect(ModelCategory.of(path: "Chewbacca-Base.STL") == .miniatures)
    #expect(ModelCategory.of(path: "lambda_for_ia.stl") == .vehicles)
    #expect(ModelCategory.of(path: "Escenografía/Bespin/panel.stl") == .scenery)
    #expect(ModelCategory.of(path: "dash board imperial assault.stl") == .other)
    #expect(ModelCategory.of(path: "Scenery/lambda.stl") == .scenery)
}

@Test func modelBoxComesFromItsFolder() {
    #expect(ModelCategory.box(path: "Parts/Core Set/Chewbacca/Body.stl") == "Core Set")
    #expect(ModelCategory.box(path: "Miniatures/Ewok/Core Set.stl") == nil)
    #expect(ModelCategory.of(path: "Bases/Core Set/Han Solo.stl") == .bases)
}
