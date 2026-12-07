import 'package:nex_client/modules/module_api.dart';

const equipmentTemplates = <NotebookTemplate>[
  NotebookTemplate(
    41,
    'equipment',
    'Equipment lending',
    'امانت تجهیزات',
    titleKey: 'object',
    dateKey: 'checkedOut',
    statusKey: 'state',
    finished: ['returned'],
    ordered: [('checkedOut', 'due'), ('checkedOut', 'returnedAt')],
    fields: [
      NotebookField('object', 'Equipment item', 'نام وسیله', required: true),
      NotebookField(
        'person',
        'Borrower',
        'گیرنده',
        input: NotebookInput.person,
        required: true,
      ),
      NotebookField(
        'checkedOut',
        'Checkout date',
        'تاریخ خروج',
        input: NotebookInput.date,
        required: true,
      ),
      NotebookField(
        'due',
        'Due back',
        'موعد برگشت',
        input: NotebookInput.date,
        featured: true,
        due: true,
      ),
      NotebookField(
        'state',
        'Return state',
        'وضعیت برگشت',
        input: NotebookInput.choice,
        options: [
          NotebookOption('out', 'Checked out', 'تحویل شد'),
          NotebookOption('returned', 'Returned', 'برگشت'),
          NotebookOption('missing', 'Missing', 'برنگشته'),
        ],
      ),
      NotebookField('assetId', 'Equipment ID', 'شناسهٔ وسیله'),
      NotebookField('checkoutRef', 'Checkout reference', 'مرجع تحویل'),
      NotebookField(
        'accessories',
        'Accessories',
        'لوازم همراه',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'outCondition',
        'Condition at checkout',
        'وضعیت هنگام خروج',
        input: NotebookInput.notes,
        featured: true,
      ),
      NotebookField(
        'returnedAt',
        'Actual return date',
        'تاریخ واقعی برگشت',
        input: NotebookInput.date,
        requiredForStatus: 'returned',
        featured: true,
      ),
      NotebookField(
        'returnCondition',
        'Condition at return',
        'وضعیت هنگام برگشت',
        input: NotebookInput.notes,
        featured: true,
      ),
      NotebookField(
        'damage',
        'Missing accessories or damage',
        'کسری یا آسیب',
        input: NotebookInput.notes,
      ),
    ],
  ),
];

const equipmentStrings = NexModuleStrings(
  en: {
    'title': 'Equipment lending',
    'tagline': 'Track checkout and individual returns',
  },
  fa: {
    'title': 'امانت تجهیزات',
    'tagline': 'ثبت تحویل و برگشت جداگانهٔ هر قلم',
  },
);
