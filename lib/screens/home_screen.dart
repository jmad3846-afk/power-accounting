import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Variable;
import '../data/database/app_database.dart';
import '../providers/database_provider.dart';
import '../services/pdf_service.dart';
import 'mtn_screen.dart';
import 'statistics_screen.dart';

enum Module {
  overview,
  settings,
  returns,
  persons,
  products,
  sales,
  purchases,
  vouchers,
  employees,
  expenses,
  revenues,
  cash,
  reports,
  statistics,
  mtn,
  units,
}

const moduleNames = <Module, String>{
  Module.overview: 'الرئيسية',
  Module.settings: 'إعدادات المركز',
  Module.returns: 'المرتجعات',
  Module.persons: 'العملاء والموردون',
  Module.products: 'المستودعات',
  Module.sales: 'فواتير البيع',
  Module.purchases: 'فواتير التوريد',
  Module.vouchers: 'السندات',
  Module.employees: 'شؤون العاملين',
  Module.expenses: 'المصاريف',
  Module.revenues: 'الإيرادات المتنوعة',
  Module.cash: 'الصندوق',
  Module.reports: 'الأرباح والدخل',
  Module.statistics: 'الإحصائيات',
  Module.mtn: 'MTN',
  Module.units: 'وحدات القياس',
};
const moduleIcons = <Module, IconData>{
  Module.overview: Icons.space_dashboard_rounded,
  Module.settings: Icons.settings_outlined,
  Module.returns: Icons.assignment_return_outlined,
  Module.persons: Icons.people_alt_outlined,
  Module.products: Icons.inventory_2_outlined,
  Module.sales: Icons.point_of_sale,
  Module.purchases: Icons.local_shipping_outlined,
  Module.vouchers: Icons.receipt_long,
  Module.employees: Icons.badge_outlined,
  Module.expenses: Icons.trending_down,
  Module.revenues: Icons.trending_up,
  Module.cash: Icons.account_balance_wallet_outlined,
  Module.reports: Icons.query_stats,
  Module.statistics: Icons.analytics_outlined,
  Module.mtn: Icons.local_shipping_outlined,
  Module.units: Icons.straighten,
};
const _walletIds = ['GENERAL_SYP', 'GENERAL_USD', 'SHAM_SYP', 'SHAM_USD'];
const _walletItems = [
  DropdownMenuItem(value: 'GENERAL_SYP', child: Text('عام — ليرة سورية')),
  DropdownMenuItem(value: 'GENERAL_USD', child: Text('عام — دولار')),
  DropdownMenuItem(value: 'SHAM_SYP', child: Text('شام كاش — ليرة سورية')),
  DropdownMenuItem(value: 'SHAM_USD', child: Text('شام كاش — دولار')),
];
String _walletLabel(String wallet) => switch (wallet) {
      'GENERAL_SYP' => 'عام — ليرة سورية',
      'GENERAL_USD' => 'عام — دولار',
      'SHAM_SYP' => 'شام كاش — ليرة سورية',
      'SHAM_USD' => 'شام كاش — دولار',
      _ => wallet,
    };
List<String> _walletOptions(String currency) => currency == 'USD'
    ? const ['GENERAL_USD', 'SHAM_USD']
    : const ['GENERAL_SYP', 'SHAM_SYP'];
