import QtTest
import "../FaceState.js" as FaceState

TestCase {
  name: "OrbitalLockFaceState"

  function test_normalize() {
    compare(FaceState.normalize("idle"), "idle")
    compare(FaceState.normalize("scanning"), "scanning")
    compare(FaceState.normalize("success"), "success")
    compare(FaceState.normalize("attention"), "attention")
    compare(FaceState.normalize("fail"), "failure")
    compare(FaceState.normalize("failure"), "failure")
    compare(FaceState.normalize("locked-out"), "unavailable")
    compare(FaceState.normalize("unavailable not-enrolled"), "unavailable")
    compare(FaceState.normalize("nonsense"), "idle")
  }

  function test_hints() {
    compare(FaceState.hint("idle", ""), "")
    compare(FaceState.hint("scanning", ""), "LOOK AT THE SCREEN")
    compare(FaceState.hint("attention", ""), "OPEN YOUR EYES AND LOOK AT THE SCREEN")
    compare(FaceState.hint("scanning", "turn-left"), "← TURN YOUR HEAD LEFT")
    compare(FaceState.hint("scanning", "turn-right"), "TURN YOUR HEAD RIGHT →")
    compare(FaceState.hint("attention", "turn-back"), "FACE THE CAMERA AGAIN")
    compare(FaceState.hint("scanning", "<img src=x>"), "LOOK AT THE SCREEN")
  }

  function test_visibility() {
    verify(FaceState.indicatorVisible(true, "idle"))
    verify(FaceState.indicatorVisible(true, "scanning"))
    verify(FaceState.indicatorVisible(true, "failure"))
    verify(FaceState.indicatorVisible(true, "success"))
    verify(!FaceState.indicatorVisible(true, "unavailable"))
    verify(!FaceState.indicatorVisible(false, "idle"))
    verify(FaceState.indicatorVisible(false, "success"))
  }

  function test_hint_visibility() {
    verify(!FaceState.hintVisible("idle", ""))
    verify(!FaceState.hintVisible("failure", ""))
    verify(FaceState.hintVisible("scanning", ""))
    verify(FaceState.hintVisible("idle", "turn-left"))
  }
}
