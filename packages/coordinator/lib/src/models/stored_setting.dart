/// A setting that the operator changed while the coordinator was running.
class StoredSetting {
  const StoredSetting(this.value, this.revision);

  /// Null when the operator went back to the environment's value.
  final String? value;

  /// Goes up by one with every change.
  final int revision;
}
