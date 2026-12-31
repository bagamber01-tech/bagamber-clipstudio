import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Pure Dart FFI Win32 Job Object guard (no custom C++ runner glue required).
/// Attaches child processes so JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE prevents orphans.
class WindowsJobObject {
  WindowsJobObject._(this._jobHandle);

  final HANDLE _jobHandle;

  static const int _killOnJobClose = 0x00002000;
  static const int _limitFlagsOffset = 16;

  /// Creates a kill-on-close job object on Windows; returns null elsewhere.
  static WindowsJobObject? create() {
    if (!Platform.isWindows) return null;
    final created = CreateJobObject(null, null);
    final handle = created.value;
    if (handle.address == 0) return null;

    final infoSize = sizeOf<IntPtr>() == 8 ? 144 : 112;
    final buf = calloc<Uint8>(infoSize);
    try {
      final view = ByteData.sublistView(buf.asTypedList(infoSize));
      view.setUint32(_limitFlagsOffset, _killOnJobClose, Endian.little);
      final updated = SetInformationJobObject(
        handle,
        JobObjectExtendedLimitInformation,
        buf,
        infoSize,
      );
      if (!updated.value) {
        CloseHandle(handle);
        return null;
      }
      return WindowsJobObject._(handle);
    } finally {
      calloc.free(buf);
    }
  }

  /// Assigns a running child process by PID to this job object.
  bool assignPid(int pid) {
    if (!Platform.isWindows || pid <= 0) return false;
    final rights = PROCESS_ACCESS_RIGHTS(PROCESS_SET_QUOTA | PROCESS_TERMINATE);
    final opened = OpenProcess(rights, false, pid);
    final procHandle = opened.value;
    if (procHandle.address == 0) return false;
    try {
      return AssignProcessToJobObject(_jobHandle, procHandle).value;
    } finally {
      CloseHandle(procHandle);
    }
  }

  /// Terminates all processes in this job and closes the handle.
  void terminateAndClose() {
    if (!Platform.isWindows) return;
    TerminateJobObject(_jobHandle, 1);
    CloseHandle(_jobHandle);
  }
}
