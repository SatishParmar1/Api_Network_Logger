/// An error a demo throws on purpose.
///
/// `main.dart` logs it like any other crash, but does not report it as a real one.
class SimulatedError extends StateError {
  SimulatedError(super.message);
}
