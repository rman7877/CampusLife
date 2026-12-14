import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

typedef Json = Map<String, dynamic>;
const kinds = ['assignment', 'project', 'exam', 'quiz', 'event'];
const swatches = [0xff2563eb, 0xff7c3aed, 0xff0d9488, 0xffdb762a, 0xffdb2777];

String hashPin(String pin) {
  int fnv32(String input) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(input)) {
      h ^= b;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h;
  }

  final a = fnv32('campuslife:$pin').toRadixString(16).padLeft(8, '0');
  final b = fnv32('$pin:403106498').toRadixString(16).padLeft(8, '0');
  return '$a$b';
}

class Item {
  Item(this.id, this.type, this.data);
  final int id;
  final String type;
  final Json data;
  String text(String key) => data[key] as String? ?? '';
  int number(String key) => data[key] as int? ?? 0;
  bool flag(String key) => data[key] == true;
  String title(bool fa) =>
      !fa && text('en').isNotEmpty ? text('en') : text('title');
  DateTime date([String key = 'due']) =>
      DateTime.fromMillisecondsSinceEpoch(number(key));
  DateTime get deadline => date(number('extended') == 0 ? 'due' : 'extended');
  List<Json> list(String key) =>
      (data[key] as List? ?? []).map((v) => Json.from(v as Map)).toList();
  bool get done => flag('done');
  String get status {
    if (done) return 'done';
    if (deadline.isBefore(DateTime.now())) return 'late';
    if (number('extended') != 0) return 'extended';
    if (list('checks').any((v) => v['done'] == true) ||
        number('prep') > 0 ||
        list('phases').any(
          (p) =>
              p['done'] == true ||
              (p['checks'] as List? ?? []).any((v) => v['done'] == true),
        )) {
      return 'doing';
    }
    return 'new';
  }

  Json toJson() => {'id': id, 'type': type, 'data': data};
  Item.withData(Item item, Json changes)
    : this(item.id, item.type, {...item.data, ...changes});
}

class CampusStore extends ChangeNotifier {
  CampusStore(this.db, this.items, this.settings);
  final Database? db;
  List<Item> items;
  Json settings;
  Future<void> _writes = Future.value();
  VoidCallback? onSaved;
  Future<bool> Function()? notificationPermission;

