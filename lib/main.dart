
import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'src/vault_crypto.dart';

void main() => runApp(const PasswordVaultApp());

class PasswordVaultApp extends StatefulWidget {
  const PasswordVaultApp({super.key});

  @override
  State<PasswordVaultApp> createState() => _PasswordVaultAppState();
}

class _PasswordVaultAppState extends State<PasswordVaultApp> {
  ThemeMode mode = ThemeMode.dark;
  bool arabic = true;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Password Vault',
        themeMode: mode,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: VaultHome(
          arabic: arabic,
          onLanguage: () => setState(() => arabic = !arabic),
          onTheme: () => setState(() {
            mode = mode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark;
          }),
        ),
      );

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF168BFF),
        brightness: brightness,
        secondary: const Color(0xFFFFC247),
      ),
      scaffoldBackgroundColor:
          dark ? const Color(0xFF071426) : const Color(0xFFF4F7FC),
      appBarTheme: AppBarTheme(
        backgroundColor:
            dark ? const Color(0xFF071426) : const Color(0xFFF4F7FC),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? const Color(0xFF10243D) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        filled: true,
      ),
    );
  }
}

class VaultHome extends StatefulWidget {
  const VaultHome({
    super.key,
    required this.arabic,
    required this.onLanguage,
    required this.onTheme,
  });

  final bool arabic;
  final VoidCallback onLanguage;
  final VoidCallback onTheme;

  @override
  State<VaultHome> createState() => _VaultHomeState();
}

class _VaultHomeState extends State<VaultHome> {
  final VaultCrypto crypto = VaultCrypto();

  final entries = <Map<String, dynamic>>[];

  final master = TextEditingController();
  final search = TextEditingController();

  bool hasVault = false;
  bool unlocked = false;
  bool busy = false;

  String error = '';
  String query = '';

  String tr(String en, String ar) => widget.arabic ? ar : en;

  @override
  void initState() {
    super.initState();

    _check();

    search.addListener(() {
      if (mounted) {
        setState(() {
          query = search.text.toLowerCase();
        });
      }
    });
  }

  Future<void> _check() async {
    try {
      final found = await crypto.exists();

      if (mounted) {
        setState(() {
          hasVault = found;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          hasVault = false;
        });
      }
    }
  }

  Future<void> _unlock() async {
    if (master.text.isEmpty) {
      setState(() {
        error = tr(
          'Enter your master password.',
          'أدخل كلمة المرور الرئيسية.',
        );
      });
      return;
    }

    if (!hasVault && master.text.length < 8) {
      setState(() {
        error = tr(
          'Use at least 8 characters or digits.',
          'استخدم 8 خانات على الأقل من الحروف أو الأرقام.',
        );
      });
      return;
    }

    setState(() {
      busy = true;
      error = '';
    });

    try {
      if (hasVault) {
        final loaded = await crypto.unlock(master.text);
        entries
          ..clear()
          ..addAll(loaded);
      } else {
        await crypto.create(master.text);
      }

      if (!mounted) return;

      setState(() {
        unlocked = true;
        busy = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        busy = false;
        error = tr(
          'Unlock failed. Check your master password.',
          'فشل فتح الخزنة. تحقق من كلمة المرور الرئيسية.',
        );
      });
    }
  }

  Future<void> _changeMasterPassword() async {
    final current = TextEditingController();
    final newPassword = TextEditingController();
    final confirm = TextEditingController();
    final formKey = GlobalKey<FormState>();

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            tr(
              'Change master password',
              'تغيير كلمة المرور الرئيسية',
            ),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: current,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: tr(
                          'Current password',
                          'كلمة المرور الحالية',
                        ),
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return tr('Required', 'مطلوب');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: newPassword,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: tr(
                          'New password',
                          'كلمة المرور الجديدة',
                        ),
                        prefixIcon: const Icon(Icons.key),
                        helperText: tr(
                          'At least 8 letters or digits.',
                          '8 خانات على الأقل من الحروف أو الأرقام.',
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.length < 8) {
                          return tr(
                            'Use at least 8 characters.',
                            'استخدم 8 خانات على الأقل.',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirm,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: tr(
                          'Confirm new password',
                          'تأكيد كلمة المرور الجديدة',
                        ),
                        prefixIcon: const Icon(Icons.verified_user),
                      ),
                      validator: (value) {
                        if (value != newPassword.text) {
                          return tr(
                            'Passwords do not match.',
                            'كلمتا المرور غير متطابقتين.',
                          );
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text(
                tr('Change password', 'تغيير كلمة المرور'),
              ),
            ),
          ],
        ),
      );

