import '../../shared/probe/models.dart';

enum GuestSort {
  name,
  cpu,
  memory,
  disk,
  net,
  threads,
  since,
  pid,
  user,
  read,
  write,
  readTotal,
  writeTotal,
  rx,
  tx,
  rxTotal,
  txTotal,
  rxPackets,
  txPackets,
  cpuTime,
  gpu,
  gpuTime,
  power,
  machPorts,
  wakeups,
  compressed,
  awake,
  kind,
}

/// How the guest list is filtered and ordered.
class GuestQuery {
  const GuestQuery({
    this.sort = GuestSort.cpu,
    this.descending = true,
    this.text = '',
    this.onlyMine = false,
  });

  final GuestSort sort;
  final bool descending;

  /// Matches the name, the path or the PID.
  final String text;
  final bool onlyMine;

  GuestQuery copyWith({
    GuestSort? sort,
    bool? descending,
    String? text,
    bool? onlyMine,
  }) => GuestQuery(
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
    text: text ?? this.text,
    onlyMine: onlyMine ?? this.onlyMine,
  );

  /// Clicking a column: the same column flips the order; a new one starts
  /// with the order that is usually wanted (big numbers first, names A→Z).
  GuestQuery toggle(GuestSort column) => column == sort
      ? copyWith(descending: !descending)
      : copyWith(
          sort: column,
          descending: column != GuestSort.name && column != GuestSort.user,
        );

  List<Guest> apply(List<Guest> guests, {required int myUid}) {
    final needle = text.trim().toLowerCase();
    final out = [
      for (final g in guests)
        if ((!onlyMine || g.uid == myUid) && _matches(g, needle)) g,
    ];
    int cmp(Guest a, Guest b) => switch (sort) {
      GuestSort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      GuestSort.cpu => a.cpu.compareTo(b.cpu),
      GuestSort.memory => a.memory.compareTo(b.memory),
      // What cannot be read sorts below what is idle.
      GuestSort.disk => _numbers(a.disk, b.disk),
      GuestSort.net => _numbers(a.net, b.net),
      GuestSort.read => _numbers(a.read, b.read),
      GuestSort.write => _numbers(a.write, b.write),
      GuestSort.readTotal => _numbers(a.readTotal, b.readTotal),
      GuestSort.writeTotal => _numbers(a.writeTotal, b.writeTotal),
      GuestSort.rx => _numbers(a.rx, b.rx),
      GuestSort.tx => _numbers(a.tx, b.tx),
      GuestSort.rxTotal => _numbers(a.rxTotal, b.rxTotal),
      GuestSort.txTotal => _numbers(a.txTotal, b.txTotal),
      GuestSort.rxPackets => _numbers(a.rxPackets, b.rxPackets),
      GuestSort.txPackets => _numbers(a.txPackets, b.txPackets),
      GuestSort.cpuTime => _numbers(a.cpuTime, b.cpuTime),
      GuestSort.gpu => _numbers(a.gpu, b.gpu),
      GuestSort.gpuTime => _numbers(a.gpuTime, b.gpuTime),
      GuestSort.power => _numbers(a.power, b.power),
      GuestSort.machPorts => _numbers(a.machPorts, b.machPorts),
      GuestSort.wakeups => _numbers(a.wakeups, b.wakeups),
      GuestSort.compressed => _numbers(a.compressed, b.compressed),
      GuestSort.awake => _flags(a.keepsAwake, b.keepsAwake),
      GuestSort.kind => _flags(a.translated, b.translated),
      GuestSort.threads => a.threads.compareTo(b.threads),
      // Longest stay = earliest start, so compare the other way round.
      GuestSort.since => (b.started?.millisecondsSinceEpoch ?? 0).compareTo(
        a.started?.millisecondsSinceEpoch ?? 0,
      ),
      GuestSort.pid => a.pid.compareTo(b.pid),
      GuestSort.user => a.user.compareTo(b.user),
    };
    out.sort((a, b) {
      final c = descending ? cmp(b, a) : cmp(a, b);
      return c != 0 ? c : a.pid.compareTo(b.pid);
    });
    return out;
  }

  static int _numbers(num? a, num? b) => (a ?? -1).compareTo(b ?? -1);
  static int _flags(bool a, bool b) => (a ? 1 : 0).compareTo(b ? 1 : 0);

  static bool _matches(Guest g, String needle) {
    if (needle.isEmpty) return true;
    return g.name.toLowerCase().contains(needle) ||
        g.path.toLowerCase().contains(needle) ||
        g.pid.toString() == needle;
  }
}
