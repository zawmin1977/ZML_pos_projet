import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ZmlDb.instance.init();
  runApp(const ZmlApp());
}

class ZmlDb {
  ZmlDb._();
  static final instance = ZmlDb._();
  late Database db;
  Future<void> init() async {
    final path = p.join(await getDatabasesPath(), 'zml_pos.db');
    db = await openDatabase(path, version: 1, onCreate: (d, v) async {
      await d.execute('''CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, barcode TEXT, price REAL NOT NULL, cost REAL NOT NULL DEFAULT 0, stock INTEGER NOT NULL DEFAULT 0)''');
      await d.execute('''CREATE TABLE sales(id INTEGER PRIMARY KEY AUTOINCREMENT, total REAL NOT NULL, created_at TEXT NOT NULL, payment TEXT NOT NULL)''');
      await d.execute('''CREATE TABLE sale_items(id INTEGER PRIMARY KEY AUTOINCREMENT, sale_id INTEGER, product_id INTEGER, name TEXT, qty INTEGER, price REAL)''');
      await d.insert('products', {'name':'အင်္ကျီ','barcode':'1001','price':15000,'cost':9000,'stock':20});
      await d.insert('products', {'name':'ဘောင်းဘီ','barcode':'1002','price':22000,'cost':14000,'stock':12});
      await d.insert('products', {'name':'ဝမ်းဆက်','barcode':'1003','price':35000,'cost':23000,'stock':8});
    });
  }
  Future<List<Map<String,Object?>>> products()=>db.query('products',orderBy:'name');
  Future<List<Map<String,Object?>>> sales()=>db.query('sales',orderBy:'id DESC',limit:100);
  Future<void> addProduct(String name,String barcode,double price,double cost,int stock) async {
    await db.insert('products',{'name':name,'barcode':barcode,'price':price,'cost':cost,'stock':stock});
  }
  Future<void> checkout(List<CartLine> cart,String payment) async {
    await db.transaction((txn) async {
      final total=cart.fold<double>(0,(s,e)=>s+e.price*e.qty);
      final saleId=await txn.insert('sales',{'total':total,'created_at':DateTime.now().toIso8601String(),'payment':payment});
      for(final line in cart){
        await txn.insert('sale_items',{'sale_id':saleId,'product_id':line.id,'name':line.name,'qty':line.qty,'price':line.price});
        await txn.rawUpdate('UPDATE products SET stock = MAX(0, stock - ?) WHERE id = ?',[line.qty,line.id]);
      }
    });
  }
}
class CartLine {
  CartLine(this.id,this.name,this.price,this.qty);
  final int id; final String name; final double price; int qty;
}
class ZmlApp extends StatelessWidget {
  const ZmlApp({super.key});
  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,title:'ZML POS',
    theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff176b58)),useMaterial3:true),
    home:const HomePage());
}
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab=0; final cart=<CartLine>[]; bool english=false;
  String tr(String mm,String en)=>english?en:mm;
  double get total=>cart.fold(0,(s,e)=>s+e.price*e.qty);
  void refresh()=>setState((){});
  void add(Map<String,Object?> item){
    final id=item['id'] as int; final i=cart.indexWhere((e)=>e.id==id);
    setState(()=>i>=0?cart[i].qty++:cart.add(CartLine(id,item['name'] as String,(item['price'] as num).toDouble(),1)));
  }
  @override Widget build(BuildContext context){
    final labels=[tr('အရောင်း','Sales'),tr('ကုန်ပစ္စည်း','Items'),tr('စာရင်း','Reports'),tr('ဆက်တင်','Settings')];
    return Scaffold(
      appBar:AppBar(title:const Row(children:[Icon(Icons.point_of_sale),SizedBox(width:9),Text('ZML POS')]),actions:[Padding(padding:const EdgeInsets.only(right:12),child:Center(child:Text(labels[tab])))]),
      body:IndexedStack(index:tab,children:[salesView(),itemsView(),reportsView(),settingsView()]),
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:[
        NavigationDestination(icon:const Icon(Icons.shopping_cart_outlined),label:tr('အရောင်း','Sales')),
        NavigationDestination(icon:const Icon(Icons.inventory_2_outlined),label:tr('ပစ္စည်း','Items')),
        NavigationDestination(icon:const Icon(Icons.analytics_outlined),label:tr('စာရင်း','Reports')),
        NavigationDestination(icon:const Icon(Icons.settings_outlined),label:tr('ဆက်တင်','Settings')),
      ]));
  }
  Widget salesView()=>Column(children:[
    Expanded(child:FutureBuilder(future:ZmlDb.instance.products(),builder:(c,s){
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      final items=s.data!;
      return GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:1.35,crossAxisSpacing:10,mainAxisSpacing:10),itemCount:items.length,itemBuilder:(c,i){
        final x=items[i];
        return Card(child:InkWell(borderRadius:BorderRadius.circular(12),onTap:()=>add(x),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          Text('${x['name']}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
          Text('Stock: ${x['stock']}'),
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('${money(x['price'])} Ks',style:const TextStyle(fontWeight:FontWeight.w700)),const Icon(Icons.add_circle,color:Color(0xff176b58))])
        ]))));
      });
    })),
    Container(color:Theme.of(context).colorScheme.surfaceContainer,padding:const EdgeInsets.all(12),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('${tr('ပစ္စည်း','Cart')} (${cart.length})'),Text('${tr('စုစုပေါင်း','Total')}: ${money(total)} Ks',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold))]),
      if(cart.isNotEmpty)...[
        SizedBox(height:70,child:ListView(scrollDirection:Axis.horizontal,children:cart.map((e)=>SizedBox(width:160,child:Card(child:Padding(padding:const EdgeInsets.all(6),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          Text(e.name,maxLines:1),Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            IconButton(onPressed:()=>setState(()=>e.qty>1?e.qty--:cart.remove(e)),icon:const Icon(Icons.remove_circle_outline)),
            Text('${e.qty}'),
            IconButton(onPressed:()=>setState(()=>e.qty++),icon:const Icon(Icons.add_circle_outline))
          ])
        ])))).toList())),
        SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:checkout,icon:const Icon(Icons.payments),label:Text(tr('ငွေရှင်းမည်','CHECKOUT'))))
      ]else const Padding(padding:EdgeInsets.all(12),child:Text('ကုန်ပစ္စည်းကိုနှိပ်ပြီး အရောင်းစာရင်းထဲထည့်ပါ'))
    ]))
  ]);
  Future<void> checkout() async {
    if(cart.isEmpty)return;
    final pay=await showModalBottomSheet<String>(context:context,builder:(c)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
      Padding(padding:const EdgeInsets.all(16),child:Text('${tr('ပေးချေရမည့်ငွေ','Amount due')}: ${money(total)} Ks',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),
      ListTile(leading:const Icon(Icons.money),title:Text(tr('ငွေသား','Cash')),onTap:()=>Navigator.pop(c,'Cash')),
      ListTile(leading:const Icon(Icons.account_balance),title:Text(tr('အခြား','Other')),onTap:()=>Navigator.pop(c,'Other'))
    ])));
    if(pay==null)return;
    final lines=cart.map((e)=>CartLine(e.id,e.name,e.price,e.qty)).toList(); final sum=total;
    await ZmlDb.instance.checkout(lines,pay); setState(()=>cart.clear());
    if(!mounted)return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('အရောင်းအောင်မြင်ပါသည်')));
    await ReceiptPrinter.printReceipt(sum,lines,pay); refresh();
  }
  Widget itemsView()=>FutureBuilder(future:ZmlDb.instance.products(),builder:(c,s){
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    final list=s.data!;
    return Scaffold(backgroundColor:Colors.transparent,body:ListView.builder(itemCount:list.length,itemBuilder:(c,i){
      final x=list[i];return ListTile(leading:const CircleAvatar(child:Icon(Icons.checkroom)),title:Text('${x['name']}'),subtitle:Text('Barcode: ${x['barcode']??'-'} • Stock: ${x['stock']}'),trailing:Text('${money(x['price'])} Ks'));
    }),floatingActionButton:FloatingActionButton.extended(onPressed:addItem,label:Text(tr('ပစ္စည်းထည့်ရန်','Add item')),icon:const Icon(Icons.add)));
  });
  Future<void> addItem() async {
    final name=TextEditingController(),barcode=TextEditingController(),price=TextEditingController(),cost=TextEditingController(),stock=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(tr('ပစ္စည်းအသစ်','New item')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      field(name,tr('ပစ္စည်းအမည်','Name')),field(barcode,'Barcode'),field(price,tr('ရောင်းဈေး','Price'),numeric:true),field(cost,tr('ဝယ်ဈေး','Cost'),numeric:true),field(stock,tr('လက်ကျန်','Stock'),numeric:true)
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(tr('မလုပ်တော့','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(tr('သိမ်းမည်','Save')))]));
    if(ok==true&&name.text.trim().isNotEmpty){await ZmlDb.instance.addProduct(name.text.trim(),barcode.text.trim(),double.tryParse(price.text)??0,double.tryParse(cost.text)??0,int.tryParse(stock.text)??0);refresh();}
  }
  Widget field(TextEditingController c,String label,{bool numeric=false})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,keyboardType:numeric?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder())));
  Widget reportsView()=>FutureBuilder(future:ZmlDb.instance.sales(),builder:(c,s){
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    final sales=s.data!;final sum=sales.fold<double>(0,(v,e)=>v+(e['total'] as num).toDouble());
    return Column(children:[
      Card(margin:const EdgeInsets.all(12),child:ListTile(title:Text(tr('စုစုပေါင်းအရောင်း','Total sales')),subtitle:Text('${sales.length} ${tr('ကြိမ်','transactions')}'),trailing:Text('${money(sum)} Ks',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)))),
      Expanded(child:ListView.builder(itemCount:sales.length,itemBuilder:(c,i){final x=sales[i];return ListTile(leading:const Icon(Icons.receipt_long),title:Text('Sale #${x['id']}'),subtitle:Text('${x['created_at']} • ${x['payment']}'),trailing:Text('${money(x['total'])} Ks'));}))
    ]);
  });
  Widget settingsView()=>ListView(padding:const EdgeInsets.all(16),children:[
    Card(child:ListTile(leading:const Icon(Icons.language),title:Text(tr('ဘာသာစကား','Language')),trailing:Switch(value:english,onChanged:(v)=>setState(()=>english=v)))),
    Card(child:ListTile(leading:const Icon(Icons.print),title:const Text('80mm Bluetooth Printer'),subtitle:const Text('Pair printer in Android Bluetooth settings first'),onTap:printerDialog)),
    const Card(child:ListTile(leading:Icon(Icons.info_outline),title:Text('ZML POS'),subtitle:Text('Offline retail POS • Version 1.0.0')))
  ]);
  Future<void> printerDialog() async {
    try{
      final enabled=await PrintBluetoothThermal.bluetoothEnabled;
      if(!enabled){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('ဖုန်း Bluetooth ကို ဖွင့်ပါ')));return;}
      final devices=await PrintBluetoothThermal.pairedBluetooths;
      if(!mounted)return;
      if(devices.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Printer ကို ဖုန်း Bluetooth Settings မှာ Pair လုပ်ပါ')));return;}
      showDialog(context:context,builder:(c)=>AlertDialog(title:const Text('Select 80mm printer'),content:SizedBox(width:300,child:Column(mainAxisSize:MainAxisSize.min,children:devices.map((d)=>ListTile(title:Text(d.name),subtitle:Text(d.macAdress),onTap:()async{
        Navigator.pop(c);final ok=await PrintBluetoothThermal.connect(macPrinterAddress:d.macAdress);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ok?'Printer connected':'Printer connection failed')));
      })).toList()))));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Bluetooth error: $e')));}
  }
}
String money(Object? n)=>(n as num? ?? 0).toStringAsFixed(0);
class ReceiptPrinter{
  static Future<void> printReceipt(double total,List<CartLine> lines,String payment) async{
    try{
      if(!await PrintBluetoothThermal.connectionStatus)return;
      final b=StringBuffer();
      b.writeln('\n             ZML POS');b.writeln('--------------------------------');
      b.writeln('             SALES RECEIPT');b.writeln('--------------------------------');
      for(final x in lines){b.writeln(x.name);b.writeln(' ${x.qty} x ${x.price.toStringAsFixed(0)} = ${(x.qty*x.price).toStringAsFixed(0)} Ks');}
      b.writeln('--------------------------------');b.writeln('TOTAL: ${total.toStringAsFixed(0)} Ks');
      b.writeln('Payment: $payment');b.writeln(DateTime.now().toString().substring(0,16));b.writeln('\n       Thank you!\n\n\n');
      await PrintBluetoothThermal.writeBytes(b.toString().codeUnits);
    }catch(_){}
  }
}
