import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/database_provider.dart';

class MtnScreen extends ConsumerStatefulWidget {
  const MtnScreen({super.key});
  @override
  ConsumerState<MtnScreen> createState() => _MtnScreenState();
}

class _MtnScreenState extends ConsumerState<MtnScreen> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 4, vsync: this)..addListener(() => setState((){}));
  final search = TextEditingController();
  @override
  void dispose() { tabs.dispose(); search.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final db=ref.watch(databaseProvider);
    return Column(children:[TabBar(controller:tabs,isScrollable:true,tabs:const[Tab(text:'السيارات'),Tab(text:'السائقون'),Tab(text:'إيرادات MTN'),Tab(text:'مصروفات MTN')]), Expanded(child:TabBarView(controller:tabs,children:[_vehicles(db),_drivers(db),_categories(db,true),_categories(db,false)]))]);
  }
  Widget _searchBox()=>Padding(padding:const EdgeInsets.all(10),child:TextField(controller:search,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'بحث',border:OutlineInputBorder(),isDense:true),onChanged:(_)=>setState((){})));
  Widget _vehicles(db)=>FutureBuilder<List<Map<String,Object?>>>(future:db.rows('SELECT * FROM mtn_vehicles ORDER BY name'),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final rows=s.data!.where((x)=>x.values.any((v)=>'$v'.toLowerCase().contains(search.text.toLowerCase()))).toList();return Column(children:[_searchBox(),Expanded(child:ListView(children:rows.map((v)=>ListTile(title:Text('${v['name']}'),subtitle:Text('${v['plate']??''} • ${v['color']??''} • ${v['model']??''}'),onTap:()=>_vehicle(v))).toList())),_addButton('إضافة سيارة',()=>_vehicle(null))]);});
  Future<void> _vehicle(Map<String,Object?>? v) async {final cs=[for(final k in ['name','plate','color','model','notes'])TextEditingController(text:'${v?[k]??''}')];final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(v==null?'إضافة سيارة':'تعديل سيارة'),content:Column(mainAxisSize:MainAxisSize.min,children:[for(var i=0;i<cs.length;i++)_field(cs[i],['اسم السيارة','رقم اللوحة','اللون','النوع / الموديل','ملاحظات'][i])]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))]));if(ok==true){if(v==null)await ref.read(databaseProvider).exec('INSERT INTO mtn_vehicles(name,plate,color,model,notes) VALUES(?,?,?,?,?)',cs.map((x)=>Variable(x.text)).toList());else await ref.read(databaseProvider).exec('UPDATE mtn_vehicles SET name=?,plate=?,color=?,model=?,notes=? WHERE id=?',[...cs.map((x)=>Variable(x.text)),Variable(v['id'])]);setState((){});}for(final x in cs)x.dispose();}
  Widget _drivers(db)=>FutureBuilder<List<Map<String,Object?>>>(future:db.rows('SELECT * FROM mtn_drivers ORDER BY name'),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final rows=s.data!.where((x)=>x.values.any((v)=>'$v'.toLowerCase().contains(search.text.toLowerCase()))).toList();return Column(children:[_searchBox(),Expanded(child:ListView(children:rows.map((d)=>Card(child:ListTile(title:Text('${d['name']}'),subtitle:Text('${d['phone']??''} • المعاون: ${d['assistant_name']??''}'),onTap:()=>_details(d),trailing:Wrap(children:[IconButton(tooltip:'سجل',onPressed:()=>_job(d),icon:const Icon(Icons.note_add)),IconButton(tooltip:'دفع أجور',onPressed:()=>_pay(d),icon:const Icon(Icons.payments))])))).toList())),_addButton('إضافة سائق',_driver)]);});
  Future<void> _driver() async {final cs=List.generate(4,(_)=>TextEditingController());final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('إضافة سائق'),content:Column(mainAxisSize:MainAxisSize.min,children:[for(var i=0;i<4;i++)_field(cs[i],['اسم السائق','رقم الهاتف','اسم المعاون','هاتف المعاون'][i])]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))]));if(ok==true)await ref.read(databaseProvider).exec('INSERT INTO mtn_drivers(name,phone,assistant_name,assistant_phone) VALUES(?,?,?,?)',cs.map((x)=>Variable(x.text)).toList());for(final x in cs)x.dispose();setState((){});}
  Future<void> _job(Map<String,Object?> d) async {final cs=[TextEditingController(text:DateTime.now().toIso8601String().substring(0,10)),TextEditingController(),TextEditingController()];final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text('سجل مهمة • ${d['name']}'),content:Column(mainAxisSize:MainAxisSize.min,children:[_field(cs[0],'التاريخ'),_field(cs[1],'كمية المهمة',numeric:true),_field(cs[2],'كمية الدبول الفعلية',numeric:true)]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))]));if(ok==true)await ref.read(databaseProvider).recordDriverJob(d['id'] as int,cs[0].text,double.tryParse(cs[1].text)??0,double.tryParse(cs[2].text)??0);for(final x in cs)x.dispose();setState((){});}
  Future<void> _pay(Map<String,Object?> d) async {
    final db = ref.read(databaseProvider);
    final jobs = await db.rows('SELECT * FROM mtn_driver_jobs WHERE driver_id=? AND settled=0 ORDER BY job_date', [Variable(d['id'])]);
    if (jobs.isEmpty) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا توجد سجلات مستحقة'))); return; }
    final selected = <int>{};
    final amount = TextEditingController();
    var currency = 'SYP';
    var cashbox = 'GENERAL_SYP';
    final ok = await showDialog<bool>(context: context, builder: (c) => StatefulBuilder(builder: (c, refresh) => AlertDialog(
      title: Text('دفع أجور • ${d['name']}'),
      content: SizedBox(width: 450, child: Column(mainAxisSize: MainAxisSize.min, children: [
        ...jobs.map((j) => CheckboxListTile(value: selected.contains(j['id']), title: Text('${j['job_date']} • مهمة ${j['task_qty']} • دبول ${j['actual_dabol_qty']}'), onChanged: (v) => refresh(() => v == true ? selected.add(j['id'] as int) : selected.remove(j['id'] as int)))),
        _field(amount, 'مبلغ الأجر', numeric: true),
        DropdownButton<String>(value: currency, items: ['SYP', 'USD'].map((x) => DropdownMenuItem(value: x, child: Text(x == 'SYP' ? 'ليرة سورية' : 'دولار أمريكي'))).toList(), onChanged: (x) => refresh(() { currency = x ?? 'SYP'; cashbox = currency == 'USD' ? 'GENERAL_USD' : 'GENERAL_SYP'; })),
        DropdownButton<String>(value: cashbox, items: (currency == 'USD' ? ['GENERAL_USD', 'SHAM_USD'] : ['GENERAL_SYP', 'SHAM_SYP']).map((x) => DropdownMenuItem(value: x, child: Text(x == 'GENERAL_USD' ? 'عام — دولار' : x == 'SHAM_USD' ? 'شام كاش — دولار' : x == 'GENERAL_SYP' ? 'عام — ليرة سورية' : 'شام كاش — ليرة سورية'))).toList(), onChanged: (x) => refresh(() => cashbox = x ?? cashbox)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد الدفع'))],
    )));
    if (ok == true) { try { await db.payDriverJobs(driver: d['id'] as int, jobs: selected.toList(), amount: double.tryParse(amount.text) ?? 0, currency: currency, cashbox: cashbox); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); } }
    amount.dispose();
    setState(() {});
  }
  Future<void> _details(Map<String,Object?> d) async {final db=ref.read(databaseProvider);final jobs=await db.rows('SELECT * FROM mtn_driver_jobs WHERE driver_id=? ORDER BY job_date DESC',[Variable(d['id'])]);final wages=await db.rows('SELECT * FROM mtn_driver_payments WHERE driver_id=? ORDER BY created_at DESC',[Variable(d['id'])]);if(!mounted)return;showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text('ملف ${d['name']}'),content:SizedBox(width:500,child:ListView(shrinkWrap:true,children:[const Text('السجلات التي له'),for(final j in jobs)ListTile(title:Text('${j['job_date']} • مهمة ${j['task_qty']} • دبول ${j['actual_dabol_qty']}'),subtitle:Text(j['settled']==1?'تمت المحاسبة':'غير محاسب')),const Divider(),const Text('الأجور المدفوعة'),for(final w in wages)ListTile(title:Text('${w['amount']} ${w['currency']}'),subtitle:Text('${w['created_at']}'))])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إغلاق'))]));}
  Widget _categories(db,bool revenue)=>FutureBuilder<List<Map<String,Object?>>>(future:db.rows('SELECT * FROM ${revenue?'mtn_revenue_categories':'mtn_expense_categories'} ORDER BY name'),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final rows=s.data!.where((x)=>x.values.any((v)=>'$v'.toLowerCase().contains(search.text.toLowerCase()))).toList();return Column(children:[_searchBox(),Expanded(child:ListView(children:rows.map((x)=>ListTile(title:Text('${x['name']}'),trailing:IconButton(icon:const Icon(Icons.add_circle_outline),onPressed:()=>_movement(revenue,x)))).toList())),_addButton('إضافة نوع',()=>_category(revenue))]);});
  Future<void> _category(bool revenue) async {final c=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(x)=>AlertDialog(title:const Text('إضافة نوع'),content:_field(c,'الاسم'),actions:[TextButton(onPressed:()=>Navigator.pop(x,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(x,true),child:const Text('حفظ'))]));if(ok==true&&c.text.trim().isNotEmpty){final db=ref.read(databaseProvider);await db.exec('INSERT INTO ${revenue?'mtn_revenue_categories':'mtn_expense_categories'}(name) VALUES(?)',[Variable(c.text.trim())]);if(!revenue)await db.exec('INSERT OR IGNORE INTO expense_categories(name) VALUES(?)',[Variable(c.text.trim())]);}c.dispose();setState((){});}
  Future<void> _movement(bool revenue, Map<String, Object?> cat) async {
    final amount = TextEditingController(), memo = TextEditingController(), date = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    var currency = 'SYP';
    var cashbox = 'GENERAL_SYP';
    final ok = await showDialog<bool>(context: context, builder: (c) => StatefulBuilder(builder: (c, refresh) => AlertDialog(
      title: Text('${revenue ? 'إيراد' : 'مصروف'} ${cat['name']}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _field(amount, 'المبلغ', numeric: true), _field(date, 'التاريخ'), _field(memo, 'السبب / البيان'),
        DropdownButton<String>(value: currency, items: ['SYP', 'USD'].map((x) => DropdownMenuItem(value: x, child: Text(x == 'SYP' ? 'ليرة سورية' : 'دولار أمريكي'))).toList(), onChanged: (x) => refresh(() { currency = x ?? 'SYP'; cashbox = currency == 'USD' ? 'GENERAL_USD' : 'GENERAL_SYP'; })),
        DropdownButton<String>(value: cashbox, items: (currency == 'USD' ? ['GENERAL_USD', 'SHAM_USD'] : ['GENERAL_SYP', 'SHAM_SYP']).map((x) => DropdownMenuItem(value: x, child: Text(x == 'GENERAL_USD' ? 'عام — دولار' : x == 'SHAM_USD' ? 'شام كاش — دولار' : x == 'GENERAL_SYP' ? 'عام — ليرة سورية' : 'شام كاش — ليرة سورية'))).toList(), onChanged: (x) => refresh(() => cashbox = x ?? cashbox)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ'))],
    )));
    if (ok == true) await ref.read(databaseProvider).saveMtnMovement(revenue: revenue, category: cat['id'] as int, amount: double.tryParse(amount.text) ?? 0, currency: currency, memo: memo.text, date: DateTime.tryParse(date.text), cashbox: cashbox);
    amount.dispose(); memo.dispose(); date.dispose(); setState(() {});
  }
  Widget _addButton(String label,VoidCallback onTap)=>Padding(padding:const EdgeInsets.all(10),child:FilledButton.icon(onPressed:onTap,icon:const Icon(Icons.add),label:Text(label)));
  Widget _field(TextEditingController c,String label,{bool numeric=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:4),child:TextField(controller:c,keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder(),isDense:true)));
}
