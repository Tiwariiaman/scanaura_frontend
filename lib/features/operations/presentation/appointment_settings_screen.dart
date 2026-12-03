
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../data/operations_repository.dart';

class AppointmentSettingsScreen extends ConsumerStatefulWidget {
  const AppointmentSettingsScreen({super.key});

  @override
  ConsumerState<AppointmentSettingsScreen> createState() =>
      _AppointmentSettingsScreenState();
}

class _AppointmentSettingsScreenState
    extends ConsumerState<AppointmentSettingsScreen> {
  late OperationsRepository repo;

  final List<String> days = const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  int day = 1;
  bool enabled = true;

  TimeOfDay open = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay close = const TimeOfDay(hour: 18, minute: 0);

  final TextEditingController duration =
  TextEditingController(text: '30');

  final TextEditingController capacity =
  TextEditingController(text: '1');

  bool saving = false;

  @override
  void initState() {
    super.initState();

    repo = OperationsRepository(
      ref.read(apiClientProvider),
    );
  }

  String fmt(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}:00';
  }

  Future<void> pick(bool isOpen) async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: isOpen ? open : close,
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      if (isOpen) {
        open = selectedTime;
      } else {
        close = selectedTime;
      }
    });
  }

  Future<void> save() async {
    final slotDuration = int.tryParse(duration.text.trim());
    final maxBookings = int.tryParse(capacity.text.trim());

    if (slotDuration == null || slotDuration <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid slot interval in minutes'),
        ),
      );
      return;
    }

    if (maxBookings == null || maxBookings <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid maximum booking capacity'),
        ),
      );
      return;
    }

    if (open.hour * 60 + open.minute >=
        close.hour * 60 + close.minute) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Closing time must be after opening time'),
        ),
      );
      return;
    }

    setState(() {
      saving = true;
    });

    try {
      await repo.saveAppointmentSettings({
        'dayOfWeek': day,
        'enabled': enabled,
        'openTime': fmt(open),
        'closeTime': fmt(close),
        'slotDurationMinutes': slotDuration,
        'maxPerSlot': maxBookings,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Schedule saved successfully'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to save schedule: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointment Availability'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            value: day,
            decoration: const InputDecoration(
              labelText: 'Day',
              border: OutlineInputBorder(),
            ),
            items: List.generate(
              7,
                  (index) => DropdownMenuItem<int>(
                value: index + 1,
                child: Text(days[index]),
              ),
            ),
            onChanged: (value) {
              setState(() {
                day = value ?? 1;
              });
            },
          ),

          const SizedBox(height: 12),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: enabled,
            onChanged: (value) {
              setState(() {
                enabled = value;
              });
            },
            title: const Text('Accept appointment requests'),
            subtitle: Text(
              enabled
                  ? 'Appointments are enabled for this day'
                  : 'Appointments are disabled for this day',
            ),
          ),

          const Divider(height: 24),

          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Opening Time'),
            subtitle: Text(open.format(context)),
            trailing: TextButton(
              onPressed: () => pick(true),
              child: const Text('Change'),
            ),
          ),

          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Closing Time'),
            subtitle: Text(close.format(context)),
            trailing: TextButton(
              onPressed: () => pick(false),
              child: const Text('Change'),
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: duration,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Slot Interval (minutes)',
              hintText: 'Example: 30',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 16),

          TextField(
            controller: capacity,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Maximum Bookings Per Slot',
              hintText: 'Example: 1',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 24),

          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: saving ? null : save,
              child: saving
                  ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
                  : const Text('Save Schedule'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    duration.dispose();
    capacity.dispose();
    super.dispose();
  }
}
