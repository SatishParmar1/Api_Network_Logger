int _openConsoles = 0;

/// Whether the developer console is on screen. Its taps do not belong in the app's heatmap.
bool get isConsoleOpen => _openConsoles > 0;

void consoleOpened() => _openConsoles++;

void consoleClosed() => _openConsoles--;
