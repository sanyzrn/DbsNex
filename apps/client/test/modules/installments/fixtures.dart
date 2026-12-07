import 'package:nex_client/modules/installments/model.dart';

Map<String, Object?> rowBody(
  String id,
  int amount, {
  required String due,
  String deadline = '',
}) => {
  'id': id,
  'amountRial': '$amount',
  'due': due,
  if (deadline.isNotEmpty) 'deadline': deadline,
};

Map<String, Object?> eventBody(
  String id,
  String rowId,
  String kind,
  String day, {
  int? amount,
  bool pending = false,
  bool voided = false,
  String note = '',
  String targetId = '',
  String newDue = '',
  String newDeadline = '',
}) => {
  'id': id,
  'rowId': rowId,
  'kind': kind,
  'day': day,
  if (amount != null) 'amountRial': '$amount',
  'pending': pending,
  'voided': voided,
  'note': note,
  'receiptRef': '',
  if (targetId.isNotEmpty) 'targetId': targetId,
  if (newDue.isNotEmpty) 'newDue': newDue,
  if (newDeadline.isNotEmpty) 'newDeadline': newDeadline,
};

Map<String, Object?> purchaseBody({
  String id = 'p1',
  String title = 'Winter coat',
  String provider = 'digipay',
  int? total,
  List<Map<String, Object?>>? rows,
  List<Map<String, Object?>> events = const [],
  int downPayment = 0,
  bool firstPaid = false,
  bool remind = false,
  List<int> reminderDays = const [0, 2],
  bool remindDeadline = false,
  bool archived = false,
  String scheduleMode = 'monthly',
}) => {
  'v': 1,
  'kind': 'purchase',
  'provider': provider,
  'title': title,
  'totalRial':
      '${total ?? (rows ?? [rowBody('r1', 300000, due: '2026-01-20'), rowBody('r2', 300000, due: '2026-02-20')]).fold<int>(0, (sum, r) => sum + (int.parse('${r['amountRial']}')))}',
  'unit': 'toman',
  'purchaseDate': '2026-01-01',
  'orderNumber': '',
  'seller': '',
  'note': '',
  'receiptRef': '',
  'archived': archived,
  'rows':
      rows ??
      [
        rowBody('r1', 300000, due: '2026-01-20'),
        rowBody('r2', 300000, due: '2026-02-20'),
      ],
  'events': events,
  'downPaymentRial': '$downPayment',
  'firstPaid': firstPaid,
  'scheduleMode': scheduleMode,
  'remind': remind,
  'reminderDays': reminderDays,
  'remindDeadline': remindDeadline,
  'privateAlert': false,
};

Map<String, Object?> statementBody({
  String id = 's1',
  String title = 'Azar statement',
  String provider = 'snappay',
  int? total,
  String mode = 'debt',
  List<String> linkedPurchaseIds = const [],
  List<Map<String, Object?>>? rows,
  List<Map<String, Object?>> events = const [],
  bool archived = false,
}) => {
  'v': 1,
  'kind': 'statement',
  'provider': provider,
  'title': title,
  'totalRial':
      '${total ?? (rows ?? [rowBody('sr1', 250000, due: '2026-01-25'), rowBody('sr2', 250000, due: '2026-02-25')]).fold<int>(0, (sum, r) => sum + (int.parse('${r['amountRial']}')))}',
  'unit': 'toman',
  'statementDate': '2026-01-01',
  'orderNumber': '',
  'note': '',
  'receiptRef': '',
  'archived': archived,
  'mode': mode,
  'linkedPurchaseIds': linkedPurchaseIds,
  'rows':
      rows ??
      [
        rowBody('sr1', 250000, due: '2026-01-25'),
        rowBody('sr2', 250000, due: '2026-02-25'),
      ],
  'events': events,
  'remind': false,
  'reminderDays': [0, 2],
  'remindDeadline': false,
  'privateAlert': false,
};

InstalmentRecord purchase({
  String id = 'p1',
  String title = 'Winter coat',
  String provider = 'digipay',
  int? total,
  List<Map<String, Object?>>? rows,
  List<Map<String, Object?>> events = const [],
  int downPayment = 0,
  bool remind = false,
  List<int> reminderDays = const [0, 2],
  bool remindDeadline = false,
  bool archived = false,
}) => InstalmentRecord(
  id,
  'purchase',
  purchaseBody(
    id: id,
    title: title,
    provider: provider,
    total: total,
    rows: rows,
    events: events,
    downPayment: downPayment,
    remind: remind,
    reminderDays: reminderDays,
    remindDeadline: remindDeadline,
    archived: archived,
  ),
);

InstalmentRecord statement({
  String id = 's1',
  String title = 'Azar statement',
  String provider = 'snappay',
  int? total,
  String mode = 'debt',
  List<String> linkedPurchaseIds = const [],
  List<Map<String, Object?>>? rows,
  List<Map<String, Object?>> events = const [],
  bool archived = false,
}) => InstalmentRecord(
  id,
  'statement',
  statementBody(
    id: id,
    title: title,
    provider: provider,
    total: total,
    mode: mode,
    linkedPurchaseIds: linkedPurchaseIds,
    rows: rows,
    events: events,
    archived: archived,
  ),
);
