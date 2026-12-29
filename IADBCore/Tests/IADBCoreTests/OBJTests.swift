import Foundation
import Testing
@testable import IADBCore

@Test func readsOBJFacesAsTriangles() {
    let text = """
    mtllib ignored.mtl
    v 0 0 0
    v 1 0 0
    v 1 1 0
    v 0 1 0
    vt 0 0
    vt 1 1
    f 1/1 2/2/9 3 -1//2
    f 1 2 99
    """
    let mesh = OBJ.mesh(Data(text.utf8))
    #expect(mesh.points == [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0)])
    #expect(mesh.places.count == 6)
    #expect(mesh.places[1] == SIMD2(1, 1))
    #expect(OBJ.mesh(Data()).points.isEmpty)
}
