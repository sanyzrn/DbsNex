import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'shelves.dart';

const _noun = NotebookNoun(
  one: (en: 'book', fa: 'کتاب'),
  fresh: (en: 'New book', fa: 'کتاب تازه'),
  editing: (en: 'Edit book', fa: 'ویرایش کتاب'),
  create: (en: 'Save new book', fa: 'ثبت کتاب تازه'),
  update: (en: 'Update book', fa: 'به‌روزرسانی کتاب'),
  none: (en: 'No books to show', fa: 'کتابی برای نمایش نیست'),
  count: (en: 'books', fa: 'کتاب'),
);

/// The shelves a book's state names, in the order the bookshelf reads them:
/// the one being read first, the ones waiting on the shelf, the ones still
/// to buy, and the books already finished — out of the way of the one being
/// read, the same order the list's own finished rule keeps.
const myLibraryShelfOrder = ['reading', 'queued', 'wishlist', 'finished'];

const myLibraryTemplates = <NotebookTemplate>[
  NotebookTemplate(
    28,
    'books',
    'My Library',
    'کتابخانهٔ من',
    icon: Icons.menu_book_outlined,
    titleKey: 'title',
    dateKey: 'started',
    statusKey: 'state',
    // A book that has been read is out of the way of the one being read, the
    // same way a delivered order is: the list leads with what is still open.
    finished: ['finished'],
    ordered: [('started', 'ended')],
    views: [myLibraryShelvesView],
    noun: _noun,
    fields: [
      NotebookField('title', 'Book title', 'عنوان کتاب', required: true),
      NotebookField('author', 'Author', 'نویسنده', featured: true),
      NotebookField('category', 'Category', 'دسته'),
      NotebookField('shelf', 'Physical shelf or location', 'محل نسخهٔ فیزیکی'),
      NotebookField(
        'state',
        'Reading status',
        'وضعیت مطالعه',
        input: NotebookInput.choice,
        options: [
          NotebookOption('queued', 'To read', 'برای خواندن'),
          NotebookOption('reading', 'Reading', 'در حال خواندن'),
          NotebookOption('wishlist', 'Wishlist', 'فهرست خرید'),
          NotebookOption('finished', 'Read', 'خوانده‌شده'),
        ],
      ),
      NotebookField(
        'started',
        'Started',
        'تاریخ شروع',
        input: NotebookInput.date,
      ),
      NotebookField(
        'ended',
        'Finished',
        'تاریخ پایان',
        input: NotebookInput.date,
      ),
      NotebookField(
        'pages',
        'Pages in the book',
        'تعداد صفحات',
        input: NotebookInput.count,
      ),
      NotebookField(
        'currentPage',
        'Current page',
        'صفحهٔ فعلی',
        input: NotebookInput.count,
      ),
      NotebookField(
        'opinion',
        'Short review',
        'نظر کوتاه',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'rating',
        'Rating',
        'امتیاز',
        input: NotebookInput.choice,
        options: [
          NotebookOption('1', '★', '★'),
          NotebookOption('2', '★★', '★★'),
          NotebookOption('3', '★★★', '★★★'),
          NotebookOption('4', '★★★★', '★★★★'),
          NotebookOption('5', '★★★★★', '★★★★★'),
        ],
      ),
      NotebookField(
        'cover',
        'Book cover',
        'جلد کتاب',
        input: NotebookInput.photo,
      ),
      NotebookField(
        'person',
        'Lent to',
        'گیرندهٔ امانت',
        input: NotebookInput.person,
      ),
      NotebookField(
        'quotes',
        'Excerpts',
        'گزیده‌ها',
        input: NotebookInput.rows,
        featured: true,
        columns: [
          NotebookField(
            'page',
            'Page number',
            'شمارهٔ صفحه',
            input: NotebookInput.count,
            required: true,
          ),
          NotebookField(
            'quote',
            'Excerpt or note',
            'گزیده یا یادداشت',
            input: NotebookInput.notes,
            required: true,
          ),
        ],
      ),
    ],
  ),
];
