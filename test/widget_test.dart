import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_reminder_application/app/medicine_reminder_app.dart';
import 'package:medicine_reminder_application/data/medicine_notification_service.dart';
import 'package:medicine_reminder_application/data/medicine_store.dart';
import 'package:medicine_reminder_application/screens/add_medicine_screen.dart';
import 'package:medicine_reminder_application/screens/home_screen.dart';
import 'package:medicine_reminder_application/screens/profile_screen.dart';
import 'package:medicine_reminder_application/screens/reminder_screen.dart';
import 'package:medicine_reminder_application/screens/schedule_screen.dart';
import 'package:medicine_reminder_application/screens/splash_screen.dart';
import 'package:medicine_reminder_application/models/medicine_form_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the medicine reminder splash screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MedicineReminderApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Medicine Reminder'), findsOneWidget);
    expect(find.text('A little reminder. A healthier you.'), findsOneWidget);
  });

  test('medicine notification IDs are stable and distinct per dose', () {
    final morningDose =
        MedicineNotificationService.notificationIdForMedicineDose(
          'medicine-a',
          const TimeOfDay(hour: 8, minute: 0),
        );
    final sameDose = MedicineNotificationService.notificationIdForMedicineDose(
      'medicine-a',
      const TimeOfDay(hour: 8, minute: 0),
    );
    final eveningDose =
        MedicineNotificationService.notificationIdForMedicineDose(
          'medicine-a',
          const TimeOfDay(hour: 20, minute: 0),
        );
    final otherMedicine =
        MedicineNotificationService.notificationIdForMedicineDose(
          'medicine-b',
          const TimeOfDay(hour: 8, minute: 0),
        );

    expect(sameDose, morningDose);
    expect(eveningDose, isNot(morningDose));
    expect(otherMedicine, isNot(morningDose));
  });

  test('legacy medicine with an empty ID uses its fallback ID', () {
    final medicine = MedicineFormData.fromJson({
      'id': '',
      'name': 'Legacy medicine',
      'dosage': '1 tablet',
      'frequency': 'Once daily',
      'reminderTimes': [
        {'hour': 8, 'minute': 0},
      ],
      'notes': '',
    }, fallbackId: 'legacy-0');

    expect(medicine.id, 'legacy-0');
  });

  testWidgets('splash navigates to the home screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MedicineReminderApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Your medicines'), findsOneWidget);
    expect(find.text('No medicines added yet'), findsOneWidget);
    expect(find.text('Vitamin D3'), findsNothing);
  });

  testWidgets('home does not show built-in medicines', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Vitamin C'), findsNothing);
    expect(find.text('Vitamin D3'), findsNothing);
    expect(find.text("Today's schedule"), findsNothing);
    expect(find.text('No medicines added yet'), findsOneWidget);
  });

  testWidgets('Medicine navigation opens the add medicine screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Medicine'));
    await tester.pumpAndSettle();

    expect(find.byType(AddMedicineScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Medicine tab opens add medicine and shows the saved medicine', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.text('Add medicine'), findsNothing);
    await tester.tap(find.text('Medicine'));
    await tester.pumpAndSettle();
    expect(find.byType(AddMedicineScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'New medicine');
    await tester.enterText(find.byType(TextFormField).at(1), '500 mg');
    await tester.ensureVisible(find.text('Save medicine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    expect(find.byType(AddMedicineScreen), findsNothing);
    await tester.scrollUntilVisible(find.text('Your medicines'), 500);
    await tester.pumpAndSettle();
    expect(find.text('Your medicines'), findsOneWidget);
    expect(find.text('New medicine'), findsOneWidget);
    expect(find.text('500 mg · Once daily'), findsOneWidget);

    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsOneWidget);
    expect(find.text('New medicine'), findsOneWidget);
    expect(find.text('500 mg · Once daily'), findsOneWidget);
    expect(find.text('8:00 AM'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(find.text('New medicine'), findsOneWidget);
  });

  testWidgets('Schedule tab shows an empty state without medicines', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();

    expect(find.byType(ScheduleScreen), findsOneWidget);
    expect(find.text('No medicines scheduled yet'), findsOneWidget);
  });

  testWidgets('Home progress total matches the added medicine count', (
    WidgetTester tester,
  ) async {
    final medicines = [
      MedicineFormData(
        id: 'medicine-1',
        name: 'Medicine one',
        dosage: '1 tablet',
        frequency: 'Once daily',
        reminderTimes: [const TimeOfDay(hour: 8, minute: 0)],
        notes: '',
      ),
      MedicineFormData(
        id: 'medicine-2',
        name: 'Medicine two',
        dosage: '1 tablet',
        frequency: 'Once daily',
        reminderTimes: [const TimeOfDay(hour: 12, minute: 0)],
        notes: '',
      ),
      MedicineFormData(
        id: 'medicine-3',
        name: 'Medicine three',
        dosage: '1 tablet',
        frequency: 'Once daily',
        reminderTimes: [const TimeOfDay(hour: 18, minute: 0)],
        notes: '',
      ),
    ];
    final medicineStore = MedicineStore();
    await medicineStore.save(medicines);
    await medicineStore.saveDoseStatus(
      date: DateTime.now(),
      medicineId: medicines.first.doseStatusId(
        medicines.first.reminderTimes.first,
      ),
      status: MedicineDoseStatus.taken,
    );

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('1 of 3 medicines taken'), findsOneWidget);
  });

  testWidgets('Reminder screen saves taken and skipped statuses', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Medicine'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Morning medicine',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '1 tablet');
    await tester.ensureVisible(find.text('Save medicine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    expect(find.text('0 of 1 medicine taken'), findsOneWidget);
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.byType(ReminderScreen), findsOneWidget);

    final medicine = (await MedicineStore().load()).single;
    final doseStatusId = medicine.doseStatusId(medicine.reminderTimes.first);
    await tester.tap(find.byKey(Key('mark-taken-$doseStatusId')));
    await tester.pumpAndSettle();
    expect(find.text('Current status: Taken'), findsOneWidget);

    var statuses = await MedicineStore().loadDoseStatuses(DateTime.now());
    expect(statuses[doseStatusId], MedicineDoseStatus.taken);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 medicine taken'), findsOneWidget);

    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('mark-skipped-$doseStatusId')));
    await tester.pumpAndSettle();
    expect(find.text('Current status: Skipped'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 medicine taken'), findsOneWidget);
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    expect(find.text('Current status: Skipped'), findsOneWidget);

    statuses = await MedicineStore().loadDoseStatuses(DateTime.now());
    expect(statuses[doseStatusId], MedicineDoseStatus.skipped);
  });

  testWidgets('home medicines can be edited and deleted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Medicine'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Daily vitamin');
    await tester.enterText(find.byType(TextFormField).at(1), '1 tablet');
    await tester.ensureVisible(find.text('Save medicine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Your medicines'), 500);
    await tester.ensureVisible(find.text('Daily vitamin'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Medicine actions for Daily vitamin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit medicine'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).at(0))
          .controller!
          .text,
      'Daily vitamin',
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Evening vitamin');
    await tester.enterText(find.byType(TextFormField).at(1), '2 tablets');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Evening vitamin'), findsOneWidget);
    expect(find.text('Daily vitamin'), findsNothing);
    await tester.ensureVisible(find.text('Evening vitamin'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Medicine actions for Evening vitamin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Evening vitamin'), findsOneWidget);

    await tester.tap(find.byTooltip('Medicine actions for Evening vitamin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No medicines added yet'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(find.text('No medicines scheduled yet'), findsOneWidget);
  });

  testWidgets('Profile tab saves and reloads the username', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('profile_username_field')),
      'Taylor Doe',
    );
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(
      (preferences.getString('user_profile')!),
      contains('"username":"Taylor Doe"'),
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('profile_username_field')),
          )
          .controller!
          .text,
      'Taylor Doe',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    final timeOfDayGreeting = switch (DateTime.now().hour) {
      < 12 => 'Good morning',
      < 17 => 'Good afternoon',
      _ => 'Good evening',
    };
    expect(find.text('$timeOfDayGreeting, Taylor Doe!'), findsOneWidget);
  });

  testWidgets('add medicine validates and returns the entered details', (
    WidgetTester tester,
  ) async {
    MedicineFormData? savedMedicine;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                savedMedicine = await Navigator.of(context)
                    .push<MedicineFormData>(
                      MaterialPageRoute(
                        builder: (_) => const AddMedicineScreen(),
                      ),
                    );
              },
              child: const Text('Open form'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a medicine name'), findsOneWidget);
    expect(find.text('Enter the dosage'), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, 1000),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Vitamin C');
    await tester.enterText(find.byType(TextFormField).at(1), '500 mg');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    expect(savedMedicine?.name, 'Vitamin C');
    expect(savedMedicine?.dosage, '500 mg');
    expect(savedMedicine?.frequency, 'Once daily');
  });

  testWidgets('frequency adds a separate reminder time for every daily dose', (
    WidgetTester tester,
  ) async {
    MedicineFormData? savedMedicine;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                savedMedicine = await Navigator.of(context)
                    .push<MedicineFormData>(
                      MaterialPageRoute(
                        builder: (_) => const AddMedicineScreen(),
                      ),
                    );
              },
              child: const Text('Open form'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Daily medicine');
    await tester.enterText(find.byType(TextFormField).at(1), '1 tablet');

    for (final frequency in [
      'Twice daily',
      'Three times daily',
      'Four times daily',
    ]) {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(frequency));
      await tester.pumpAndSettle();

      final expectedTimeCount = switch (frequency) {
        'Twice daily' => 2,
        'Three times daily' => 3,
        _ => 4,
      };
      for (var index = 0; index < expectedTimeCount; index++) {
        expect(find.byKey(Key('reminder_time_$index')), findsOneWidget);
      }
      expect(find.byKey(Key('reminder_time_$expectedTimeCount')), findsNothing);
    }

    for (final time in ['8:00 AM', '12:00 PM', '4:00 PM', '8:00 PM']) {
      expect(find.text(time), findsOneWidget);
    }

    await tester.ensureVisible(find.text('Save medicine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save medicine'));
    await tester.pumpAndSettle();

    expect(savedMedicine?.frequency, 'Four times daily');
    expect(savedMedicine?.reminderTimes, hasLength(4));
    expect(savedMedicine?.reminderTimes.toSet(), hasLength(4));
  });
}
