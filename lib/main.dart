import 'package:flutter/material.dart';

import 'alarm_plan.dart';

void main() => runApp(const RiseRelayApp());

const ink = Color(0xFF10131F);
const panel = Color(0xFF1B2030);
const muted = Color(0xFF9CA5B8);
const lime = Color(0xFFD5FA72);
const coral = Color(0xFFFF8B73);

class RiseRelayApp extends StatelessWidget {
  const RiseRelayApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rise Relay',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ink,
      colorScheme: const ColorScheme.dark(primary: lime, surface: panel),
      fontFamily: 'Roboto',
      useMaterial3: true,
    ),
    home: const AlarmHome(),
  );
}

class AlarmHome extends StatefulWidget {
  const AlarmHome({super.key});
  @override
  State<AlarmHome> createState() => _AlarmHomeState();
}

class _AlarmHomeState extends State<AlarmHome> {
  final List<AlarmPlan> _alarms = [
    const AlarmPlan(
      id: 'weekday', label: 'Big day energy', time: TimeOfDay(hour: 6, minute: 0),
      days: {1, 2, 3, 4, 5}, direction: RelayDirection.before,
      intervalMinutes: 5, reminderCount: 3,
    ),
    const AlarmPlan(
      id: 'weekend', label: 'Slow morning', time: TimeOfDay(hour: 8, minute: 30),
      days: {6, 7}, direction: RelayDirection.after,
      intervalMinutes: 10, reminderCount: 2, enabled: false,
    ),
  ];

  Future<void> _addAlarm() async {
    final result = await showModalBottomSheet<AlarmPlan>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (_) => const AlarmEditor(),
    );
    if (result != null) setState(() => _alarms.add(result));
  }

  Future<void> _editAlarm(AlarmPlan alarm) async {
    final result = await showModalBottomSheet<AlarmPlan>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (_) => AlarmEditor(existing: alarm),
    );
    if (result != null) {
      setState(() {
        final index = _alarms.indexWhere((item) => item.id == alarm.id);
        if (index >= 0) _alarms[index] = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _alarms.where((alarm) => alarm.enabled).length;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
              sliver: SliverList.list(children: [
                Row(children: [
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.wb_sunny_rounded, color: ink, size: 24),
                  ),
                  const SizedBox(width: 11),
                  const Text('rise relay', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                  const Spacer(),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.tune_rounded, color: muted), tooltip: 'Settings'),
                ]),
                const SizedBox(height: 33),
                const Text('MAKE MORNINGS\nYOUR THING.', style: TextStyle(fontSize: 37, height: 1.02, fontWeight: FontWeight.w900, letterSpacing: -1.6)),
                const SizedBox(height: 12),
                const Text('A little nudge, then another. You’ve got this.', style: TextStyle(color: muted, fontSize: 15)),
                const SizedBox(height: 23),
                _NextUpCard(alarms: _alarms),
                const SizedBox(height: 27),
                Row(children: [
                  const Text('YOUR RELAYS', style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                  const SizedBox(width: 9),
                  _CountPill('$enabled on'),
                  const Spacer(),
                  TextButton.icon(onPressed: _addAlarm, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('New alarm'), style: TextButton.styleFrom(foregroundColor: lime)),
                ]),
                const SizedBox(height: 3),
                if (_alarms.isEmpty)
                  const _EmptyState()
                else
                  ..._alarms.map((alarm) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AlarmCard(
                      alarm: alarm,
                      onTap: () => _editAlarm(alarm),
                      onChanged: (value) => setState(() {
                        final index = _alarms.indexWhere((item) => item.id == alarm.id);
                        _alarms[index] = alarm.copyWith(enabled: value);
                      }),
                    ),
                  )),
                const SizedBox(height: 10),
                const Center(child: Text('Small steps. Big wake-up.', style: TextStyle(color: Color(0xFF697187), fontSize: 12))),
              ]),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addAlarm,
        backgroundColor: lime,
        foregroundColor: ink,
        child: const Icon(Icons.add_rounded, size: 29),
      ),
    );
  }
}

class _NextUpCard extends StatelessWidget {
  const _NextUpCard({required this.alarms});
  final List<AlarmPlan> alarms;

