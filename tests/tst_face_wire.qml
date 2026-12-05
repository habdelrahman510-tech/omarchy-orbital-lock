import QtTest
import "../FaceWire.js" as FaceWire

TestCase {
  name: "OrbitalLockFaceWire"

  function test_requests() {
    compare(FaceWire.verifyRequest("dog", "omafaze-lock"), "VERIFY dog omafaze-lock\n")
    compare(FaceWire.metaRequest("dog"), "META dog\n")
    compare(FaceWire.resetRequest(), "RESET\n")
  }

  function test_status_and_result_lines() {
    var scanning = FaceWire.parse("STATUS scanning")
    compare(scanning.kind, "status")
    compare(scanning.token, "scanning")

    var turn = FaceWire.parse("STATUS turn-left")
    compare(turn.kind, "status")
    compare(turn.token, "turn-left")

    var ok = FaceWire.parse("RESULT ok")
    compare(ok.kind, "result")
    compare(ok.word, "ok")

    var unavailable = FaceWire.parse("RESULT unavailable scanner")
    compare(unavailable.kind, "result")
    compare(unavailable.word, "unavailable")
  }

  function test_meta_line() {
    var two = FaceWire.parse("META {\"appearances\":[{},{}],\"lockedOut\":false}")
    compare(two.kind, "meta")
    compare(two.appearances, 2)
    compare(two.lockedOut, false)

    var none = FaceWire.parse("META {\"appearances\":[]}")
    compare(none.appearances, 0)

    var paused = FaceWire.parse("META {\"appearances\":[{}],\"lockedOut\":true}")
    compare(paused.lockedOut, true)

    var broken = FaceWire.parse("META not-json")
    compare(broken.appearances, 0)
  }

  function test_rejects_noise() {
    compare(FaceWire.parse(""), null)
    compare(FaceWire.parse("   "), null)
    compare(FaceWire.parse("SCANNING"), null)
    compare(FaceWire.parse("RESULT"), null)
    compare(FaceWire.parse("STATUS"), null)

    var error = FaceWire.parse("error bad-request")
    compare(error.kind, "error")
    compare(error.word, "bad-request")
  }
}
