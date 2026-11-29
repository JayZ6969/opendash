import 'dart:typed_data';

/// CAN frame ids that carry the scooter's identifiers or a rider secret.
/// The whole-bus recorders ([BusLog], [RawRecorder]) mask the eight data
/// bytes of these frames before anything is written — to the changed-frames
/// file, the bursts and the keyframes — so a plaintext VIN, MAC, serial or
/// passcode never reaches disk. The frame id, length and timing are kept, so
/// the bus shape (which ids at what rate) stays intact; only the payload is
/// zeroed. Readers know a zeroed payload here is policy, not a real zero,
/// because the file header lists these ids under `pii_masked`.
///
/// Confirmed leaked in a real capture before this guard: the VIN on 0x689,
/// battery serials on 0x110, and the BLE MAC on 0x696 and embedded in
/// 0x691. The rest are on the list because the CAN database names them as
/// identifier or passcode frames, even though they did not broadcast
/// during that ride.
///
/// Diagnostic replies (a VIN read by another tool) and free text on ids
/// this list does not name are caught by [BusPrivacy].
///
/// The export scrub (`scripts/raw-recording.py --scrub`) stays as a second
/// line of defence for any text-bearing frame this list does not name.
const Set<int> piiFrameIds = {
  0x689, // Vehicle_VIN_Info — the 17-char VIN, multiplexed
  0xbb1, // Ecos_Vin_Config_Info
  0x110, // Battery_IDs — pack serial strings
  0x696, // BLE_MAC_Address — the head unit's BLE MAC
  0x6bd, // MAC_Address
  0x690, // SOM_BLEto_BCM — BLE pairing, carries the MAC
  0x691, // BCM_BLEto_SOM — BLE pairing, carries the MAC
  0x694, // Hotspot_Passcode
  0x6a9, // Passcode_Cmd_From_BLE — passcode digits
  0x6aa, // ACK_Passcode_Cmd — carries User_ID
  0x6a2, // CommandFromBLE
  0x584, // EV_Identification_1 — EVSE (charger) identity
  0x585, // EV_Identification_2
  0x65c, // the stock dashboard's phone notification text, over numbered frames
};

/// The first line of every whole-bus file.
const piiWarning = 'Raw bus data. Known identifier frames (VIN, MAC, serials, passcode), diagnostic replies '
    'that can carry them and free text are masked at capture; other unclassified frames may still carry '
    'identifiers, so share only with someone you trust, or scrub it first (scripts/raw-recording.py --scrub).';

/// The capture-time guard of the whole-bus recorders, past [piiFrameIds]:
/// one per recorder, since it follows each diagnostic id's ISO-TP state.
///
/// Diagnostic ids ([isDiagnosticId]): another tool on the bus can read the
/// VIN (UDS 0x22 F190) and the ECU answers here. A message whose service is
/// not one OpenDash needs to read ([readableServices]: fault codes 0x19/0x59,
/// negative replies, session control) keeps only its ISO-TP header and
/// service id; its continuation frames keep only their sequence byte. A
/// continuation with no first frame seen is masked too.
///
/// Free text: a frame on any other id whose eight bytes are printable with
/// at least [textLetters] letters or spaces is zeroed, and so is every
/// later frame on that id ([textIds], written once to the file). Telemetry
/// that can look like text (the ids in [_numericIds], from the CAN
/// database and the audit of real captures) is left alone.
class BusPrivacy {
  static const textLetters = 6;

  static const readableServices = {
    0x10, 0x11, 0x14, 0x19, 0x22, 0x28, 0x3E, 0x85, // requests
    0x50, 0x51, 0x54, 0x59, 0x68, 0x7E, 0x7F, 0xC5, // replies
  };

  static const _numericIds = {0x121, 0x150, 0x224, 0x659};

  static bool isDiagnosticId(int id) =>
      (id >= 0x7B0 && id <= 0x7BF) ||
      (id >= 0x7E8 && id <= 0x7EF) ||
      id == 0x786 || id == 0x78E || id == 0x7A6 || id == 0x790 || id == 0x791 || id == 0x79E || id == 0x7C3 || id == 0x7C8 || id == 0x7DF;

  /// For the file header.
  static const diagnosticDescription = 'ids 7b0-7bf 7e8-7ef 791 7c8 786 78e 7a6 790 79e 7c3 7df: zeroed past the '
      'ISO-TP header and service id, unless service 10 11 14 19 22 28 3e 85 50 51 54 59 68 7e 7f c5';

  /// 0 none, 1 readable, 2 masked: the multi-frame message open on an id.
  final _open = Uint8List(0x800);
  final _text = <int>{};
  final textIds = <String>[];

  /// How many leading data bytes of the frame at [b][at..] may be written:
  /// 8 keeps it, 0 zeroes it.
  int keep(int id, List<int> b, int at) {
    if (piiFrameIds.contains(id)) return 0;
    final len = b.length - at;
    if (len <= 0) return 8;
    if (isDiagnosticId(id)) {
      final pci = b[at];
      switch (pci >> 4) {
        case 0:
          _open[id] = 0;
          return len > 1 && readableServices.contains(b[at + 1]) ? 8 : 2;
        case 1:
          final readable = len > 2 && readableServices.contains(b[at + 2]);
          _open[id] = readable ? 1 : 2;
          return readable ? 8 : 3;
        case 2:
          return _open[id] == 1 ? 8 : 1;
        case 3:
          return 8;
        default:
          return 0;
      }
    }
    if (_text.contains(id)) return 0;
    if (len < 8 || _numericIds.contains(id)) return 8;
    var letters = 0;
    for (var k = 0; k < 8; k++) {
      final c = b[at + k];
      if (c == 0x20 || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A)) {
        letters++;
      } else if (k > 0 && c != 0 && (c < 0x20 || c > 0x7E)) {
        // Byte 0 may be a frame index; the rest must all be printable.
        return 8;
      }
    }
    if (letters < textLetters) return 8;
    _text.add(id);
    textIds.add(id.toRadixString(16));
    return 0;
  }

  /// What the file header says about this guard.
  Map<String, Object?> header() => {
        'pii_masked': [for (final id in piiFrameIds) id.toRadixString(16)],
        'pii_masked_uds': diagnosticDescription,
        'pii_text_ids': [...textIds],
      };
}
