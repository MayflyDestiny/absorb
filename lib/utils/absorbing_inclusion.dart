bool shouldIncludeBookInAbsorbing({
  required bool isFinished,
  required bool addedAfterFinish,
  bool isActive = false,
  bool keepFinished = false,
}) {
  return !isFinished || addedAfterFinish || isActive || keepFinished;
}
