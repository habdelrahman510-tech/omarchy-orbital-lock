import QtTest
import "../Lockout.js" as Lockout

TestCase {
  name: "OrbitalLockLockout"

  function test_escalating_minutes() {
    compare(Lockout.minutesForAttempts(0), 0)
    compare(Lockout.minutesForAttempts(4), 0)
    compare(Lockout.minutesForAttempts(5), 5)
    compare(Lockout.minutesForAttempts(6), 0)
    compare(Lockout.minutesForAttempts(10), 10)
    compare(Lockout.minutesForAttempts(15), 15)
    compare(Lockout.minutesForAttempts(20), 20)
  }

  function test_countdown_format() {
    compare(Lockout.formatTime(300), "5:00")
    compare(Lockout.formatTime(600), "10:00")
    compare(Lockout.formatTime(65), "1:05")
    compare(Lockout.formatTime(0), "0:00")
  }
}