  @override
  Widget build(BuildContext context) {
    final active = alarms.where((alarm) => alarm.enabled).toList();
    final next = active.isEmpty ? null : active.first;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF27313D), Color(0xFF222838)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: Colors.white.withOpacity(.06)),
      ),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('NEXT UP', style: TextStyle(color: lime, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 7),
          Text(next == null ? 'All clear' : formatTime(next.time), style: const TextStyle(fontSize: 31, fontWeight: FontWeight.w800, letterSpacing: -1)),
          const SizedBox(height: 3),
          Text(next == null ? 'Add a relay when you’re ready.' : '${next.label} · ${describeDays(next.days)}', style: const TextStyle(color: muted, fontSize: 13), overflow: TextOverflow.ellipsis),
        ])),
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(color: lime.withOpacity(.12), shape: BoxShape.circle),
          child: const Icon(Icons.bolt_rounded, color: lime, size: 29),
        ),
      ]),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({required this.alarm, required this.onTap, required this.onChanged});
  final AlarmPlan alarm;
  final VoidCallback onTap;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final sequence = buildRelaySequence(mainTime: alarm.time, direction: alarm.direction, intervalMinutes: alarm.intervalMinutes, reminderCount: alarm.reminderCount);
    final sideCount = sequence.length - 1;
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20), onTap: onTap,
        child: Padding(padding: const EdgeInsets.fromLTRB(17, 15, 11, 15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(formatTime(alarm.time), style: TextStyle(fontSize: 30, height: 1.1, fontWeight: FontWeight.w800, color: alarm.enabled ? Colors.white : muted, letterSpacing: -1)),
              const SizedBox(height: 4),
              Text('${alarm.label}  ·  ${describeDays(alarm.days)}', style: const TextStyle(color: muted, fontSize: 12), overflow: TextOverflow.ellipsis),
            ])),
            Switch(value: alarm.enabled, onChanged: onChanged, activeColor: lime),
          ]),
          const SizedBox(height: 13),
          Row(children: [
            Icon(Icons.loop_rounded, size: 15, color: alarm.enabled ? coral : muted),
            const SizedBox(width: 6),
            Text('$sideCount ${sideCount == 1 ? 'extra alarm' : 'extra alarms'} · every ${alarm.intervalMinutes} min', style: const TextStyle(color: muted, fontSize: 12)),
            const Spacer(),
            const Icon(Icons.chevron_right_rounded, size: 18, color: muted),
          ]),
          const SizedBox(height: 13),
          _SequenceStrip(sequence: sequence, enabled: alarm.enabled),
        ])),
      ),
    );
  }
}

class _SequenceStrip extends StatelessWidget {
  const _SequenceStrip({required this.sequence, required this.enabled});
  final List<RelayMoment> sequence;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(children: sequence.asMap().entries.map((entry) {
      final moment = entry.value;
      final color = moment.isMain ? lime : (enabled ? const Color(0xFFB9C1D1) : muted);
      return Row(mainAxisSize: MainAxisSize.min, children: [
        if (entry.key > 0) Container(width: 13, height: 1, color: const Color(0xFF465064)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(color: moment.isMain ? lime.withOpacity(.12) : const Color(0xFF252B3B), borderRadius: BorderRadius.circular(9)),
          child: Text(formatTime(moment.time), style: TextStyle(color: color, fontSize: 11, fontWeight: moment.isMain ? FontWeight.w800 : FontWeight.w600)),
        ),
      ]);
    }).toList()),
  );
}

class _CountPill extends StatelessWidget {
  const _CountPill(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: lime.withOpacity(.12), borderRadius: BorderRadius.circular(20)), child: Text(label, style: const TextStyle(color: lime, fontSize: 10, fontWeight: FontWeight.w700)));
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => Container(width: double.infinity, padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)), child: const Text('No alarms yet. Tap + to build your first relay.', style: TextStyle(color: muted)));
}