      if (!mounted || ok != true) return;

      setState(() {
        busy = true;
      });

      try {
        await crypto.changeMasterPassword(
          current.text,
          newPassword.text,
        );

        if (!mounted) return;

        _toast(
          tr(
            'Master password changed successfully.',
            'تم تغيير كلمة المرور الرئيسية بنجاح.',
          ),
        );
      } catch (_) {
        if (!mounted) return;

        _toast(
          tr(
            'Could not change password. Check your current password.',
            'تعذر تغيير كلمة المرور. تحقق من كلمة المرور الحالية.',
          ),
        );
      } finally {
        if (mounted) {
          setState(() {
            busy = false;
          });
        }
      }
    } finally {
      current.dispose();
      newPassword.dispose();
      confirm.dispose();
    }
  }

  Future<void> _save() => crypto.save(entries);

  Future<void> _edit([Map<String, dynamic>? old]) async {
    final title = TextEditingController(text: old?['title'] ?? '');
    final user = TextEditingController(text: old?['username'] ?? '');
    final pass = TextEditingController(text: old?['password'] ?? '');
    final site = TextEditingController(text: old?['website'] ?? '');
    final notes = TextEditingController(text: old?['notes'] ?? '');

    String category = old?['category'] ?? 'Personal';

    final key = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(
            old == null
                ? tr('Add account', 'إضافة حساب')
                : tr('Edit account', 'تعديل حساب'),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: key,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _input(
                      title,
                      tr('Service name', 'اسم الخدمة'),
                      required: true,
                    ),
                    _input(
                      user,
                      tr('Username or email', 'اسم المستخدم أو البريد'),
                    ),
                    _input(pass, tr('Password', 'كلمة المرور')),
                    _input(site, tr('Website', 'الموقع')),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: tr('Category', 'التصنيف'),
                      ),
                      items: const [
                        'Personal',
                        'Email',
                        'Social',
                        'Finance',
                        'Work',
                        'Shopping',
                        'Games',
                        'Other',
                      ].map((v) {
                        return DropdownMenuItem(
                          value: v,
                          child: Text(v),
                        );
                      }).toList(),
                      onChanged: (v) {
                        setDialog(() {
                          category = v ?? 'Personal';
                        });
                      },
                    ),
                    _input(
                      notes,
                      tr('Notes', 'ملاحظات'),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text(tr('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );

    if (!mounted) {
      title.dispose();
      user.dispose();
      pass.dispose();
      site.dispose();
      notes.dispose();
      return;
    }

    if (ok == true) {
      final item = <String, dynamic>{
        'id': old?['id'] ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        'title': title.text.trim(),
        'username': user.text.trim(),
        'password': pass.text,
        'website': site.text.trim(),
        'category': category,
        'notes': notes.text.trim(),
        'updatedAt': DateTime.now().toIso8601String(),
      };

      setState(() {
        if (old == null) {
          entries.insert(0, item);
        } else {
          final i = entries.indexWhere(
            (e) => e['id'] == old['id'],
          );

          if (i >= 0) {
            entries[i] = item;
          }
        }
      });

      await _save();
    }

    title.dispose();
    user.dispose();
    pass.dispose();
    site.dispose();
    notes.dispose();
  }

  Widget _input(
    TextEditingController c,
    String label, {
    bool required = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        validator: required
            ? (v) => (v == null || v.trim().isEmpty)
                ? tr('Required', 'مطلوب')
                : null
            : null,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  String _generate() {
    const String chars =
        r'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%&*-+';

    final random = Random.secure();

    return List.generate(
      20,
      (index) => chars[random.nextInt(chars.length)],
    ).join();
  }

  Future<void> _generator() async {
    final value = _generate();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tr('Generated password', 'كلمة مرور مولّدة'),
        ),
        content: SelectableText(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Close', 'إغلاق')),
          ),
        ],
      ),
    );
  }

  Future<void> _export() async {
    try {
      final f = await crypto.backupFile();

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path)],
          text: 'Password Vault encrypted backup',
        ),
      );
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _import() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pvlt', 'json'],
      );

      if (!mounted || result.isEmpty) return;

      final selectedFile = result.first;
      final bytes = await selectedFile.readAsBytes();

      if (!mounted) return;

      final p = TextEditingController();

      try {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              tr(
                'Backup master password',
                'كلمة مرور النسخة الاحتياطية',
              ),
            ),
            content: TextField(
              controller: p,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr(
                  'Master password',
                  'كلمة المرور الرئيسية',
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('Cancel', 'إلغاء')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('Restore', 'استعادة')),
              ),
            ],
          ),
        );

        if (!mounted || ok != true) return;

        try {
          await crypto.importBackup(bytes, p.text);

          final loaded = await crypto.unlock(p.text);

          if (!mounted) return;

          setState(() {
            entries
              ..clear()
              ..addAll(loaded);
          });

          _toast(
            tr(
              'Backup restored.',
              'تمت استعادة النسخة الاحتياطية.',
            ),
          );
        } catch (_) {
          if (!mounted) return;

          _toast(
            tr(
              'Backup or password is invalid.',
              'النسخة الاحتياطية أو كلمة المرور غير صحيحة.',
            ),
          );
        }
      } finally {
        p.dispose();
      }
    } catch (e) {
      _toast('$e');
    }
  }

  // قراءة ملف CSV مع دعم علامات الاقتباس والفواصل داخل الحقول.
  List<List<String>> _parseCsv(String input) {
    final rows = <List<String>>[];
    var row = <String>[];
    var field = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < input.length; i++) {
      final char = input[i];

      if (char == '"') {
        if (inQuotes &&
            i + 1 < input.length &&
            input[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        row.add(field.toString());
        field = StringBuffer();
      } else if ((char == '\n' || char == '\r') && !inQuotes) {
        if (char == '\r' &&
            i + 1 < input.length &&
            input[i + 1] == '\n') {
          i++;
        }

        row.add(field.toString());
        field = StringBuffer();

        rows.add(row);
        row = <String>[];
      } else {
        field.write(char);
      }
    }

    row.add(field.toString());

    if (row.length > 1 || row.first.trim().isNotEmpty) {
      rows.add(row);
    }

    return rows;
  }

  // استيراد كلمات المرور من CSV إلى الخزنة المشفرة.
  Future<void> _importCsv() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (!mounted || result.isEmpty) return;

      final bytes = await result.first.readAsBytes();

      var content = utf8.decode(bytes, allowMalformed: false);
      content = content.replaceFirst('\uFEFF', '');

      final rows = _parseCsv(content);

      if (rows.length < 2) {
        _toast(
          tr('CSV file is empty.', 'ملف CSV فارغ.'),
        );
        return;
      }

      final headers = rows.first
          .map((v) => v.trim().toLowerCase())
          .toList();

      const requiredHeaders = [
        'name',
        'url',
        'username',
        'password',
        'note',
      ];

      if (!requiredHeaders.every(headers.contains)) {
        _toast(
          tr(
            'CSV columns do not match the required format.',
            'أعمدة ملف CSV لا تطابق التنسيق المطلوب.',
          ),
        );
        return;
      }

      final imported = <Map<String, dynamic>>[];

      for (final row in rows.skip(1)) {
        if (row.every((v) => v.trim().isEmpty)) continue;

        final values = <String, String>{};

        for (var i = 0; i < headers.length; i++) {
          values[headers[i]] = i < row.length ? row[i] : '';
        }

        final name = values['name']!.trim();
        final password = values['password']!;

        if (name.isEmpty || password.isEmpty) continue;

        imported.add({
          'id': '${DateTime.now().microsecondsSinceEpoch}_${imported.length}',
          'title': name,
          'username': values['username']!.trim(),
          'password': password,
          'website': values['url']!.trim(),
          'category': 'Other',
          'notes': values['note']!.trim(),
          'updatedAt': DateTime.now().toIso8601String(),
        });
      }

      if (imported.isEmpty || !mounted) {
        _toast(
          tr(
            'No valid accounts found.',
            'لم يتم العثور على حسابات صالحة.',
          ),
        );
        return;
      }

      final existingKeys = entries.map((e) {
        return '${e['title']}|${e['username']}|${e['website']}'
            .toLowerCase();
      }).toSet();

      final newEntries = <Map<String, dynamic>>[];

      for (final entry in imported) {
        final key =
            '${entry['title']}|${entry['username']}|${entry['website']}'
                .toLowerCase();

        if (existingKeys.add(key)) {
          newEntries.add(entry);
        }
      }

      final skipped = imported.length - newEntries.length;

      if (newEntries.isEmpty) {
        _toast(
          tr(
            'All accounts already exist.',
            'كل الحسابات موجودة بالفعل.',
          ),
        );
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Import CSV', 'استيراد CSV')),
          content: Text(
            tr(
              '${newEntries.length} new accounts found.\n'
              '$skipped duplicate accounts will be skipped.\n\n'
              'Passwords will be saved in your encrypted vault.',
              'تم العثور على ${newEntries.length} حساب جديد.\n'
              'سيتم تخطي $skipped حساب مكرر.\n\n'
              'سيتم حفظ كلمات المرور داخل خزنتك المشفرة.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Import', 'استيراد')),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;

      setState(() {
        entries.insertAll(0, newEntries);
      });

      try {
        await _save();

        _toast(
          tr(
            'Imported ${newEntries.length} accounts successfully.',
            'تم استيراد ${newEntries.length} حساب بنجاح.',
          ),
        );
      } catch (_) {
        if (!mounted) return;

        setState(() {
          final ids = newEntries.map((e) => e['id']).toSet();
          entries.removeWhere((e) => ids.contains(e['id']));
        });

        _toast(
          tr(
            'Could not save imported accounts.',
            'تعذر حفظ الحسابات المستوردة.',
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      _toast(
        tr(
          'Could not read CSV file. Check its encoding and format.',
          'تعذر قراءة ملف CSV. تحقق من ترميزه وتنسيقه.',
        ),
      );
    }
  }

  void _toast(String s) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s)),
    );
  }

  Future<void> _lock() async {
    crypto.lock();

    if (mounted) {
      setState(() {
        unlocked = false;
        master.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!unlocked) return _lockScreen();

    final shown = entries.where((e) {
      return '${e['title']} ${e['username']} ${e['category']}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return Directionality(
      textDirection:
          widget.arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Password Vault',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              onPressed: widget.onLanguage,
              icon: const Icon(Icons.language),
            ),
            IconButton(
              onPressed: widget.onTheme,
              icon: const Icon(Icons.contrast),
            ),
            IconButton(
              onPressed: _lock,
              icon: const Icon(Icons.lock_outline),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(),
          icon: const Icon(Icons.add),
          label: Text(tr('Add account', 'إضافة حساب')),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shield,
                      size: 42,
                      color: Color(0xFF168BFF),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Private vault', 'خزنتك الخاصة'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            tr(
                              '${entries.length} saved accounts',
                              '${entries.length} حساب محفوظ',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.verified_user,
                      color: Colors.green,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('Search vault', 'ابحث في الخزنة'),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr('Your accounts', 'حساباتك'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (shown.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    tr(
                      'No accounts yet. Add your first account.',
                      'لا توجد حسابات بعد. أضف أول حساب.',
                    ),
                  ),
                ),
              ),
            ...shown.map(_entryTile),
            const SizedBox(height: 12),
            Text(
              tr('Tools and backup', 'الأدوات والنسخ الاحتياطي'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.password),
                    title: Text(
                      tr(
                        'Change master password',
                        'تغيير كلمة المرور الرئيسية',
                      ),
                    ),
                    subtitle: Text(
                      tr(
                        'Update your vault encryption password',
                        'تحديث كلمة المرور المستخدمة لتشفير الخزنة',
                      ),
                    ),
                    onTap: busy ? null : _changeMasterPassword,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.password),
                    title: Text(
                      tr(
                        'Password generator',
                        'مولّد كلمات المرور',
                      ),
                    ),
                    onTap: _generator,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.upload_file),
                    title: Text(
                      tr(
                        'Export encrypted backup',
                        'تصدير نسخة مشفرة',
                      ),
                    ),
                    onTap: _export,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.restore),
                    title: Text(
                      tr('Import backup', 'استيراد نسخة احتياطية'),
                    ),
                    onTap: _import,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.file_open),
                    title: Text(
                      tr(
                        'Import passwords from CSV',
                        'استيراد كلمات المرور من CSV',
                      ),
                    ),
                    subtitle: Text(
                      tr(
                        'Import accounts from a CSV file',
                        'استيراد الحسابات من ملف CSV',
                      ),
                    ),
                    onTap: busy ? null : _importCsv,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }

  Widget _entryTile(Map<String, dynamic> e) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            (e['title'] as String).isEmpty
                ? '?'
                : (e['title'] as String)[0].toUpperCase(),
          ),
        ),
        title: Text(e['title'] as String),
        subtitle: Text('${e['username']} • ${e['category']}'),
        onTap: () {
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(e['title'] as String),
              content: SelectableText(
                'Username: ${e['username']}\n'
                'Password: ${e['password']}\n'
                'Website: ${e['website']}\n'
                'Notes: ${e['notes']}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(tr('Close', 'إغلاق')),
                ),
              ],
            ),
          );
        },
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'edit') {
              await _edit(e);
            }

            if (v == 'delete') {
              setState(() {
                entries.removeWhere((x) => x['id'] == e['id']);
              });

              await _save();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'edit',
              child: Text(tr('Edit', 'تعديل')),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(tr('Delete', 'حذف')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lockScreen() {
    return Directionality(
      textDirection:
          widget.arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Password Vault'),
          actions: [
            IconButton(
              onPressed: widget.onLanguage,
              icon: const Icon(Icons.language),
            ),
            IconButton(
              onPressed: widget.onTheme,
              icon: const Icon(Icons.contrast),
            ),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/branding/password_vault_icon.png',
                    width: 116,
                    height: 116,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    tr(
                      'Your passwords. Your privacy.',
                      'كلمات مرورك. خصوصيتك.',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    hasVault
                        ? tr('Unlock your vault', 'افتح خزنتك')
                        : tr(
                            'Create your master password',
                            'أنشئ كلمة المرور الرئيسية',
                          ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: master,
                    obscureText: true,
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.key),
                      labelText: tr(
                        'Master password',
                        'كلمة المرور الرئيسية',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasVault
                        ? tr(
                            'The master password is never stored. If lost, the vault cannot be recovered.',
                            'لا يتم تخزين كلمة المرور الرئيسية. إذا فُقدت فلن يمكن استعادة الخزنة.',
                          )
                        : tr(
                            'Use at least 8 letters or digits. A longer, unique password is safer.',
                            'استخدم 8 خانات على الأقل من الحروف أو الأرقام. كلمة أطول وفريدة أكثر أمانًا.',
                          ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        error,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: busy ? null : _unlock,
                      child: busy
                          ? const CircularProgressIndicator()
                          : Text(
                              hasVault
                                  ? tr('Unlock', 'فتح الخزنة')
                                  : tr('Create vault', 'إنشاء الخزنة'),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    master.dispose();
    search.dispose();
    super.dispose();
  }
}
