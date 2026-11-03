import 'package:chat_message_core/chat_message_core.dart';
import 'package:intl/intl.dart';
import 'package:test/test.dart';

void main() {
  final functions = ChatCoreFunctions();

  group('formatBytes', () {
    test('returns 0 B for zero and negative sizes', () {
      expect(functions.formatBytes(0), '0 B');
      expect(functions.formatBytes(-5), '0 B');
    });

    test('uses 1024-based units with two fraction digits by default', () {
      expect(functions.formatBytes(512), '512.00 B');
      expect(functions.formatBytes(1024), '1.00 kB');
      expect(functions.formatBytes(1536000), '1.46 MB');
      expect(functions.formatBytes(1073741824), '1.00 GB');
      expect(functions.formatBytes(1099511627776), '1.00 TB');
    });

    test('respects fractionDigits', () {
      expect(functions.formatBytes(1536, 1), '1.5 kB');
      expect(functions.formatBytes(1048576, 0), '1 MB');
    });
  });

  group('getUserInitials', () {
    test('uses the first letter of first and last name, uppercased', () {
      expect(
        functions.getUserInitials(
          const ChatUser(id: '1', firstName: 'alice', lastName: 'smith'),
        ),
        'AS',
      );
    });

    test('works with only one name', () {
      expect(
        functions.getUserInitials(const ChatUser(id: '1', firstName: 'Alice')),
        'A',
      );
      expect(
        functions.getUserInitials(const ChatUser(id: '1', lastName: 'Smith')),
        'S',
      );
    });

    test('returns an empty string when names are missing or empty', () {
      expect(functions.getUserInitials(const ChatUser(id: '1')), '');
      expect(
        functions.getUserInitials(
          const ChatUser(id: '1', firstName: '', lastName: ''),
        ),
        '',
      );
    });
  });

  group('getUserName', () {
    test('joins first and last name', () {
      expect(
        functions.getUserName(
          const ChatUser(id: '1', firstName: 'Alice', lastName: 'Smith'),
        ),
        'Alice Smith',
      );
    });

    test('trims when a name is missing', () {
      expect(
        functions.getUserName(const ChatUser(id: '1', lastName: 'Smith')),
        'Smith',
      );
      expect(
        functions.getUserName(const ChatUser(id: '1', firstName: 'Alice')),
        'Alice',
      );
      expect(functions.getUserName(const ChatUser(id: '1')), '');
    });
  });

  group('formattedDateTimeRep', () {
    test('shows only the time for today', () {
      final now = DateTime.now();
      final noonToday = DateTime(now.year, now.month, now.day, 12, 30);

      expect(functions.formattedDateTimeRep(noonToday), '12:30');
    });

    test('shows date and time for another day', () {
      expect(
        functions.formattedDateTimeRep(DateTime(2020, 3, 15, 9, 5)),
        'Mar 15, 09:05',
      );
    });

    test('uses custom date and time formats', () {
      expect(
        functions.formattedDateTimeRep(
          DateTime(2020, 3, 15, 9, 5),
          dateFormat: DateFormat('yyyy-MM-dd'),
          timeFormat: DateFormat('h:mm a'),
        ),
        '2020-03-15, 9:05 AM',
      );
    });
  });
}
