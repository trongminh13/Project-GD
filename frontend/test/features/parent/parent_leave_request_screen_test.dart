import 'package:ashadeep/core/services/leave_request_service.dart';
import 'package:ashadeep/features/parent/screens/parent_leave_request_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLeaveRequestService extends LeaveRequestService {
  _FakeLeaveRequestService() : super.forTesting();

  bool cancelCalled = false;
  int? cancelledId;
  final List<Map<String, dynamic>> _items = [
    {
      'id': 11,
      'student': {'id': 1, 'name': 'Nguyễn Minh Anh'},
      'startDate': '2026-12-15',
      'endDate': '2026-12-16',
      'reason': 'Sốt nhẹ',
      'status': 'PENDING',
    },
    {
      'id': 12,
      'student': {'id': 1, 'name': 'Nguyễn Minh Anh'},
      'startDate': '2026-12-10',
      'endDate': '2026-12-10',
      'reason': 'Việc gia đình',
      'status': 'APPROVED',
      'teacherNote': 'Đã đồng ý',
    },
  ];

  @override
  Future<List<dynamic>> getMyRequests() async => List<dynamic>.from(_items);

  @override
  Future<Map<String, dynamic>> cancelLeaveRequest(int requestId) async {
    cancelCalled = true;
    cancelledId = requestId;
    for (final item in _items) {
      if (item['id'] == requestId) {
        item['status'] = 'CANCELLED';
      }
    }
    return {'success': true, 'data': {'id': requestId, 'status': 'CANCELLED'}};
  }
}

void main() {
  testWidgets(
    'ParentLeaveRequestScreen renders cleanly on 360px & 1280px and cancels PENDING request',
    (WidgetTester tester) async {
      final fakeService = _FakeLeaveRequestService();

      for (final size in const [Size(360, 780), Size(1280, 800)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: ParentLeaveRequestScreen(
              studentId: 1,
              studentName: 'Nguyễn Minh Anh',
              leaveRequestService: fakeService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('cancel_leave_11')), findsOneWidget);
        expect(find.byKey(const ValueKey('cancel_leave_12')), findsNothing);
        expect(tester.takeException(), isNull);
      }

      // Hủy đơn PENDING
      await tester.ensureVisible(find.byKey(const ValueKey('cancel_leave_11')));
      await tester.tap(find.byKey(const ValueKey('cancel_leave_11')));
      await tester.pumpAndSettle();

      expect(find.text('Hủy đơn xin nghỉ phép'), findsOneWidget);
      await tester.tap(find.text('Hủy đơn').last);
      await tester.pumpAndSettle();

      expect(fakeService.cancelCalled, isTrue);
      expect(fakeService.cancelledId, 11);
      expect(find.text('Đã hủy'), findsOneWidget);
      expect(find.byKey(const ValueKey('cancel_leave_11')), findsNothing);

      await tester.binding.setSurfaceSize(null);
    },
  );
}
