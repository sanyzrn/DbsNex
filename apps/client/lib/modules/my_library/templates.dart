import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

const _noun = NotebookNoun(
  one: (en: 'book', fa: 'کتاب'),
  fresh: (en: 'New book', fa: 'کتاب تازه'),
  editing: (en: 'Edit book', fa: 'ویرایش کتاب'),
  create: (en: 'Save new book', fa: 'ثبت کتاب تازه'),
  update: (en: 'Update book', fa: 'به‌روزرسانی کتاب'),
  none: (en: 'No books to show', fa: 'کتابی برای نمایش نیست'),
  count: (en: 'books', fa: 'کتاب'),
);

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
          NotebookOption('finished', 'Read', 'خوانده‌شده'),
          // A book not yet owned: the shelf knows what it is waiting for.
          NotebookOption('wishlist', 'To buy', 'برای خرید'),
        ],
      ),
      // Where the reading stands: with both numbers, the row carries its own
      // progress and the shelf counts what is underway.
      NotebookField(
        'currentPage',
        'Current page',
        'صفحهٔ فعلی',
        input: NotebookInput.count,
        featured: true,
      ),
      NotebookField(
        'pages',
        'Total pages',
        'کل صفحات',
        input: NotebookInput.count,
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
        'opinion',
        'Short review',
        'نظر کوتاه',
        input: NotebookInput.notes,
      ),
      // The rating a finished book earns, in whole stars: one tap, no
      // arithmetic, next to the review that says why.
      NotebookField(
        'rating',
        'Rating',
        'امتیاز',
        input: NotebookInput.choice,
        options: [
          NotebookOption('1', '1 star', '۱ ستاره'),
          NotebookOption('2', '2 stars', '۲ ستاره'),
          NotebookOption('3', '3 stars', '۳ ستاره'),
          NotebookOption('4', '4 stars', '۴ ستاره'),
          NotebookOption('5', '5 stars', '۵ ستاره'),
        ],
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