String _otherWallet(String wallet) => wallet.startsWith('GENERAL')
    ? 'SHAM${wallet.substring('GENERAL'.length)}'
    : 'GENERAL${wallet.substring('SHAM'.length)}';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Module active = Module.overview;
  int? selectedPerson;
  int? selectedEmployee;
  String reportRange = 'هذا الشهر';
  DateTimeRange? reportCustomRange;
  String listSearch = '';
  String reportCurrency = 'SYP';
  int mtnTab = 0;
  DateTimeRange? statisticsRange;
  Future<List<Map<String, Object?>>> query(AppDatabase db) async {
    switch (active) {
      case Module.persons:
        return db.rows('SELECT * FROM persons ORDER BY name');
      case Module.products:
        return db.rows(
          'SELECT p.*,u.name AS unit FROM products p JOIN units u ON u.id=p.unit_id ORDER BY p.name',
        );
      case Module.sales:
      case Module.purchases:
      case Module.returns:
        return db.rows(
          'SELECT i.*,p.name FROM invoices i JOIN persons p ON p.id=i.person_id WHERE i.kind IN (?,?,?,?) ORDER BY i.id DESC',
          active == Module.sales
              ? [Variable('بيع'), Variable('مرتجع مبيعات'), Variable('سماح مبيعات'), Variable('سماح مبيعات')]
              : active == Module.purchases
                  ? [Variable('توريد'), Variable('مرتجع توريد'), Variable('سماح مشتريات'), Variable('سماح مشتريات')]
                  : [Variable('مرتجع مبيعات'), Variable('مرتجع توريد'), Variable('سماح مبيعات'), Variable('سماح مشتريات')],
        );
      case Module.vouchers:
        return db.rows(
          'SELECT v.*,p.name FROM vouchers v JOIN persons p ON p.id=v.person_id ORDER BY v.id DESC',
        );
      case Module.employees:
        return db.rows('SELECT * FROM employees ORDER BY name');
      case Module.expenses:
        return db.rows(
          'SELECT e.*,c.name AS category FROM expenses e JOIN expense_categories c ON c.id=e.category_id ORDER BY e.id DESC',
        );
      case Module.revenues:
        return db.rows('SELECT * FROM revenues ORDER BY id DESC');
      case Module.cash:
        return db.rows('SELECT * FROM cash_movements ORDER BY id DESC');
      case Module.units:
        return db.rows('SELECT * FROM units ORDER BY name');
      case Module.settings:
        return db.rows('SELECT key,value FROM app_settings ORDER BY key');
      default:
        return [];
    }
  }

  Widget _settingsPage(AppDatabase db) =>
      FutureBuilder<List<Map<String, Object?>>>(
          future: db.rows('SELECT key,value FROM app_settings'),
          builder: (context, s) {
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            final values = {for (final r in s.data!) r['key']: r['value']};
            final keys = <String, String>{
              'name': 'اسم المركز',
              'phone1': 'رقم الاتصال الأول',
              'phone2': 'رقم الاتصال الثاني',
              'tax': 'الرقم الضريبي',
              'services': 'الخدمات المقدمة'
            };
            return ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                if ('${values['logo_data'] ?? ''}'.isNotEmpty)
                  Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: Image.memory(base64Decode('${values['logo_data']}'), width: 72, height: 72, fit: BoxFit.contain)),
                OutlinedButton.icon(icon: const Icon(Icons.upload_file), label: const Text('رفع شعار المركز'), onPressed: () async {
                  final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                  final bytes = picked?.files.single.bytes;
                  if (bytes != null) { await db.saveSetting('logo_data', base64Encode(bytes)); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الشعار'))); }
                }),
              ]),
              for (final e in keys.entries)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: TextFormField(
                        initialValue: '${values[e.key] ?? ''}',
                        maxLines: e.key == 'services' ? 3 : 1,
                        decoration: InputDecoration(
                            labelText: e.value,
                            border: const OutlineInputBorder()),
                        onFieldSubmitted: (v) => db.saveSetting(e.key, v))),
              FilledButton(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('تُحفظ كل قيمة عند مغادرة الحقل'))),
                  child: const Text('تم')),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                label: const Text('تصفير بيانات البرنامج'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () async {
                  final code = TextEditingController();
                  final accepted = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                    title: const Text('تأكيد تصفير بيانات البرنامج'),
                    content: TextField(controller: code, obscureText: true, decoration: const InputDecoration(labelText: 'رمز التصفير', border: OutlineInputBorder())),
                    actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('متابعة'))],
                  ));
                  if (accepted == true) {
                    if (code.text == 'elyon54321') {
                      await db.resetAllData();
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تصفير البيانات وإعادة تهيئة النظام')));
                    } else if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رمز التصفير غير صحيح'), backgroundColor: Colors.red));
                    }
                  }
                  code.dispose();
                },
              ),
            ]);
          });

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final isWide = MediaQuery.sizeOf(context).width > 850;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.auto_graph,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Text('إليون', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(width: 8),
            Text(
              'إدارة ومحاسبة',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: isWide ? null : Drawer(child: _navigation()),
      body: Row(
        children: [
          if (isWide) SizedBox(width: 245, child: _navigation()),
          Expanded(
            child: active == Module.overview ? _overview(db) : _moduleView(db),
          ),
        ],
      ),
    );
  }

  Widget _navigation() => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(left: BorderSide(color: Color(0xffe4ebf0))),
        ),
        child: Material(
        color: Colors.white,
        child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: Alignment.centerRight,
                child: Row(children: [
                  Container(width: 38,height: 38,decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer,borderRadius: BorderRadius.circular(12)),child: Icon(Icons.auto_graph_rounded,color: Theme.of(context).colorScheme.primary,size:21)),
                  const SizedBox(width: 10),
                  Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text('إليون',style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),Text('الإدارة والمحاسبة',style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11))]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: [
                  for (final m in Module.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      child: ListTile(
                        dense: true,
                        selected: active == m,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: Icon(moduleIcons[m]),
                        title: Text(
                          moduleNames[m]!,
                          style: TextStyle(fontSize: 14,fontWeight: active==m?FontWeight.w700:FontWeight.w500),
                        ),
                        onTap: () {
                          setState(() => active = m);
                          if (MediaQuery.sizeOf(context).width <= 850)
                            Navigator.pop(context);
                        },
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'يعمل محلياً • بياناتك على هذا الجهاز',
                style: TextStyle(fontSize: 11,color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      )));
  Widget _overview(AppDatabase db) => FutureBuilder<List<Map<String, Object?>>>(
        future: Future.wait([
          db.rows(
            'SELECT cashbox AS wallet,COALESCE(SUM(amount),0) AS balance FROM cash_movements GROUP BY cashbox',
          ),
          db.rows('SELECT COUNT(*) AS n FROM products'),
          db.rows('SELECT COUNT(*) AS n FROM persons'),
          db.rows(
            "SELECT COALESCE(SUM(i.total),0) AS v FROM invoices i WHERE i.kind='بيع'",
          ),
        ]).then(
          (x) => [
            ...x[0],
            {
              'products': x[1].first['n'],
              'persons': x[2].first['n'],
              'sales': x[3].first['v'],
            },
          ],
        ),
        builder: (context, s) {
          final data = s.data ?? [];
          final cash = {
            for (final r in data)
              if (r['wallet'] != null) r['wallet']: r['balance'],
          };
          final x = data.isEmpty ? <String, Object?>{} : data.last;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xffe4f4f1), Color(0xfff8fbfc)],
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xffd5e9e6)),
                ),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('مرحباً بك', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 6),
                    Text('إدارة أعمالك اليومية من مكان واحد', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: const Color(0xff465d70))),
                  ])),
                  Container(width: 58,height: 58,decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.8),borderRadius: BorderRadius.circular(18)),child: const Icon(Icons.space_dashboard_rounded,color: Color(0xff087f83),size:30)),
                ]),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  _stat(
                    'الصندوق العام • ليرة سورية',
                    '${cash['GENERAL_SYP'] ?? 0} ل.س',
                    Icons.account_balance_wallet_outlined,
                  ),
                  _stat(
                    'الصندوق العام • دولار',
                    '${cash['GENERAL_USD'] ?? 0} \$',
                    Icons.attach_money,
                  ),
                  _stat('شام كاش • ليرة سورية', '${cash['SHAM_SYP'] ?? 0} ل.س', Icons.account_balance_wallet_rounded),
                  _stat('شام كاش • دولار', '${cash['SHAM_USD'] ?? 0} \$', Icons.account_balance_wallet_rounded),
                  _stat(
                    'إجمالي المبيعات',
                    '${x['sales'] ?? 0}',
                    Icons.point_of_sale,
                  ),
                  _stat(
                    'المستودعات / الأشخاص',
                    '${x['products'] ?? 0} / ${x['persons'] ?? 0}',
                    Icons.inventory_2_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'الوصول السريع',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final m
                      in Module.values.where((e) => e != Module.overview))
                    SizedBox(
                      width: 190,
                      child: Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => active = m),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              children: [
                                Icon(
                                  moduleIcons[m],
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    moduleNames[m]!,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.chevron_left, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      );
  Widget _stat(String title, String value, IconData icon) => SizedBox(
        width: 245,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child:
                      Icon(icon, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  Widget _moduleView(AppDatabase db) => Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffe4ebf0)),
            ),
            child: Row(
              children: [
                Icon(
                  moduleIcons[active],
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    moduleNames[active]!,
                    style: Theme.of(
                      context,
                    )
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (active == Module.persons || active == Module.products)
                  OutlinedButton(
                      onPressed: () => active == Module.persons
                          ? _approveBalances(db)
                          : _approveStock(db),
                      child: const Text('الأرصدة الافتتاحية')),
                const SizedBox(width: 8),
                if (active != Module.cash && active != Module.reports && active != Module.statistics && active != Module.mtn)
                  FilledButton.icon(
                    onPressed: () => _addDialog(db),
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: active == Module.settings
                ? _settingsPage(db)
                : active == Module.reports
                    ? _reports(db)
                    : active == Module.cash
                        ? _cash(db)
                    : active == Module.statistics
                        ? const StatisticsScreen()
                        : active == Module.mtn
                            ? const MtnScreen()
                        : active == Module.persons && selectedPerson != null
                            ? _personDetails(db)
                            : active == Module.employees &&
                                    selectedEmployee != null
                                ? _employeeDetails(db)
                                : FutureBuilder<List<Map<String, Object?>>>(
                                    future: query(db),
                                    builder: (context, s) {
                                      if (s.connectionState ==
                                          ConnectionState.waiting)
                                        return const Center(
                                            child: CircularProgressIndicator());
                                      final rows = (s.data ?? [])
                                          .where((r) => r.values.any((v) => '$v'
                                              .toLowerCase()
                                              .contains(
                                                  listSearch.toLowerCase())))
                                          .toList();
                                      if (rows.isEmpty) return _empty();
                                      return Column(children: [
                                        Expanded(
                                            child: ListView.separated(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 8,
                                          ),
                                          itemCount: rows.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 5),
                                          itemBuilder: (context, i) =>
                                              _row(db, rows[i]),
                                        )),
                                        Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: TextField(
                                                decoration:
                                                    const InputDecoration(
                                                        prefixIcon:
                                                            Icon(Icons.search),
                                                        hintText:
                                                            'بحث في السجلات',
                                                        border:
                                                            OutlineInputBorder(),
                                                        isDense: true),
                                                onChanged: (v) => setState(
                                                    () => listSearch = v)))
                                      ]);
                                    },
                                  ),
          ),
        ],
      );
  Widget _empty() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 46,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 9),
            const Text('لا توجد سجلات بعد'),
            const SizedBox(height: 4),
            Text(
              'اضغط «إضافة» للبدء',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
  Future<void> _approveBalances(AppDatabase db) async {
    final approved = await db.settingEnabled('balances_approved');
    final oldRows = approved ? await db.rows("SELECT cashbox,SUM(amount) AS amount FROM cash_movements WHERE kind IN ('رصيد افتتاحي','تعديل رصيد افتتاحي') AND memo='رصيد معتمد' GROUP BY cashbox") : <Map<String, Object?>>[];
    final opening = {for (final row in oldRows) '${row['cashbox']}': (row['amount'] as num).toDouble()};
    final syp = TextEditingController(text: '${opening['GENERAL_SYP'] ?? ''}'),
        usd = TextEditingController(text: '${opening['GENERAL_USD'] ?? ''}'),
        shamSyp = TextEditingController(text: '${opening['SHAM_SYP'] ?? ''}'),
        shamUsd = TextEditingController(text: '${opening['SHAM_USD'] ?? ''}');
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('اعتماد أرصدة الصناديق'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Align(alignment: Alignment.centerRight, child: Text('الصندوق العام', style: TextStyle(fontWeight: FontWeight.bold))),
                  _input(syp, 'رصيد الليرة السورية', numeric: true),
                  _input(usd, 'رصيد الدولار', numeric: true),
                  const Align(alignment: Alignment.centerRight, child: Text('صندوق شام كاش', style: TextStyle(fontWeight: FontWeight.bold))),
                  _input(shamSyp, 'رصيد الليرة السورية', numeric: true),
                  _input(shamUsd, 'رصيد الدولار', numeric: true)
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('اعتماد'))
                ]));
    if (ok == true) {
      for (final x in [('GENERAL_SYP', syp, 'SYP'), ('GENERAL_USD', usd, 'USD'), ('SHAM_SYP', shamSyp, 'SYP'), ('SHAM_USD', shamUsd, 'USD')]) {
        final n = double.tryParse(x.$2.text) ?? 0;
        final delta = n - (opening[x.$1] ?? 0);
        if (delta != 0)
          await db.exec(
              'INSERT INTO cash_movements(kind,amount,currency,cashbox,memo) VALUES(?,?,?,?,?)',
              [
                Variable(approved ? 'تعديل رصيد افتتاحي' : 'رصيد افتتاحي'),
                Variable(delta),
                Variable(x.$3),
                Variable(x.$1),
                const Variable('رصيد معتمد')
              ]);
      }
      await db.approveOpeningBalances();
      setState(() {});
    }
    syp.dispose();
    usd.dispose();
    shamSyp.dispose();
    shamUsd.dispose();
  }

  Future<void> _approveStock(AppDatabase db) async {
    if (await db.settingEnabled('stock_approved')) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم اعتماد المخزون مسبقاً')));
      return;
    }
    await db.approveOpeningStock();
    setState(() {});
  }

  Widget _row(AppDatabase db, Map<String, Object?> r) {
    final title =
        (r['name'] ?? r['memo'] ?? r['kind'] ?? r['category'] ?? '').toString();
    final subtitle = [
      if (r['phone'] != null && r['phone'] != '') r['phone'],
      if (r['unit'] != null) '${r['quantity']} ${r['unit']}',
      if (r['payment'] != null) '${r['payment']} • ${r['currency']}',
      if (r['cashbox'] != null && r['cashbox'] != 'MULTI') 'الصندوق: ${_walletLabel('${r['cashbox']}')}',
      if (r['category'] != null) r['category'],
      if (r['created_at'] != null) r['created_at'],
    ].join(' • ');
    final amount = r['total'] ??
        r['amount'] ??
        r['sale_price'] ??
        r['wage'] ??
        r['balance_syp'];
    return Card(
      child: ListTile(
        onTap: () => active == Module.persons
            ? setState(() => selectedPerson = r['id'] as int)
            : active == Module.employees
                ? setState(() => selectedEmployee = r['id'] as int)
                : active == Module.products
                    ? _editProduct(db, r)
                    : active == Module.sales || active == Module.purchases || active == Module.returns
                        ? _printInvoice(db, r)
                        : null,
        leading: CircleAvatar(child: Icon(moduleIcons[active], size: 19)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (amount != null) Text('$amount ${r['currency'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
          if ([Module.sales, Module.purchases, Module.returns].contains(active) && ['بيع', 'توريد', 'مرتجع مبيعات', 'مرتجع توريد', 'سماح مبيعات', 'سماح مشتريات'].contains(r['kind'])) ...[
            IconButton(tooltip: 'تعديل الفاتورة', onPressed: () => _editInvoice(db, r), icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'حذف الفاتورة', onPressed: () => _deleteInvoice(db, r), icon: const Icon(Icons.delete_outline)),
          ],
        ]),
      ),
    );
  }

  Future<List<Map<String, Object?>>?> _showInvoicePayments({
    required BuildContext dialogContext,
    required String invoiceCurrency,
    required double invoiceTotal,
    List<Map<String, Object?>> initial = const [],
  }) async {
    final amounts = {for (final wallet in _walletIds) wallet: TextEditingController()};
    for (final p in initial) {
      final wallet = '${p['wallet'] ?? ''}';
      if (amounts.containsKey(wallet)) {
        final old = double.tryParse(amounts[wallet]!.text) ?? 0;
        amounts[wallet]!.text = '${old + ((p['amount'] as num?)?.toDouble() ?? 0)}';
      }
    }
    final initialRate = initial.map((p) => p['exchange_rate']).whereType<num>().firstOrNull;
    final rate = TextEditingController(text: initialRate?.toString() ?? '');
    final result = await showDialog<List<Map<String, Object?>>>(
      context: dialogContext,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
        double valueFor(String wallet) {
          final amount = double.tryParse(amounts[wallet]!.text) ?? 0;
          if (amount <= 0) return 0;
          final walletCurrency = wallet.endsWith('_USD') ? 'USD' : 'SYP';
          if (walletCurrency == invoiceCurrency) return amount;
          final factor = double.tryParse(rate.text) ?? 0;
          if (factor <= 0) return 0;
          return invoiceCurrency == 'USD' ? amount / factor : amount * factor;
        }
        final needsRate = _walletIds.any((w) => (double.tryParse(amounts[w]!.text) ?? 0) > 0 && (w.endsWith('_USD') ? 'USD' : 'SYP') != invoiceCurrency);
        final converted = _walletIds.fold<double>(0, (sum, w) => sum + valueFor(w));
        final invalidAmount = amounts.values.any((c) => (double.tryParse(c.text) ?? 0) < 0);
        final factor = double.tryParse(rate.text) ?? 0;
        final canSave = !invalidAmount && (!needsRate || factor > 0) && converted <= invoiceTotal + 0.000001;
        return AlertDialog(
          title: const Text('تسجيل دفعة'),
          content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final wallet in _walletIds) _input(amounts[wallet]!, _walletLabel(wallet), numeric: true, onChanged: (_) => refresh(() {})),
            if (needsRate) _input(rate, 'عامل التحويل (سعر صرف الدولار اليوم)', numeric: true, onChanged: (_) => refresh(() {})),
            const Divider(),
            _metric('إجمالي الفاتورة الصافي', '$invoiceTotal $invoiceCurrency'),
            _metric('إجمالي المسدّد بعملة الفاتورة', '${converted.toStringAsFixed(2)} $invoiceCurrency'),
            _metric('المتبقي من الفاتورة', '${(invoiceTotal - converted).toStringAsFixed(2)} $invoiceCurrency'),
            if (converted > invoiceTotal + 0.000001) const Text('مجموع الدفعة يتجاوز قيمة الفاتورة', style: TextStyle(color: Colors.red)),
          ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(onPressed: canSave ? () {
              final payments = <Map<String, Object?>>[];
              for (final wallet in _walletIds) {
                final amount = double.tryParse(amounts[wallet]!.text) ?? 0;
                if (amount <= 0) continue;
                final walletCurrency = wallet.endsWith('_USD') ? 'USD' : 'SYP';
                payments.add({'wallet': wallet, 'amount': amount, 'exchange_rate': walletCurrency == invoiceCurrency ? null : factor});
              }
              Navigator.pop(ctx, payments);
            } : null, child: const Text('حفظ الدفعة')),
          ],
        );
      }),
    );
    for (final c in amounts.values) { c.dispose(); }
    rate.dispose();
    return result;
  }

  Future<void> _editInvoice(AppDatabase db, Map<String,Object?> invoice) async {
    final people = await db.rows('SELECT id,name FROM persons ORDER BY name');
    final items = await db.rows('SELECT ii.*,p.name FROM invoice_items ii JOIN products p ON p.id=ii.product_id WHERE ii.invoice_id=?', [Variable(invoice['id'])]);
    final oldPayments = await db.rows('SELECT * FROM invoice_payments WHERE invoice_id=? ORDER BY id', [Variable(invoice['id'])]);
    final settings = <String, Object?>{
      'person': invoice['person_id'],
      'currency': invoice['currency'],
      'discount': TextEditingController(text: '${invoice['discount'] ?? 0}'),
    };
    final lineData = items.map((x) => <String, Object?>{
      'product': x['product_id'], 'name': x['name'],
      'quantity': TextEditingController(text: '${x['quantity']}'),
      'price': TextEditingController(text: '${x['unit_price']}'), 'cost': x['cost_price'],
    }).toList();
    var payments = oldPayments.map((x) => Map<String, Object?>.from(x)).toList();
    final saved = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
      final gross = lineData.fold<double>(0, (sum, x) => sum + (double.tryParse((x['quantity'] as TextEditingController).text) ?? 0) * (double.tryParse((x['price'] as TextEditingController).text) ?? 0));
      final total = gross - (double.tryParse((settings['discount'] as TextEditingController).text) ?? 0);
      return AlertDialog(
        title: Text('تعديل فاتورة ${invoice['id']}'),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          _searchSelect('الشخص', settings, 'person', people.map((p) => [p['id'], p['name']]).toList(), onSelection: () => refresh(() {})),
          DropdownButtonFormField<String>(value: settings['currency'] as String, decoration: const InputDecoration(labelText: 'عملة الفاتورة'), items: const [DropdownMenuItem(value: 'SYP', child: Text('ليرة سورية')), DropdownMenuItem(value: 'USD', child: Text('دولار أمريكي'))], onChanged: (x) => refresh(() => settings['currency'] = x)),
          _input(settings['discount'] as TextEditingController, 'الخصم', numeric: true, onChanged: (_) => refresh(() {})),
          for (var i = 0; i < lineData.length; i++) Row(children: [
            Expanded(child: Text('${lineData[i]['name']}')),
            SizedBox(width: 90, child: _input(lineData[i]['quantity'] as TextEditingController, 'الكمية', numeric: true, onChanged: (_) => refresh(() {}))),
            SizedBox(width: 100, child: _input(lineData[i]['price'] as TextEditingController, 'السعر', numeric: true, onChanged: (_) => refresh(() {}))),
            IconButton(onPressed: () => refresh(() => lineData.removeAt(i)), icon: const Icon(Icons.delete_outline)),
          ]),
          _metric('إجمالي الفاتورة', '$gross ${settings['currency']}'),
          _metric('الصافي بعد الخصم', '$total ${settings['currency']}'),
          const SizedBox(height: 8),
          FilledButton.icon(icon: const Icon(Icons.payments_outlined), label: Text('تسجيل دفعة • ${payments.length} حركة'), onPressed: () async {
            final entered = await _showInvoicePayments(dialogContext: ctx, invoiceCurrency: '${settings['currency']}', invoiceTotal: total, initial: payments);
            if (entered != null) refresh(() => payments = entered);
          }),
        ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ التعديل'))],
      );
    }));
    if (saved == true && lineData.isNotEmpty) {
      try {
        await db.updateInvoice(
          id: invoice['id'] as int,
          kind: '${invoice['kind']}',
          person: settings['person'] as int,
          currency: '${settings['currency']}',
          items: lineData.map((x) => {'product': x['product'], 'name': x['name'], 'quantity': double.tryParse((x['quantity'] as TextEditingController).text) ?? 0, 'price': double.tryParse((x['price'] as TextEditingController).text) ?? 0, 'cost': x['cost']}).toList(),
          payments: payments,
          discount: double.tryParse((settings['discount'] as TextEditingController).text) ?? 0,
        );
        setState(() {});
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    }
    (settings['discount'] as TextEditingController).dispose();
    for (final x in lineData) { (x['quantity'] as TextEditingController).dispose(); (x['price'] as TextEditingController).dispose(); }
  }

  Future<void> _deleteInvoice(AppDatabase db, Map<String, Object?> invoice) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('حذف الفاتورة'),
      content: Text('سيتم عكس حركات الفاتورة رقم ${invoice['id']} من المخزون والصناديق وحساب الشخص.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف'))],
    ));
    if (confirm != true) return;
    try { await db.deleteInvoice(invoice['id'] as int); if (mounted) setState(() {}); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); }
  }

  Future<void> _printInvoice(
    AppDatabase db,
    Map<String, Object?> invoice,
  ) async {
    final items = await db.rows(
      'SELECT p.name,u.name AS unit,ii.quantity,ii.unit_price,ii.line_total FROM invoice_items ii JOIN products p ON p.id=ii.product_id JOIN units u ON u.id=p.unit_id WHERE ii.invoice_id=?',
      [Variable(invoice['id'])],
    );
    final payments = await db.rows('SELECT wallet,amount,invoice_amount,exchange_rate FROM invoice_payments WHERE invoice_id=? ORDER BY id', [Variable(invoice['id'])]);
    final settings = await db.rows('SELECT key,value FROM app_settings');
    await PdfService.showInvoicePreview(context, {...invoice, 'payments': payments}, items, center: {for (final r in settings) '${r['key']}': r['value']});
  }

  Future<void> _editProduct(
      AppDatabase db, Map<String, Object?> product) async {
    var units = await db.rows('SELECT * FROM units ORDER BY name');
    if (units.isEmpty) {
      await db.exec("INSERT OR IGNORE INTO units(name) VALUES('قطعة')");
      units = await db.rows('SELECT * FROM units ORDER BY name');
    }
    final name = TextEditingController(text: '${product['name']}');
    final code = TextEditingController(text: '${product['code'] ?? ''}');
    final cost = TextEditingController(text: '${product['cost_price']}');
    final price = TextEditingController(text: '${product['sale_price']}');
    final state = <String, Object?>{
      'unit': product['unit_id'],
      'currency': product['currency']
    };
    final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                  title: const Text('تعديل بيانات المادة'),
                  content: SizedBox(
                      width: 440,
                      child: SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        _input(name, 'اسم المادة'),
                        _input(code, 'الكود / الباركود'),
                        _select('وحدة القياس', state, 'unit',
                            units.map((u) => [u['id'], u['name']]).toList()),
                        _choice(
                            'عملة التسعير', state, 'currency', ['SYP', 'USD']),
                        _input(cost, 'سعر التكلفة', numeric: true),
                        _input(price, 'سعر البيع', numeric: true),
                        const SizedBox(height: 8),
                        Text(
                            'الكمية الحالية: ${product['quantity']} — للقراءة فقط',
                            style: TextStyle(
                                color: Theme.of(ctx)
                                    .colorScheme
                                    .onSurfaceVariant)),
                      ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('إلغاء')),
                    FilledButton(
                        onPressed: () async {
                          final unit = state['unit'];
                          if (unit is! int) return;
                          await db.updateProduct(
                              id: product['id'] as int,
                              name: name.text,
                              code: code.text,
                              unit: unit,
                              currency: '${state['currency']}',
                              cost: double.tryParse(cost.text) ?? 0,
                              price: double.tryParse(price.text) ?? 0);
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        },
                        child: const Text('حفظ'))
                  ],
                )));
    if (saved == true && mounted) setState(() {});
    name.dispose();
    code.dispose();
    cost.dispose();
    price.dispose();
  }

  Widget _cash(
    AppDatabase db,
  ) =>
      FutureBuilder<List<List<Map<String, Object?>>>>(
        future: Future.wait([
          db.rows(
                'SELECT cashbox AS wallet,SUM(amount) AS total FROM cash_movements GROUP BY cashbox',
          ),
          db.rows('SELECT * FROM cash_movements ORDER BY id DESC'),
        ]),
        builder: (context, s) {
          if (!s.hasData)
            return const Center(child: CircularProgressIndicator());
          final balances = {
            for (final x in s.data![0]) x['wallet']: x['total']
          };
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  children: [
                    _stat('العام • ليرة سورية','${balances['GENERAL_SYP'] ?? 0} ل.س',Icons.payments_outlined),
                    _stat('العام • دولار','${balances['GENERAL_USD'] ?? 0} \$',Icons.attach_money),
                    _stat('شام كاش • ليرة سورية','${balances['SHAM_SYP'] ?? 0} ل.س',Icons.account_balance_wallet),
                    _stat('شام كاش • دولار','${balances['SHAM_USD'] ?? 0} \$',Icons.account_balance_wallet),
                    FilledButton.icon(onPressed: () => _transferCash(db), icon: const Icon(Icons.swap_horiz), label: const Text('مناقلة بين الصناديق')),
                  ],
                ),
              ),
              Expanded(
                child: s.data![1].isEmpty
                    ? _empty()
                    : Column(children: [
                        Expanded(child: ListView(
                          children: s.data![1].where((r) => r.values.any((v) => '$v'.toLowerCase().contains(listSearch.toLowerCase()))).map((r) => _row(db, r)).toList(),
                        )),
                        Padding(padding: const EdgeInsets.all(10), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث في حركة الصناديق', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => listSearch = v)))
                      ]),
              ),
            ],
          );
        },
      );

  Future<void> _transferCash(AppDatabase db) async {
    final amount = TextEditingController();
    var from = 'GENERAL_SYP', to = 'SHAM_SYP';
    final saved = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: const Text('مناقلة بين الصناديق'),
      content: SizedBox(width: 380, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: from, decoration: const InputDecoration(labelText: 'من صندوق'), items: _walletItems, onChanged: (v) => refresh(() { from = v ?? from; if (to == from) to = _otherWallet(from); })),
        DropdownButtonFormField<String>(value: to, decoration: const InputDecoration(labelText: 'إلى صندوق'), items: _walletItems, onChanged: (v) => refresh(() => to = v ?? to)),
        _input(amount, 'المبلغ', numeric: true),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تنفيذ المناقلة'))],
    )));
    if (saved == true) {
      try { await db.transferCash(from: from, to: to, amount: double.tryParse(amount.text) ?? 0); setState(() {}); }
      catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); }
    }
    amount.dispose();
  }
  Widget _reports(AppDatabase db) {
    final now = DateTime.now();
    final start = reportRange == 'مخصص'
        ? reportCustomRange?.start ?? DateTime(now.year, now.month)
        : reportRange == 'اليوم'
            ? DateTime(now.year, now.month, now.day)
            : reportRange == 'هذا الأسبوع'
                ? now.subtract(Duration(days: now.weekday - 1))
                : reportRange == 'هذا الشهر'
                    ? DateTime(now.year, now.month)
                    : DateTime(2000);
    final from = start.toIso8601String().substring(0, 10);
    final to = (reportRange == 'مخصص' ? reportCustomRange?.end ?? now : now)
        .toIso8601String()
        .substring(0, 10);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            children: ['SYP', 'USD']
                    .map((x) => ChoiceChip(
                        label: Text(x),
                        selected: reportCurrency == x,
                        onSelected: (_) => setState(() => reportCurrency = x)))
                    .toList() +
                ['اليوم', 'هذا الأسبوع', 'هذا الشهر', 'الكل', 'مخصص']
                    .map(
                      (x) => ChoiceChip(
                        label: Text(x),
                        selected: reportRange == x,
                        onSelected: (_) => x == 'مخصص'
                            ? _chooseReportRange()
                            : setState(() => reportRange = x),
                      ),
                    )
                    .toList(),
          ),
        ),
        FutureBuilder<List<Map<String, Object?>>>(
          future: db.rows('SELECT cashbox,COALESCE(SUM(amount),0) AS movement FROM cash_movements WHERE date(created_at) BETWEEN ? AND ? GROUP BY cashbox', [Variable(from), Variable(to)]),
          builder: (context, s) {
            if (!s.hasData) return const LinearProgressIndicator();
            final movement = {for (final row in s.data!) row['cashbox']: row['movement']};
            return Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final wallet in _walletIds) _stat('حركة ${_walletLabel(wallet)}', '${movement[wallet] ?? 0} ${wallet.endsWith('_USD') ? 'USD' : 'ل.س'}', Icons.account_balance_wallet_outlined),
            ]));
          },
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: db.rows(
              "SELECT ? currency,COALESCE((SELECT SUM(CASE WHEN kind='بيع' THEN total ELSE -total END) FROM invoices WHERE kind IN ('بيع','مرتجع مبيعات','سماح مبيعات') AND currency=? AND date(created_at) BETWEEN ? AND ?),0) sales,COALESCE((SELECT SUM((CASE WHEN i.kind='بيع' THEN 1 ELSE -1 END)*ii.quantity*ii.cost_price) FROM invoices i JOIN invoice_items ii ON ii.invoice_id=i.id WHERE i.kind IN ('بيع','مرتجع مبيعات') AND i.currency=? AND date(i.created_at) BETWEEN ? AND ?),0) cogs,COALESCE((SELECT SUM(discount) FROM invoices WHERE kind='بيع' AND currency=? AND date(created_at) BETWEEN ? AND ?),0) sales_discount,COALESCE((SELECT SUM(discount) FROM invoices WHERE kind='توريد' AND currency=? AND date(created_at) BETWEEN ? AND ?),0) purchase_discount",
              [
                Variable(reportCurrency),
                Variable(reportCurrency),
                Variable(from),
                Variable(to),
                Variable(reportCurrency),
                Variable(from),
                Variable(to),
                Variable(reportCurrency),
                Variable(from),
                Variable(to),
                Variable(reportCurrency),
                Variable(from),
                Variable(to)
              ],
            ),
            builder: (context, s) {
              if (!s.hasData)
                return const Center(child: CircularProgressIndicator());
              final rs = s.data!;
              if (rs.isEmpty) return _empty();
              return ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  for (final r in rs)
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: Future.wait([
                        db.rows(
                          'SELECT c.name,SUM(e.amount) AS amount FROM expenses e JOIN expense_categories c ON c.id=e.category_id WHERE e.currency=? AND date(e.created_at) BETWEEN ? AND ? GROUP BY c.id',
                          [
                            Variable(r['currency']),
                            Variable(from),
                            Variable(to),
                          ],
                        ),
                        db.rows(
                          'SELECT COALESCE(SUM(amount),0) AS amount FROM revenues WHERE currency=? AND date(created_at) BETWEEN ? AND ?',
                          [
                            Variable(r['currency']),
                            Variable(from),
                            Variable(to),
                          ],
                        ),
                        db.rows(
                          "SELECT 'سلف العمال' AS name,COALESCE(SUM(CASE WHEN kind='سلفة' THEN amount WHEN kind='تسديد سلفة' THEN -amount ELSE 0 END),0) AS amount FROM employee_transactions WHERE currency=? AND date(created_at) BETWEEN ? AND ?",
                          [Variable(r['currency']), Variable(from), Variable(to)],
                        ),
                      ]).then((x) => [...x[0], ...x[2], ...x[1]]),
                      builder: (context, e) {
                        final expenses = e.data == null
                            ? []
                            : e.data!.take(e.data!.length - 1).toList();
                        final revenue = e.data == null
                            ? 0
                            : (e.data!.isEmpty
                                ? 0
                                : e.data!.last['amount'] ?? 0);
                        double operating = 0, other = 0;
                        for (final ex in expenses) {
                          if (ex['name'] == 'المصاريف التشغيلية')
                            operating = (ex['amount'] as num).toDouble();
                          else
                            other += (ex['amount'] as num).toDouble();
                        }
                        final gross = (r['sales'] as num) - (r['cogs'] as num);
                        final net =
                            gross + (revenue as num) - operating - other;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'العملة ${r['currency']}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _metric('إجمالي المبيعات', r['sales']),
                                _metric('الخصم الممنوح للعملاء', r['sales_discount']),
                                _metric('الخصم المكتسب من الموردين', r['purchase_discount']),
                                _metric('تكلفة البضاعة المباعة', r['cogs']),
                                _metric('مجمل ربح المبيعات', gross),
                                _metric('المصاريف التشغيلية', operating),
                                _metric('المصاريف الأخرى', other),
                                _metric('الإيرادات المتنوعة', revenue),
                                const Divider(),
                                _metric('صافي الربح النهائي', net),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 14),
                  Text('الفترة: $from — $to'),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _chooseReportRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
      initialDateRange: reportCustomRange ??
          DateTimeRange(start: DateTime(now.year, now.month), end: now),
      helpText: 'حدد فترة التقرير',
    );
    if (range != null && mounted)
      setState(() {
        reportCustomRange = range;
        reportRange = 'مخصص';
      });
  }

  Widget _metric(String label, Object? val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(
              '${val ?? 0}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
  Widget _personDetails(
    AppDatabase db,
  ) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: db.rows('SELECT * FROM persons WHERE id=?', [
          Variable(selectedPerson!),
        ]),
        builder: (c, p) {
          if (!p.hasData)
            return const Center(child: CircularProgressIndicator());
          final person = p.data!.first;
          return FutureBuilder<List<Map<String, Object?>>>(
            future: db.rows(
              "SELECT i.id invoice_id,i.kind,CASE WHEN i.payment='نقدي' THEN 0 ELSE i.total-i.first_payment END AS amount,i.currency,i.created_at,'فاتورة رقم ' || i.id || ' • إجمالي ' || i.total || ' • مسدد ' || i.first_payment || ' • متبقي ' || CASE WHEN i.payment='نقدي' THEN 0 ELSE (i.total-i.first_payment) END || CASE WHEN i.discount>0 THEN ' • خصم ' || i.discount ELSE '' END || CASE WHEN i.first_payment>0 THEN ' • تفاصيل الدفعات: ' || COALESCE((SELECT group_concat(ip.wallet || ': ' || ip.amount || CASE WHEN ip.wallet LIKE '%_USD' THEN ' USD' ELSE ' SYP' END || ' (يعادل ' || ip.invoice_amount || ' ' || i.currency || CASE WHEN ip.exchange_rate IS NOT NULL THEN '، سعر ' || ip.exchange_rate ELSE '' END || ')', '، ') FROM invoice_payments ip WHERE ip.invoice_id=i.id),'') ELSE '' END AS memo,CASE WHEN i.kind IN ('بيع','مرتجع توريد','سماح مشتريات') THEN CASE WHEN i.payment='نقدي' THEN 0 ELSE i.total-i.first_payment END ELSE -CASE WHEN i.payment='نقدي' THEN 0 ELSE i.total-i.first_payment END END AS balance_delta FROM invoices i WHERE i.person_id=? UNION ALL SELECT NULL invoice_id,v.kind,COALESCE(v.converted_amount,v.amount) amount,CASE WHEN v.exchange_rate IS NOT NULL THEN v.converted_currency ELSE v.currency END currency,v.created_at,COALESCE(v.memo,'') || CASE WHEN v.exchange_rate IS NOT NULL THEN ' • سعر صرف ' || v.exchange_rate || ' • معادل ' || v.converted_amount || ' ' || v.converted_currency ELSE '' END AS memo,CASE WHEN v.kind LIKE '%قبض%' THEN -COALESCE(v.converted_amount,v.amount) WHEN v.kind='ديون قديمة' AND v.memo LIKE '%له%' THEN COALESCE(v.converted_amount,v.amount) WHEN v.kind='ديون قديمة' THEN -COALESCE(v.converted_amount,v.amount) ELSE COALESCE(v.converted_amount,v.amount) END AS balance_delta FROM vouchers v WHERE v.person_id=? ORDER BY created_at ASC",
              [Variable(selectedPerson!), Variable(selectedPerson!)],
            ),
            builder: (c, s) {
              if (!s.hasData)
                return const Center(child: CircularProgressIndicator());
              return Column(
                children: [
                  ListTile(
                    leading: IconButton(
                      onPressed: () => setState(() => selectedPerson = null),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                    title: Text('${person['name']}'),
                    subtitle: Text(
                      'الرصيد: ${person['balance_syp']} ل.س • ${person['balance_usd']} USD',
                    ),
                    trailing: IconButton(
                      tooltip: 'تصدير كشف PDF',
                      onPressed: () async {
                        final settings = await db.rows('SELECT key,value FROM app_settings');
                        final walletTotals = await db.rows("SELECT ip.wallet,SUM(CASE WHEN i.kind IN ('بيع','مرتجع توريد','سماح مشتريات') THEN ip.amount WHEN i.kind IN ('توريد','مرتجع مبيعات','سماح مبيعات') THEN -ip.amount ELSE 0 END) AS amount FROM invoice_payments ip JOIN invoices i ON i.id=ip.invoice_id WHERE i.person_id=? GROUP BY ip.wallet", [Variable(selectedPerson!)]);
                        final invoiceIds = s.data!.where((r)=>r['invoice_id']!=null).map((r)=>r['invoice_id'] as int).toList();
                        final invoiceItems=<int,List<Map<String,Object?>>>{};
                        for(final id in invoiceIds){invoiceItems[id]=await db.rows('SELECT p.name,u.name AS unit,ii.quantity,ii.unit_price,ii.line_total FROM invoice_items ii JOIN products p ON p.id=ii.product_id JOIN units u ON u.id=p.unit_id WHERE ii.invoice_id=? ORDER BY ii.id',[Variable(id)]);}
                        await PdfService.showStatementPreview(
                          context,
                          person['name'].toString(),
                          s.data!,
                          center: {for (final r in settings) '${r['key']}': r['value']},
                          balances: person,
                          walletTotals: {for (final row in walletTotals) '${row['wallet']}': row['amount']},
                          invoiceItems: invoiceItems,
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf),
                    ),
                  ),
                  Expanded(
                    child: s.data!.isEmpty
                        ? _empty()
                        : Column(children: [
                            Expanded(child: ListView(
                              children: _statementMovementCards(db,s.data!),
                            )),
                            Padding(padding: const EdgeInsets.all(10), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث في كشف الحساب', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => listSearch = v)))
                          ]),
                  ),
                ],
              );
            },
          );
        },
      );

  List<Widget> _statementMovementCards(AppDatabase db,List<Map<String,Object?>> rows) {
    final cumulative=<String,double>{};
    final widgets=<Widget>[];
    for(final r in rows){
      final currency='${r['currency']??'SYP'}';
      final delta=(r['balance_delta'] as num?)?.toDouble()??0;
      final balance=(cumulative[currency]??0)+delta;
      cumulative[currency]=balance;
      if(!'${r['memo']} ${r['kind']}'.toLowerCase().contains(listSearch.toLowerCase()))continue;
      widgets.add(Column(children:[
        Card(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:DataTable(
          columns:const[DataColumn(label:Text('التاريخ')),DataColumn(label:Text('النوع')),DataColumn(label:Text('البيان')),DataColumn(label:Text('مدين - عليه')),DataColumn(label:Text('دائن - له')),DataColumn(label:Text('الرصيد التراكمي'))],
          rows:[DataRow(cells:[DataCell(Text('${r['created_at']??''}')),DataCell(Text('${r['kind']??''}')),DataCell(SizedBox(width:220,child:Text('${r['memo']??''}',maxLines:2,overflow:TextOverflow.ellipsis))),DataCell(Text(delta>0?'$delta $currency':'')),DataCell(Text(delta<0?'${-delta} $currency':'')),DataCell(Text('${balance.toStringAsFixed(2)} $currency')),]),],
        ))),
        if(r['invoice_id']!=null) FutureBuilder<List<Map<String,Object?>>>(future:db.rows('SELECT p.name,u.name AS unit,ii.quantity,ii.unit_price,ii.line_total FROM invoice_items ii JOIN products p ON p.id=ii.product_id JOIN units u ON u.id=p.unit_id WHERE ii.invoice_id=? ORDER BY ii.id',[Variable(r['invoice_id'])]),builder:(c,it)=>it.hasData?Card(margin:const EdgeInsetsDirectional.only(start:28,bottom:8),child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:DataTable(columns:const[DataColumn(label:Text('اسم المادة')),DataColumn(label:Text('الوحدة')),DataColumn(label:Text('الكمية')),DataColumn(label:Text('السعر الإفرادي')),DataColumn(label:Text('الإجمالي'))],rows:it.data!.map((x)=>DataRow(cells:[DataCell(Text('${x['name']}')),DataCell(Text('${x['unit']}')),DataCell(Text('${x['quantity']}')),DataCell(Text('${x['unit_price']}')),DataCell(Text('${x['line_total']}'))])).toList()))):const SizedBox.shrink()),
      ]));
    }
    return widgets;
  }
  Widget _employeeDetails(
    AppDatabase db,
  ) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: db.rows('SELECT * FROM employees WHERE id=?', [
          Variable(selectedEmployee!),
        ]),
        builder: (c, s) {
          if (!s.hasData)
            return const Center(child: CircularProgressIndicator());
          final e = s.data!.first;
          return Column(
            children: [
              ListTile(
                leading: IconButton(
                  onPressed: () => setState(() => selectedEmployee = null),
                  icon: const Icon(Icons.arrow_forward),
                ),
                title: Text('${e['name']}'),
                subtitle: Text(
                  'السلف المتبقية: ${e['advance_balance']} ${e['currency']}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (k) => _employeeMove(db, e, k),
                  itemBuilder: (_) => [
                    'سلفة',
                    'تسديد سلفة',
                    'أجر',
                  ]
                      .map((x) => PopupMenuItem(value: x, child: Text(x)))
                      .toList(),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: db.rows(
                    'SELECT * FROM employee_transactions WHERE employee_id=? ORDER BY id DESC',
                    [Variable(selectedEmployee!)],
                  ),
                  builder: (c, t) => !t.hasData
                      ? const Center(child: CircularProgressIndicator())
                      : Column(children: [
                          Expanded(child: ListView(
                            children: t.data!.where((r) => r.values.any((v) => '$v'.toLowerCase().contains(listSearch.toLowerCase()))).map((r) => _row(db, r)).toList(),
                          )),
                          Padding(padding: const EdgeInsets.all(10), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث في سجل العامل', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => listSearch = v)))
                        ]),
                ),
              ),
            ],
          );
        },
      );
  Future<void> _addDialog(AppDatabase db) async {
    final titleCtrl = TextEditingController(),
        phoneCtrl = TextEditingController(),
        addressCtrl = TextEditingController(),
        notesCtrl = TextEditingController(),
        codeCtrl = TextEditingController(),
        costCtrl = TextEditingController(),
        priceCtrl = TextEditingController(),
        qtyCtrl = TextEditingController(),
        amountCtrl = TextEditingController(),
        discountCtrl = TextEditingController(),
        memoCtrl = TextEditingController(),
        jobCtrl = TextEditingController();
    var units = await db.rows('SELECT * FROM units ORDER BY name');
    if (units.isEmpty) {
      await db.exec("INSERT OR IGNORE INTO units(name) VALUES('قطعة')");
      units = await db.rows('SELECT * FROM units ORDER BY name');
    }
    final people = await db.rows('SELECT * FROM persons ORDER BY name');
    final products = await db.rows(
      'SELECT p.*,u.name AS unit FROM products p JOIN units u ON u.id=p.unit_id ORDER BY p.name',
    );
    final cats = await db.rows(
      'SELECT * FROM expense_categories ORDER BY name',
    );
    final employees = await db.rows('SELECT * FROM employees ORDER BY name');
    final balancesApproved = await db.settingEnabled('balances_approved');
    final stockApproved = await db.settingEnabled('stock_approved');
    final state = <String, Object?>{
      'type': 'كلاهما',
      'currency': 'SYP',
      'unit': units.isNotEmpty ? units.first['id'] : null,
      'category': cats.isNotEmpty ? cats.first['id'] : null,
      'person': people.isNotEmpty ? people.first['id'] : null,
      'employee': employees.isNotEmpty ? employees.first['id'] : null,
      'cashbox': 'GENERAL_SYP',
      'invoicePayments': <Map<String, Object?>>[],
      'kind': 'قبض',
      'direction': 'عليه',
      'oldDebtCurrency': 'SYP',
      'returnKind': 'مرتجع مبيعات',
      'rate': false,
      'product': products.isNotEmpty ? products.first['id'] : null,
      'cash': true,
    };
    final invoiceItems = <Map<String, Object?>>[];
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text('إضافة ${moduleNames[active]}'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ([
                    Module.persons,
                    Module.products,
                    Module.employees,
                    Module.units,
                  ].contains(active))
                    _input(
                      titleCtrl,
                      active == Module.persons
                          ? 'الاسم الكامل'
                          : active == Module.products
                              ? 'اسم المادة'
                              : active == Module.employees
                                  ? 'اسم العامل'
                                  : 'اسم الوحدة',
                    ),
                  if (active == Module.persons) ...[
                    _input(phoneCtrl, 'رقم الهاتف'),
                    _input(addressCtrl, 'العنوان'),
                    _choice('نوع الشخص', state, 'type', [
                      'عميل',
                      'مورد',
                      'كلاهما',
                    ]),
                    _input(notesCtrl, 'ملاحظات', max: 2),
                    if (!balancesApproved) ...[
                      _input(amountCtrl, 'ذمة قديمة', numeric: true),
                      _choice(
                          'الرصيد القديم', state, 'direction', ['عليه', 'له']),
                      _choice('عملة الذمة القديمة', state, 'oldDebtCurrency', ['SYP', 'USD']),
                    ],
                  ],
                  if (active == Module.products) ...[
                    _input(codeCtrl, 'الكود / الباركود (اختياري)'),
                    _select(
                      'وحدة القياس',
                      state,
                      'unit',
                      units.map((u) => [u['id'], u['name']]).toList(),
                    ),
                    _choice('عملة التسعير', state, 'currency', ['SYP', 'USD']),
                    _input(costCtrl, 'سعر التكلفة', numeric: true),
                    _input(priceCtrl, 'سعر البيع', numeric: true),
                    if (!stockApproved)
                      _input(qtyCtrl, 'الكمية الافتتاحية', numeric: true)
                    else
                      const Text('المخزون معتمد؛ الكمية الافتتاحية مقفلة'),
                  ],
                  if (active == Module.employees) ...[
                    _input(jobCtrl, 'المسمى الوظيفي'),
                    _input(phoneCtrl, 'رقم الهاتف'),
                    _input(priceCtrl, 'الأجر المتفق عليه', numeric: true),
                    _choice('العملة', state, 'currency', ['SYP', 'USD']),
                  ],
                  if (active == Module.units) _input(notesCtrl, ''),
                  if (active == Module.persons ||
                      active == Module.vouchers ||
                      active == Module.sales ||
                      active == Module.purchases ||
                      active == Module.returns)
                    _searchSelect(
                      'الشخص',
                      state,
                      'person',
                      people.map((p) => [p['id'], p['name']]).toList(),
                    ),
                  if (active == Module.vouchers) ...[
                    _choice('نوع السند', state, 'kind', ['قبض', 'دفع']),
                    _input(amountCtrl, 'المبلغ', numeric: true),
                    _choice('العملة', state, 'currency', ['SYP', 'USD'], onChanged: (v) => refresh(() => state['cashbox'] = 'GENERAL_${v ?? 'SYP'}')),
                    _choice('الصندوق', state, 'cashbox', _walletOptions('${state['currency']}')),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                          'تحويل إلى ${state['currency'] == 'SYP' ? 'USD' : 'SYP'}'),
                      value: state['rate'] as bool,
                      onChanged: (v) =>
                          refresh(() => state['rate'] = v ?? false),
                    ),
                    if (state['rate'] == true)
                      _input(
                        priceCtrl,
                        'سعر الصرف (ل.س لكل دولار)',
                        numeric: true,
                      ),
                    _input(memoCtrl, 'البيان'),
                  ],
                  if (active == Module.expenses) ...[
                    _searchSelect(
                      'التصنيف',
                      state,
                      'category',
                      cats.map((p) => [p['id'], p['name']]).toList(),
                    ),
                    _input(notesCtrl, 'تصنيف جديد (اختياري)'),
                    _input(amountCtrl, 'المبلغ', numeric: true),
                    _choice('العملة', state, 'currency', ['SYP', 'USD'], onChanged: (v) => refresh(() => state['cashbox'] = 'GENERAL_${v ?? 'SYP'}')),
                    _choice('الصندوق', state, 'cashbox', _walletOptions('${state['currency']}')),
                    _input(memoCtrl, 'البيان / السبب'),
                  ],
                  if (active == Module.revenues) ...[
                    _input(amountCtrl, 'المبلغ', numeric: true),
                    _choice('العملة', state, 'currency', ['SYP', 'USD'], onChanged: (v) => refresh(() => state['cashbox'] = 'GENERAL_${v ?? 'SYP'}')),
                    _choice('الصندوق', state, 'cashbox', _walletOptions('${state['currency']}')),
                    _input(memoCtrl, 'البيان / السبب'),
                  ],
                  if (active == Module.sales ||
                      active == Module.purchases ||
                      active == Module.returns) ...[
                    if (active == Module.returns)
                      _choice('نوع المرتجع', state, 'returnKind',
                          ['مرتجع مبيعات', 'مرتجع مشتريات', 'سماح مبيعات', 'سماح مشتريات']),
                    _choice('عملة الفاتورة', state, 'currency', ['SYP', 'USD']),
                    _input(discountCtrl, active == Module.sales ? 'خصم ممنوح' : 'خصم مكتسب', numeric: true, onChanged: (_) => refresh(() {})),
                    const Divider(),
                    for (var i = 0; i < invoiceItems.length; i++)
                      ListTile(
                        dense: true,
                        title: Text(
                          '${invoiceItems[i]['name']} • ${invoiceItems[i]['quantity']} × ${invoiceItems[i]['price']}',
                        ),
                        trailing: IconButton(
                          onPressed: () =>
                              refresh(() => invoiceItems.removeAt(i)),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    _input(qtyCtrl, 'كمية الصنف', numeric: true, onChanged: (_) => refresh(() {})),
                    _searchSelect(
                      'الصنف • تظهر وحدته',
                      state,
                      'product',
                      products
                          .map((p) => [p['id'], '${p['name']} (${p['unit']})'])
                          .toList(),
                      onSelection: () => refresh(() {}),
                    ),
                    if (products.where((p) => p['id'] == state['product']).isNotEmpty) ...[
                      Builder(builder: (_) {
                        final p = products.firstWhere((p) => p['id'] == state['product']);
                        final selling = active == Module.sales || ['مرتجع مبيعات', 'سماح مبيعات'].contains(state['returnKind']);
                        final unitPrice = selling ? p['sale_price'] as num : p['cost_price'] as num;
                        final q = double.tryParse(qtyCtrl.text) ?? 0;
                        return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Align(alignment: Alignment.centerRight, child: Text('سعر الوحدة: $unitPrice ${p['currency']}  •  إجمالي البند الحالي: ${q * unitPrice} ${p['currency']}')));
                      }),
                    ],
                    OutlinedButton.icon(
                      onPressed: () {
                        final matches = products.where(
                          (x) => x['id'] == state['product'],
                        );
                        final p = matches.isEmpty ? null : matches.first;
                        final q = double.tryParse(qtyCtrl.text) ?? 0;
                        if (p != null && q > 0) {
                          final selling = active == Module.sales ||
                              ['مرتجع مبيعات', 'سماح مبيعات'].contains(state['returnKind']);
                          final unitPrice =
                              selling ? p['sale_price'] : p['cost_price'];
                          refresh(
                            () => invoiceItems.add({
                              'product': p['id'],
                              'name': p['name'],
                              'quantity': q,
                              'price': unitPrice,
                              'cost': p['cost_price'],
                            }),
                          );
                        }
                        qtyCtrl.clear();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة الصنف'),
                    ),
                    Text('عدد الأصناف: ${invoiceItems.length}'),
                    if (invoiceItems.isNotEmpty)
                      Text(
                          'الإجمالي: ${invoiceItems.fold<double>(0, (a, x) => a + (x['quantity'] as num) * (x['price'] as num))} • الصافي بعد الخصم: ${invoiceItems.fold<double>(0, (a, x) => a + (x['quantity'] as num) * (x['price'] as num)) - (double.tryParse(discountCtrl.text) ?? 0)}'),
                    FilledButton.icon(
                      icon: const Icon(Icons.payments_outlined),
                      label: Text('تسجيل دفعة • ${(state['invoicePayments'] as List<Map<String, Object?>>).length} حركة'),
                      onPressed: () async {
                        final gross = invoiceItems.fold<double>(0, (sum, x) => sum + (x['quantity'] as num) * (x['price'] as num));
                        final total = gross - (double.tryParse(discountCtrl.text) ?? 0);
                        final entered = await _showInvoicePayments(dialogContext: ctx, invoiceCurrency: '${state['currency']}', invoiceTotal: total, initial: state['invoicePayments'] as List<Map<String, Object?>>);
                        if (entered != null) refresh(() => state['invoicePayments'] = entered);
                      },
                    ),
                  ],
                  if (active == Module.reports) const Text(''),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  switch (active) {
                    case Module.persons:
                      await db.addPerson(
                        titleCtrl.text,
                        phoneCtrl.text,
                        addressCtrl.text,
                        '${state['type']}',
                        notesCtrl.text,
                      );
                      if ((double.tryParse(amountCtrl.text) ?? 0) > 0) {
                        final id =
                            (await db.rows('SELECT last_insert_rowid() id'))
                                .first['id'] as int;
                        if (!balancesApproved)
                          await db.addOldDebt(id, double.parse(amountCtrl.text),
                              '${state['direction']}', '${state['oldDebtCurrency']}');
                      }
                      break;
                    case Module.products:
                      final selectedUnit = state['unit'];
                      if (titleCtrl.text.trim().isEmpty) {
                        throw Exception('أدخل اسم المادة');
                      }
                      if (selectedUnit is! int) {
                        throw Exception('اختر وحدة القياس');
                      }
                      await db.addProduct(
                        titleCtrl.text.trim(),
                        codeCtrl.text,
                        selectedUnit,
                        '${state['currency']}',
                        double.tryParse(costCtrl.text) ?? 0,
                        double.tryParse(priceCtrl.text) ?? 0,
                        stockApproved ? 0 : double.tryParse(qtyCtrl.text) ?? 0,
                      );
                      break;
                    case Module.units:
                      if (notesCtrl.text.trim().isNotEmpty)
                        await db.exec('INSERT INTO units(name) VALUES(?)', [
                          Variable(notesCtrl.text),
                        ]);
                      break;
                    case Module.employees:
                      await db.exec(
                        'INSERT INTO employees(name,job_title,phone,wage,currency) VALUES(?,?,?,?,?)',
                        [
                          Variable(titleCtrl.text),
                          Variable(jobCtrl.text),
                          Variable(phoneCtrl.text),
                          Variable(double.tryParse(priceCtrl.text) ?? 0),
                          Variable(state['currency']),
                        ],
                      );
                      break;
                    case Module.vouchers:
                      final rate = state['rate'] == true
                          ? double.tryParse(priceCtrl.text)
                          : null;
                      if (state['rate'] == true && (rate == null || rate <= 0))
                        throw Exception('أدخل سعر صرف صحيحاً');
                      await db.saveVoucher(
                        kind: '${state['kind']}',
                        person: state['person'] as int,
                        amount: double.tryParse(amountCtrl.text) ?? 0,
                        currency: '${state['currency']}',
                        memo: memoCtrl.text,
                        rate: rate,
                        cashbox: '${state['cashbox']}',
                      );
                      break;
                    case Module.expenses:
                      var cat = state['category'] as int?;
                      if (notesCtrl.text.trim().isNotEmpty) {
                        await db.exec(
                          'INSERT INTO expense_categories(name) VALUES(?)',
                          [Variable(notesCtrl.text.trim())],
                        );
                        cat = (await db.rows(
                          'SELECT id FROM expense_categories WHERE name=?',
                          [Variable(notesCtrl.text.trim())],
                        ))
                            .first['id'] as int;
                      }
                      if (cat != null)
                        await db.saveExpense(
                          category: cat,
                          amount: double.tryParse(amountCtrl.text) ?? 0,
                          currency: '${state['currency']}',
                          memo: memoCtrl.text,
                          cashbox: '${state['cashbox']}',
                        );
                      break;
                    case Module.revenues:
                      await db.saveRevenue(
                        double.tryParse(amountCtrl.text) ?? 0,
                        '${state['currency']}',
                        memoCtrl.text,
                        cashbox: '${state['cashbox']}',
                      );
                      break;
                    case Module.sales:
                    case Module.purchases:
                    case Module.returns:
                      if (invoiceItems.isEmpty)
                        throw Exception('أضف صنفاً واحداً على الأقل');
                      await db.saveInvoice(
                        kind: active == Module.returns
                            ? (state['returnKind'] == 'مرتجع مشتريات' ? 'مرتجع توريد' : '${state['returnKind']}')
                            : active == Module.sales
                                ? 'بيع'
                                : 'توريد',
                        person: state['person'] as int,
                        currency: '${state['currency']}',
                        payments: state['invoicePayments'] as List<Map<String, Object?>>,
                        items: invoiceItems,
                        discount: double.tryParse(discountCtrl.text) ?? 0,
                      );
                      break;
                    default:
                      break;
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted)
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          e.toString().replaceFirst('Exception: ', ''),
                        ),
                      ),
                    );
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (result == true && mounted) setState(() {});
    for (final c in [
      titleCtrl,
      phoneCtrl,
      addressCtrl,
      notesCtrl,
      codeCtrl,
      costCtrl,
      priceCtrl,
      qtyCtrl,
      amountCtrl,
      discountCtrl,
      memoCtrl,
      jobCtrl,
    ]) {
      c.dispose();
    }
  }

  Widget _input(
    TextEditingController c,
    String label, {
    bool numeric = false,
    int max = 1,
    ValueChanged<String>? onChanged,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: TextField(
          controller: c,
          onChanged: onChanged,
          maxLines: max,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
      );
  Widget _choice(
    String label,
    Map<String, Object?> state,
    String key,
    List<String> options, {
    ValueChanged<String?>? onChanged,
  }
  ) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: DropdownButtonFormField<String>(
          value: state[key] as String,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: options
          .map((x) => DropdownMenuItem(value: x, child: Text(switch (x) { 'GENERAL' => 'الصندوق العام', 'SHAM_CASH' => 'شام كاش', 'SYP' => 'ليرة سورية', 'USD' => 'دولار أمريكي', _ => _walletLabel(x) })))
              .toList(),
          onChanged: (x) { state[key] = x; onChanged?.call(x); },
        ),
      );
  Widget _select(
    String label,
    Map<String, Object?> state,
    String key,
    List<List<Object?>> options,
  ) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: DropdownButtonFormField<Object?>(
          value: state[key],
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: options
              .map(
                (x) => DropdownMenuItem<Object?>(
                    value: x[0], child: Text('${x[1]}')),
              )
              .toList(),
          onChanged: (x) => state[key] = x,
        ),
      );
  Widget _searchSelect(String label, Map<String, Object?> state, String key,
          List<List<Object?>> options, {void Function()? onSelection}) =>
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Autocomplete<List<Object?>>(
              displayStringForOption: (o) => '${o[1]}',
              optionsBuilder: (v) => options.where((o) =>
                  '${o[1]}'.toLowerCase().contains(v.text.toLowerCase())),
              onSelected: (v) { state[key] = v[0]; onSelection?.call(); },
              fieldViewBuilder: (context, controller, focus, onSubmit) {
                if (controller.text.isEmpty && state[key] != null) {
                  final match = options.where((x) => x[0] == state[key]);
                  if (match.isNotEmpty) controller.text = '${match.first[1]}';
                }
                return TextField(
                    controller: controller,
                    focusNode: focus,
                    onChanged: (text) {
                      final selected = options.where((x) => x[0] == state[key]);
                      if (selected.isEmpty || '${selected.first[1]}' != text) {
                        state[key] = null;
                      }
                    },
                    decoration: InputDecoration(
                        labelText: label,
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: const Icon(Icons.search)));
              },
              optionsViewBuilder: (context, select, opts) => Align(
                  alignment: Alignment.topRight,
                  child: Material(
                      elevation: 4,
                      child: SizedBox(
                          height: 220,
                          width: 300,
                          child: ListView(
                              children: opts
                                  .map((o) => ListTile(
                                      title: Text('${o[1]}'),
                                      onTap: () => select(o)))
                                  .toList()))))));
  Future<void> _employeeMove(
    AppDatabase db,
    Map<String, Object?> e,
    String kind,
  ) async {
    final c = TextEditingController();
    final currency = '${e['currency']}';
    var cashbox = currency == 'USD' ? 'GENERAL_USD' : 'GENERAL_SYP';
    final amount = await showDialog<double>(
      context: context,
      builder: (cxt) => StatefulBuilder(builder: (cxt, refresh) => AlertDialog(
        title: Text('$kind • ${e['name']}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _input(c, 'المبلغ', numeric: true),
          DropdownButton<String>(value: cashbox, items: _walletOptions(currency).map((w) => DropdownMenuItem(value: w, child: Text(_walletLabel(w)))).toList(), onChanged: (v) => refresh(() => cashbox = v ?? cashbox)),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(cxt),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(cxt, double.tryParse(c.text) ?? 0),
            child: const Text('حفظ'),
          ),
        ],
      )),
    );
    if (amount != null && amount > 0) {
      await db.saveEmployeeMove(
        e['id'] as int,
        '${e['name']}',
        kind,
        amount,
        currency,
        cashbox: cashbox,
      );
      setState(() {});
    }
    c.dispose();
  }
}