  static Future<CampusStore> open() async {
    final database = await openDatabase(
      '${await getDatabasesPath()}/campuslife.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE items (id INTEGER PRIMARY KEY, type TEXT NOT NULL, data TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE settings (id INTEGER PRIMARY KEY, data TEXT NOT NULL)',
        );
      },
    );
    final rows = await database.query('settings', where: 'id = 1');
    if (rows.isEmpty) {
      final store = CampusStore(database, samples(), defaultSettings());
      await store.save();
      return store;
    }
    final settings = jsonDecode(rows.single['data'] as String) as Json;
    final items = (await database.query('items'))
        .map(
          (row) => Item(
            row['id'] as int,
            row['type'] as String,
            jsonDecode(row['data'] as String) as Json,
          ),
        )
        .toList();
    return CampusStore(database, items, settings);
  }

  bool get fa => settings['language'] != 'en';
  int get weekStart =>
      settings['weekStart'] as int? ??
      (fa ? DateTime.saturday : DateTime.monday);
  int get activeId => settings['active'] as int;
  Item? byId(int id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  List<Item> of(String type) =>
      items.where((item) => item.type == type).toList();
  List<Item> coursesFor(int term) =>
      of('course').where((e) => e.number('term') == term).toList();
  List<Item> get courses => coursesFor(activeId);
  List<Item> get activities => items
      .where(
        (e) =>
            kinds.contains(e.type) &&
            (e.type == 'event'
                ? e.number('term') == activeId
                : byId(e.number('course'))?.number('term') == activeId),
      )
      .toList();
  List<Item> get sessions =>
      of('session')
          .where((e) => byId(e.number('course'))?.number('term') == activeId)
          .toList();

  double? computedGpaFor(int termId) {
    var weightedSum = 0.0;
    var creditsSum = 0;
    for (final course in coursesFor(termId)) {
      final raw = course.data['grade'];
      final grade = raw is num
          ? raw.toDouble()
          : double.tryParse(raw?.toString() ?? '');
      if (grade == null || grade < 0 || grade > 20) continue;
      final cr = course.number('credits');
      final weight = cr > 0 ? cr : 1;
      weightedSum += grade * weight;
      creditsSum += weight;
    }
    if (creditsSum == 0) return null;
    return weightedSum / creditsSum;
  }

  double get activeCompletionRate {
    final list = activities;
    if (list.isEmpty) return 0;
    return list.where((a) => a.done).length / list.length;
  }

  int get nextId =>
      items.fold<int>(
        settings['lastId'] as int? ?? 0,
        (id, item) => id > item.id ? id : item.id,
      ) +
      1;
  Future<void> updateSettings(Json changes) {
    settings = {...settings, ...changes};
    return save();
  }

  Future<void> put(Item item) {
    final i = items.indexWhere((x) => x.id == item.id);
    if (i == -1) {
      items.add(item);
      if (item.id > (settings['lastId'] as int? ?? 0)) {
        settings['lastId'] = item.id;
      }
    } else {
      items[i] = item;
    }
    return save();
  }

  Future<void> delete(Item item) {
    items.removeWhere(
      (x) =>
          x.id == item.id ||
          (item.type == 'course' && x.number('course') == item.id),
    );
    return save();
  }

  Future<void> newSemester(String title, DateTime start, DateTime end) {
    final id = nextId;
    items.add(
      Item(id, 'semester', {
        'title': title,
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
      }),
    );
    return updateSettings({'active': id, 'lastId': id});
  }

  String export() => const JsonEncoder.withIndent('  ').convert({
    'app': 'CampusLife',
    'version': 1,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'settings': settings,
    'items': items.map((i) => i.toJson()).toList(),
  });

  Future<void> restore(String text) {
    final json = jsonDecode(text) as Json;
    if (json['app'] != 'CampusLife' || json['version'] != 1) {
      throw const FormatException('Backup format');
    }
    final restored = (json['items'] as List)
        .map(
          (v) => Item(
            v['id'] as int,
            v['type'] as String,
            Json.from(v['data'] as Map),
          ),
        )
        .toList();
    final prefs = Json.from(json['settings'] as Map)
      ..remove('lock')
      ..remove('pinHash');
    final ids = <int, Item>{for (final i in restored) i.id: i};
    if (ids.length != restored.length ||
        (prefs['active'] != 0 && ids[prefs['active']]?.type != 'semester')) {
      throw const FormatException('Backup relationships');
    }
    for (final i in restored) {
      if (!['semester', 'course', 'session', ...kinds].contains(i.type) ||
          (['course', 'event'].contains(i.type) &&
              ids[i.number('term')]?.type != 'semester') ||
          (['session', ...kinds.take(4)].contains(i.type) &&
              ids[i.number('course')]?.type != 'course')) {
        throw const FormatException('Backup relationships');
      }
      i.title(true);
      i.list('checks');
      i.list('phases');
    }
    items = restored;
    settings = {...defaultSettings(), ...prefs, 'onboarded': true};
    return save();
  }

  Future<void> save() {
    final rows = items
        .map((i) => {'id': i.id, 'type': i.type, 'data': jsonEncode(i.data)})
        .toList();
    final preferences = jsonEncode(settings);
    notifyListeners();
    final pending = _writes.then((_) async {
      await db?.transaction((tx) async {
        final batch = tx.batch();
        batch.delete('items');
        for (final row in rows) {
          batch.insert('items', row);
        }
        batch.insert('settings', {
          'id': 1,
          'data': preferences,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await batch.commit(noResult: true);
      });
    });
    _writes = pending.catchError((Object e) {
      debugPrint('Local write failed: $e');
    });
    onSaved?.call();
    return pending;
  }
}

Json defaultSettings() => {
  'active': 1,
  'language': 'fa',
  'theme': 'light',
  'onboarded': false,
  'name': 'آرمان قنواتی',
  'nameEn': 'Arman Ghanavati',
  'student': '403106498',
  'major': 'مهندسی کامپیوتر',
  'majorEn': 'Computer Engineering',
  'faculty': 'دانشکده مهندسی کامپیوتر',
  'facultyEn': 'Department of Computer Engineering',
  'gpa': '18.45',
  'notifications': true,
  'minutes': 60,
};

List<Item> samples() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  int day(int n, [int hour = 23]) => DateTime(
    today.year,
    today.month,
    today.day + n,
    hour,
    59,
  ).millisecondsSinceEpoch;
  Item course(
    int id,
    String title,
    String en,
    String instructor,
    String code,
    int color,
    int credits,
  ) => Item(id, 'course', {
    'term': 1,
    'title': title,
    'en': en,
    'instructor': instructor,
    'code': code,
    'color': color,
    'credits': credits,
  });
  Item session(
    int id,
    int course,
    int weekday,
    int start,
    int end,
    String room,
  ) => Item(id, 'session', {
    'course': course,
    'weekday': weekday,
    'startMinute': start,
    'endMinute': end,
    'location': room,
    'repeat': true,
  });
  return [
    Item(1, 'semester', {
      'title': 'نیم‌سال اول ۱۴۰۵',
      'en': 'Fall 2026',
      'start': day(-70),
      'end': day(40),
    }),
    Item(2, 'semester', {
      'title': 'نیم‌سال دوم ۱۴۰۴',
      'en': 'Spring 2026',
      'start': day(-280),
      'end': day(-140),
      'gpa': '18.20',
    }),
    course(
      3,
      'ساختمان داده‌ها',
      'Data Structures',
      'دکتر محمدی',
      'CE204',
      swatches[0],
      3,
    ),
    course(
      4,
      'سیستم‌های عامل',
      'Operating Systems',
      'دکتر حسینی',
      'CE424',
      swatches[2],
      3,
    ),
    course(
      5,
      'پایگاه داده‌ها',
      'Databases',
      'دکتر کریمی',
      'CE413',
      swatches[1],
      3,
    ),
    course(
      6,
      'شبکه‌های کامپیوتری',
      'Computer Networks',
      'مهندس اکبری',
      'CE443',
      swatches[3],
      3,
    ),
    course(
      7,
      'برنامه‌سازی موبایل',
      'Mobile Programming',
      'دکتر مناجمی',
      'CE458',
      swatches[4],
      3,
    ),
    session(8, 3, today.weekday, 480, 600, 'کلاس ۱۰۲'),
    session(9, 4, today.weekday, 810, 930, 'کلاس ۲۰۴'),
    session(
      10,
      5,
      today.add(const Duration(days: 1)).weekday,
      600,
      690,
      'کلاس ۳۰۱',
    ),
    session(
      11,
      3,
      today.add(const Duration(days: 2)).weekday,
      480,
      600,
      'کلاس ۱۰۲',
    ),
    Item(12, 'assignment', {
      'course': 3,
      'title': 'تمرین ۳: درخت AVL',
      'en': 'Assignment 3: AVL Trees',
      'due': day(1),
      'extended': day(3),
      'history': [
        {'due': day(3), 'reason': 'فرصت بیشتر برای تست'},
      ],
      'checks': [
        {'title': 'درج و حذف در BST', 'done': true},
        {'title': 'پیمایش درخت', 'done': true},
        {'title': 'چرخش‌های AVL', 'done': false},
      ],
    }),
    Item(13, 'exam', {
      'course': 4,
      'title': 'میان‌ترم سیستم‌های عامل',
      'en': 'Operating Systems Midterm',
      'due': day(5, 9),
      'location': 'تالار ۲',
      'description': 'زمان‌بندی CPU و نخ‌ها',
      'prep': 25,
    }),
    Item(14, 'project', {
      'course': 5,
      'title': 'پروژهٔ طراحی پایگاه داده',
      'en': 'Database Design Project',
      'due': day(10),
      'phases': [
        {
          'title': 'طراحی مدل اولیه',
          'due': day(4),
          'checks': [
            {'title': 'رسم ERD', 'done': true},
            {'title': 'مرور روابط', 'done': false},
          ],
        },
        {
          'title': 'پیاده‌سازی و تست',
          'due': day(10),
          'checks': [
            {'title': 'نوشتن پرس‌وجوها', 'done': false},
          ],
        },
      ],
    }),
    Item(15, 'assignment', {
      'course': 7,
      'title': 'تمرین طراحی رابط',
      'en': 'UI Assignment',
      'due': day(1),
      'checks': [
        {'title': 'پیاده‌سازی صفحهٔ اصلی', 'done': false},
      ],
    }),
    Item(16, 'event', {
      'term': 1,
      'title': 'کارگاه برنامه‌نویسی',
      'en': 'Programming Workshop',
      'due': day(3, 14),
      'location': 'دانشکده مهندسی کامپیوتر',
      'category': 'workshop',
    }),
    Item(17, 'quiz', {
      'course': 3,
      'title': 'کوییز درخت‌ها',
      'en': 'Trees Quiz',
      'due': day(7, 10),
      'prep': 0,
    }),
  ];
}