class AlarmEditor extends StatefulWidget {
  const AlarmEditor({super.key, this.existing});
  final AlarmPlan? existing;
  @override
  State<AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<AlarmEditor> {
  late TimeOfDay _time;
  late Set<int> _days;
  late RelayDirection _direction;
  late int _interval;
  late int _count;
  late final TextEditingController _label;

  @override
  void initState() {
    super.initState();
    final alarm = widget.existing;
    _time = alarm?.time ?? const TimeOfDay(hour: 6, minute: 0);
    _days = {...?alarm?.days};
    _direction = alarm?.direction ?? RelayDirection.before;
    _interval = alarm?.intervalMinutes ?? 5;
    _count = alarm?.reminderCount ?? 3;
    _label = TextEditingController(text: alarm?.label ?? 'Fresh start');
  }

  @override
  void dispose() { _label.dispose(); super.dispose(); }

  Future<void> _pickTime() async {
    final chosen = await showTimePicker(context: context, initialTime: _time);
    if (chosen != null) setState(() => _time = chosen);
  }

  void _save() {
    final alarm = AlarmPlan(
      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      label: _label.text.trim().isEmpty ? 'Wake up' : _label.text.trim(),
      time: _time, days: _days, direction: _direction,
      intervalMinutes: _interval, reminderCount: _count,
      enabled: widget.existing?.enabled ?? true,
    );
    Navigator.pop(context, alarm);
  }

  @override
  Widget build(BuildContext context) {
    final sequence = buildRelaySequence(mainTime: _time, direction: _direction, intervalMinutes: _interval, reminderCount: _count);
    return SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 18),
      child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFF596174), borderRadius: BorderRadius.circular(4)))),
        const SizedBox(height: 20),
        Row(children: [Expanded(child: Text(widget.existing == null ? 'Build a relay' : 'Tune your relay', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: muted))]),
        const SizedBox(height: 14),
        InkWell(
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Icon(Icons.alarm_rounded, color: lime, size: 26),
              const SizedBox(width: 12),
              Expanded(child: Text(formatTime(_time), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800))),
              const Text('CHANGE', style: TextStyle(color: lime, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ]),
          ),
        ),
        const SizedBox(height: 15),
        TextField(controller: _label, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Give it a name', prefixIcon: Icon(Icons.edit_note_rounded), filled: true, fillColor: ink, border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(15))))),
        const SizedBox(height: 18),
        const _SectionLabel('REPEAT'),
        const SizedBox(height: 9),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(7, (index) {
          final day = index + 1;
          final selected = _days.contains(day);
          return GestureDetector(onTap: () => setState(() => selected ? _days.remove(day) : _days.add(day)), child: AnimatedContainer(duration: const Duration(milliseconds: 160), width: 39, height: 39, alignment: Alignment.center, decoration: BoxDecoration(color: selected ? lime : ink, shape: BoxShape.circle), child: Text(weekdayLabels[index], style: TextStyle(color: selected ? ink : muted, fontWeight: FontWeight.w800))));
        })),
        const SizedBox(height: 19),
        const _SectionLabel('EXTRA NUDGES'),
        const SizedBox(height: 9),
        SegmentedButton<RelayDirection>(
          segments: const [
            ButtonSegment(value: RelayDirection.before, label: Text('Before'), icon: Icon(Icons.south_west_rounded, size: 16)),
            ButtonSegment(value: RelayDirection.after, label: Text('After'), icon: Icon(Icons.north_east_rounded, size: 16)),
            ButtonSegment(value: RelayDirection.both, label: Text('Both'), icon: Icon(Icons.compare_arrows_rounded, size: 16)),
          ],
          selected: {_direction},
          onSelectionChanged: (selection) => setState(() => _direction = selection.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 13),
        Row(children: [
          Expanded(child: _StepperTile(label: 'GAP', value: '$_interval min', onMinus: _interval > 1 ? () => setState(() => _interval--) : null, onPlus: _interval < 120 ? () => setState(() => _interval++) : null)),
          const SizedBox(width: 10),
          Expanded(child: _StepperTile(label: 'NUDGES / SIDE', value: '$_count', onMinus: _count > 1 ? () => setState(() => _count--) : null, onPlus: _count < 6 ? () => setState(() => _count++) : null)),
        ]),
        const SizedBox(height: 15),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(15)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('YOUR SEQUENCE', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1)), const SizedBox(height: 10), _SequenceStrip(sequence: sequence, enabled: true)])),
        const SizedBox(height: 17),
        SizedBox(width: double.infinity, height: 52, child: FilledButton(onPressed: _save, style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: Text(widget.existing == null ? 'Save this relay' : 'Save changes', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)))),
      ])),
    ));
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Text(label, style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3));
}

class _StepperTile extends StatelessWidget {
  const _StepperTile({required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.fromLTRB(12, 10, 6, 8), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(15)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8)), Row(children: [Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)), const Spacer(), IconButton(visualDensity: VisualDensity.compact, onPressed: onMinus, icon: const Icon(Icons.remove_circle_outline_rounded, size: 19)), IconButton(visualDensity: VisualDensity.compact, onPressed: onPlus, icon: const Icon(Icons.add_circle_outline_rounded, size: 19, color: lime))]) ]));
}
