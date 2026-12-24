import 'package:flutter/material.dart';
import 'api.dart';
import 'widgets.dart';
import 'forms.dart';
typedef OpenPage = Future<void> Function(Widget);
class HomePage extends StatefulWidget{
 const HomePage({super.key,required this.branch,required this.owner,required this.onTab,required this.onOpen});final String branch;final bool owner;final ValueChanged<int> onTab;final OpenPage onOpen;
 @override State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage>{
 late Future<List<dynamic>> data;
 @override void initState(){super.initState();data=getData();}
 Future<List<dynamic>> getData()=>Future.wait([api.get('dashboard',{'branch':widget.branch}),api.get('reminders',{'branch':widget.branch})]);
 @override Widget build(BuildContext context)=>Load<List<dynamic>>(future:data,reload:()=>setState(()=>data=getData()),builder:(v){
  final d=jsonMap(v[0]), reminders=rows(v[1]);final cash=intVal(d['cash']),cashless=intVal(d['cashless']),paid=cash+cashless;
  final pct=paid==0?0.0:(cashless/paid).clamp(0.0,1.0).toDouble();
  final menus=<({String label,IconData icon,Color background,Color color,VoidCallback? tap})>[
   (label:'Sales Baru',icon:Icons.point_of_sale,background:paleBlue,color:navy,tap:widget.owner?null:()=>widget.onOpen(const SaleForm())),
   (label:'Stok Gudang',icon:Icons.inventory_2_outlined,background:paleBlue,color:navy,tap:()=>widget.onTab(2)),
   (label:'Daftar Harga',icon:Icons.sell_outlined,background:paleOrange,color:orange,tap:()=>widget.onTab(3)),
   (label:'Masuk Barang',icon:Icons.move_to_inbox_outlined,background:paleGreen,color:green,tap:widget.owner?null:()=>widget.onOpen(const ReceiptForm())),
   (label:'Return Barang',icon:Icons.assignment_return_outlined,background:paleOrange,color:orange,tap:widget.owner?null:()=>widget.onOpen(const ReturnForm())),
   (label:'Laporan Harian',icon:Icons.summarize_outlined,background:paleBlue,color:navy,tap:()=>widget.onOpen(ReportPage(branch:widget.branch))),
   (label:'Servis Reminder',icon:Icons.notifications_active_outlined,background:paleRed,color:red,tap:()=>widget.onOpen(ReminderPage(branch:widget.branch,owner:widget.owner))),
   (label:'Jatuh Tempo',icon:Icons.event_available_outlined,background:paleRed,color:red,tap:()=>widget.onOpen(DataPage(title:'Jatuh Tempo',resource:'payables',branch:widget.branch,type:'payables'))),
  ];
  return BodyList(children:[
   const SectionTitle('Laporan Hari Ini',trailing:Tag('Terkini',bg:paleGreen,fg:green,icon:Icons.circle)),gap(10),
   Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xfff0f2f4),borderRadius:BorderRadius.circular(10)),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Total Omset',style:TextStyle(color:muted,fontSize:12)),Text(rupiah(d['total']),style:const TextStyle(color:deepNavy,fontWeight:FontWeight.w900,fontSize:24))])),const SquareIcon(Icons.payments_outlined)])),
    gap(9),Row(children:[Expanded(child:AmountTile('Cash (Tunai)',rupiah(cash),paleGreen,green)),const SizedBox(width:8),Expanded(child:AmountTile('Cashless',rupiah(cashless),paleBlue,navy))]),
    gap(16),Row(children:[const Text('Komposisi Pembayaran',style:TextStyle(fontSize:11,color:muted)),const Spacer(),Text('${(pct*100).round()}% Cashless',style:const TextStyle(fontSize:11,color:navy,fontWeight:FontWeight.bold))]),
    gap(5),ClipRRect(borderRadius:BorderRadius.circular(6),child:LinearProgressIndicator(value:pct,minHeight:7,backgroundColor:green,valueColor:const AlwaysStoppedAnimation<Color>(navy)))
   ])),gap(17),const SectionTitle('Qty Hari Ini'),gap(9),
   Row(children:[QtyTile('Spooring',d['spooring'],Icons.tire_repair,paleBlue,navy),const SizedBox(width:7),QtyTile('Customer',d['customers'],Icons.groups_outlined,paleGreen,green),const SizedBox(width:7),QtyTile('Bengkel',d['service'],Icons.build_outlined,paleOrange,orange),const SizedBox(width:7),QtyTile('Beng+Ps',d['mixed'],Icons.handyman_outlined,paleBlue,navy)]),
   gap(17),const SectionTitle('Servis Reminder'),gap(9),
   if(reminders.isEmpty)const EmptyState('Tidak ada kendaraan yang jatuh tempo')
   else Container(decoration:BoxDecoration(color:paleRed,borderRadius:BorderRadius.circular(13),border:const Border(left:BorderSide(color:red,width:5))),padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Icon(Icons.notifications_active,color:red,size:18),const SizedBox(width:6),Expanded(child:Text('${reminders.length} Kendaraan Jatuh Tempo Servis',style:const TextStyle(color:red,fontWeight:FontWeight.bold,fontSize:12)))]),gap(8),
    Panel(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('ID #${reminders.first['id']} · ${txt(reminders.first['vehicle_plate'])}',style:const TextStyle(fontWeight:FontWeight.w700)),Text('Next Servis: '+dateLabel(reminders.first['due_on']),style:const TextStyle(color:muted,fontSize:11))])),IconButton(tooltip:'Buka pengingat',style:IconButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white),onPressed:()=>widget.onOpen(ReminderPage(branch:widget.branch,owner:widget.owner)),icon:const Icon(Icons.chat_outlined))]))
   ])),gap(17),const SectionTitle('Menu Cepat'),gap(9),
   LayoutBuilder(builder:(context,bc)=>GridView.count(crossAxisCount:bc.maxWidth<300?3:4,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),childAspectRatio:bc.maxWidth>560?1.6:0.86,mainAxisSpacing:8,crossAxisSpacing:8,children:menus.map((m)=>InkWell(borderRadius:BorderRadius.circular(13),onTap:m.tap,child:Opacity(opacity:m.tap==null ? 0.5 : 1.0,child:Panel(padding:const EdgeInsets.all(7),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[SquareIcon(m.icon,bg:m.background,color:m.color,size:34),gap(6),Text(m.label,textAlign:TextAlign.center,style:const TextStyle(fontSize:10,fontWeight:FontWeight.w600),maxLines:2)]))))).toList()))
  ]);
 });
}
class SalesPage extends StatefulWidget {
 const SalesPage({super.key,required this.branch,required this.owner,required this.onOpen});final String branch;final bool owner;final OpenPage onOpen;
 @override State<SalesPage> createState()=>_SalesPageState();
}
class _SalesPageState extends State<SalesPage>{
 late Future<dynamic> data;String filter='Semua',search='';DateTime? selectedDate;
 @override void initState(){super.initState();load();}
 void load()=>data=api.get('sales',{'branch':widget.branch});
 Future<void> datePick()async{final now=DateTime.now();final d=await showDatePicker(context:context,firstDate:DateTime(2020),lastDate:DateTime(now.year+1),initialDate:selectedDate??now);if(d!=null&&mounted)setState(()=>selectedDate=d);}
 @override Widget build(BuildContext context)=>Load<dynamic>(future:data,reload:()=>setState(load),builder:(result){
  final all=rows(result);final today=dateLabel(dateKey(jakartaNow()));final todays=all.where((s)=>dateLabel(s['sold_at'])==today);
  final paid=todays.fold<int>(0,(n,s)=>n+intVal(s['paid']));final balance=all.fold<int>(0,(n,s)=>n+intVal(s['balance']));
  final filtered=all.where((s){
   final match='${s['vehicle_plate']} ${s['customer_name']} ${s['id']} ${s['items']}'.toLowerCase().contains(search.toLowerCase());
   final f=switch(filter){'Hari Ini'=>dateLabel(s['sold_at'])==today,'Lunas'=>intVal(s['balance'])==0,'Belum Lunas'=>intVal(s['balance'])>0,'WA Kosong'=>txt(s['phone'],'').isEmpty,_=>true};
   return match&&f&&(selectedDate==null||dateLabel(s['sold_at'])==dateLabel(dateKey(selectedDate!)));
  }).toList();
  return BodyList(children:[
   SectionTitle('Sales',subtitle:'Daftar Transaksi Kasir & SPK',trailing:Row(mainAxisSize:MainAxisSize.min,children:[Tag('${all.length} Nota'),IconButton(onPressed:datePick,tooltip:'Filter tanggal',icon:const Icon(Icons.calendar_today_outlined,color:navy)),if(selectedDate!=null)IconButton(onPressed:()=>setState(()=>selectedDate=null),tooltip:'Hapus filter tanggal',icon:const Icon(Icons.close))])),
   if(selectedDate!=null)Text('Tanggal: '+dateLabel(dateKey(selectedDate!)),style:const TextStyle(color:muted)),gap(10),
   SearchBox(hint:'Cari plat nomor, customer, atau ID...',onChanged:(s)=>setState(()=>search=s)),gap(8),
   FilterStrip(options:const ['Semua','Hari Ini','Belum Lunas','Lunas','WA Kosong'],selected:filter,onSelect:(s)=>setState(()=>filter=s)),gap(8),
   Panel(child:Row(children:[const SquareIcon(Icons.payments_outlined),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Total Sales Masuk (Hari Ini)',style:TextStyle(fontSize:10,color:muted)),Text(rupiah(paid),style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:navy))])),Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text(rupiah(balance),style:const TextStyle(color:red,fontWeight:FontWeight.w600)),const Text('Tempo/Piutang',style:TextStyle(fontSize:10,color:muted))])])),gap(12),
   if(!widget.owner)Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:()=>widget.onOpen(const SaleForm()),icon:const Icon(Icons.add),label:const Text('Transaksi Baru'))),gap(8),
   if(filtered.isEmpty)const EmptyState('Belum ada transaksi yang sesuai'),
   for(final s in filtered)...[SaleCard(s:s,branch:widget.branch),gap(10)]
  ]);
 });
}
class SaleCard extends StatelessWidget{
 const SaleCard({super.key,required this.s,required this.branch});final Json s;final String branch;
 @override Widget build(BuildContext context){
  final lunas=intVal(s['balance'])==0;return Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${txt(s['vehicle_plate'],'Tanpa plat')}  ·  ${txt(s['customer_name'])}',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:14)),Text(txt(s['vehicle_model'],txt(s['items'])),style:const TextStyle(color:muted,fontSize:11))])),Tag(lunas?'LUNAS':'BELUM LUNAS',bg:lunas?paleGreen:paleRed,fg:lunas?green:red,icon:lunas?Icons.check_circle_outline:Icons.schedule)]),gap(10),
   Container(width:double.infinity,padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:pageBg,borderRadius:BorderRadius.circular(7)),child:Text('#${s['id']}  •  ${dateLabel(s['sold_at'])}  •  ${s['cashier']}  •  ${s['branch_code']}',style:const TextStyle(fontSize:11,color:muted))),
   gap(9),Row(children:[Tag(txt(s['payment_method']).toUpperCase()),const SizedBox(width:6),Tag(txt(s['phone'],'').isEmpty?'WA Kosong':'WA tercatat',bg:paleGreen,fg:green),const Spacer(),Flexible(child:Text(rupiah(lunas?s['total']:s['balance']),textAlign:TextAlign.right,style:TextStyle(fontWeight:FontWeight.w800,fontSize:17,color:lunas?navy:red)))]),
   const Divider(),Row(children:[const Icon(Icons.receipt_long_outlined,color:navy,size:17),const SizedBox(width:4),Expanded(child:Text('SPK-${s['branch_code']}-${s['id']}',style:const TextStyle(fontSize:11,color:muted))),TextButton.icon(onPressed:()=>openPDF(context,'spk',{'branch':branch,'id':'${s['id']}'}),icon:const Icon(Icons.print_outlined,size:17),label:const Text('Print SPK'))])
  ]));
 }
}
class InventoryPage extends StatefulWidget{
 const InventoryPage({super.key,required this.branch,required this.owner,required this.onOpen});final String branch;final bool owner;final OpenPage onOpen;
 @override State<InventoryPage> createState()=>_InventoryPageState();
}
class _InventoryPageState extends State<InventoryPage>{
 late Future<List<dynamic>> data;String filter='Barang Fisik',search='';
 @override void initState(){super.initState();load();}
 void load()=>data=Future.wait([api.get('catalog'),api.get('receipts',{'branch':widget.branch})]);
 @override Widget build(BuildContext context)=>Load<List<dynamic>>(future:data,reload:()=>setState(load),builder:(v){
  final all=rows(v[0]);final parts=all.where((p)=>p['kind']=='part').toList();
  final filtered=all.where((p)=>(filter=='Jasa & Mekanik'?p['kind']=='service':p['kind']=='part')&&'${p['sku']} ${p['item_name']} ${p['brand']}'.toLowerCase().contains(search.toLowerCase())).toList();
  return BodyList(children:[
   SectionTitle('Inventory',subtitle:'Katalog & Saldo Stok Gudang',trailing:widget.owner?null:FilledButton.icon(onPressed:()=>widget.onOpen(const ReceiptForm()),icon:const Icon(Icons.move_to_inbox_outlined,size:16),label:const Text('+ Masuk Barang',style:TextStyle(fontSize:11)))),gap(10),
   SearchBox(hint:'Cari nama barang atau kode ID...',onChanged:(s)=>setState(()=>search=s)),gap(8),
   FilterStrip(options:const ['Barang Fisik','Jasa & Mekanik','Riwayat Masuk'],selected:filter,onSelect:(s)=>setState(()=>filter=s)),gap(8),
   if(filter=='Riwayat Masuk')...[
    for(final r in rows(v[1]).where((r)=>'${r['po_no']} ${r['item_name']}'.toLowerCase().contains(search.toLowerCase())))...[HistoryCard(row:r),gap(9)],
    if(rows(v[1]).isEmpty)const EmptyState('Belum ada riwayat barang masuk'),
   ]else...[
    SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[Tag('Total Item: ${parts.length}'),const SizedBox(width:5),Tag('Stok Menipis: ${parts.where((p)=>intVal(p['qty_total'])>0&&intVal(p['qty_total'])<=3).length}',bg:paleOrange,fg:orange),const SizedBox(width:5),Tag('Habis: ${parts.where((p)=>intVal(p['qty_total'])==0).length}',bg:paleRed,fg:red)])),gap(10),
    if(filtered.isEmpty)const EmptyState('Tidak ada barang ditemukan'),
    for(final p in filtered)...[StockCard(p:p),gap(10)]
   ]
  ]);
 });
}
class StockCard extends StatelessWidget{
 const StockCard({super.key,required this.p});final Json p;
 @override Widget build(BuildContext context){
  final service=p['kind']=='service',qty=intVal(p['qty_total']);
  final status=service?'Tersedia':qty==0?'Habis':qty<=3?'Menipis':'Aman / Cukup';final bg=service||qty>3?paleGreen:qty==0?paleRed:paleOrange;final fg=service||qty>3?green:qty==0?red:orange;
  return Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Expanded(child:Text('${txt(p['category'])}  ${txt(p['sku'])}',style:const TextStyle(fontSize:10,color:muted,fontWeight:FontWeight.w600))),Tag(status,bg:bg,fg:fg)]),gap(3),Text(txt(p['item_name']),style:const TextStyle(fontWeight:FontWeight.w800)),gap(8),
   Wrap(spacing:10,runSpacing:3,children:[Text('Harga Jual: '+rupiah(p['price_customer']),style:const TextStyle(color:navy,fontWeight:FontWeight.w700)),Text(txt(p['location'],service?'Jasa':'-'),style:const TextStyle(color:muted,fontSize:11))]),gap(10),
   if(service)const Tag('Tersedia di BM1, BM2, BM3',bg:paleGreen,fg:green,icon:Icons.check_circle_outline)
   else Row(children:['Total','BM1','BM2','BM3'].map((b){final val=intVal(p[b=='Total'?'qty_total':b.toLowerCase()]);return Expanded(child:Padding(padding:const EdgeInsets.only(right:4),child:Container(padding:const EdgeInsets.symmetric(vertical:8),decoration:BoxDecoration(color:b=='Total'?paleBlue:val==0?paleRed:pageBg,borderRadius:BorderRadius.circular(8)),child:Column(children:[Text(b,style:const TextStyle(fontSize:10,color:muted)),Text('$val '+txt(p['unit'],'PCS'),style:TextStyle(color:val==0?red:deepNavy,fontWeight:FontWeight.w800,fontSize:12))]))));}).toList())
  ]));
 }
}
class PricePage extends StatefulWidget{const PricePage({super.key});@override State<PricePage> createState()=>_PricePageState();}
class _PricePageState extends State<PricePage>{
 late Future<dynamic> data;String search='',filter='Semua',sort='Nama';
 @override void initState(){super.initState();data=api.get('catalog');}
 @override Widget build(BuildContext context)=>Load<dynamic>(future:data,reload:()=>setState(()=>data=api.get('catalog')),builder:(v){
  final all=rows(v);final brandList=all.map((p)=>txt(p['brand'],'Jasa')).toSet().toList()..sort(); final brands=['Semua',...brandList];
  final filtered=all.where((p)=>(filter=='Semua'||txt(p['brand'],'Jasa')==filter)&&'${p['item_name']} ${p['sku']} ${p['brand']}'.toLowerCase().contains(search.toLowerCase())).toList();
  filtered.sort((a,b)=>sort=='Harga terendah'?intVal(a['price_customer']).compareTo(intVal(b['price_customer'])):sort=='Harga tertinggi'?intVal(b['price_customer']).compareTo(intVal(a['price_customer'])):txt(a['item_name']).compareTo(txt(b['item_name'])));
  return BodyList(children:[
   SectionTitle('Daftar Harga Jual',subtitle:'Katalog & Tarif Satuan Kasir BM',trailing:PopupMenuButton<String>(tooltip:'Urutkan',icon:const Icon(Icons.tune,color:navy),onSelected:(v)=>setState(()=>sort=v),itemBuilder:(_)=>['Nama','Harga terendah','Harga tertinggi'].map((s)=>PopupMenuItem(value:s,child:Text(s))).toList())),gap(9),
   SearchBox(hint:'Cari nama item, merek, kode SKU...',onChanged:(s)=>setState(()=>search=s)),gap(8),FilterStrip(options:brands,selected:filter,onSelect:(s)=>setState(()=>filter=s)),gap(6),
   Row(children:[Text('Menampilkan ${filtered.length} dari ${all.length} Produk',style:const TextStyle(color:muted,fontSize:11)),const Spacer(),Text(sort,style:const TextStyle(color:navy,fontSize:11))]),gap(9),
   if(filtered.isEmpty)const EmptyState('Produk tidak ditemukan'),
   for(final p in filtered)...[Panel(child:Column(children:[Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(txt(p['category']),style:const TextStyle(color:navy,fontSize:10,fontWeight:FontWeight.w700)),gap(4),Text(txt(p['item_name']),style:const TextStyle(fontWeight:FontWeight.w800)),Text('${txt(p['brand'],'Jasa')} • ${p['sku']}',style:const TextStyle(color:muted,fontSize:11)),gap(6),Tag(p['kind']=='service'?'Tersedia':intVal(p['qty_total'])==0?'Stok Habis':'Stok: ${p['qty_total']}',bg:p['kind']=='service'||intVal(p['qty_total'])>0?paleGreen:paleRed,fg:p['kind']=='service'||intVal(p['qty_total'])>0?green:red)])),
    const SizedBox(width:8),Column(crossAxisAlignment:CrossAxisAlignment.end,children:[const Text('Harga Customer',style:TextStyle(fontSize:10,color:muted)),Text(rupiah(p['price_customer']),style:const TextStyle(fontWeight:FontWeight.w800,color:navy,fontSize:18)),Text('Grosir: '+rupiah(p['price_wholesale']),style:const TextStyle(fontSize:11,color:muted))])]),
    const Divider(),Row(children:[Expanded(child:Text(txt(p['location'],'Jasa'),style:const TextStyle(fontSize:11,color:muted))),TextButton(onPressed:()=>showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text(txt(p['item_name'])),content:StockCard(p:p),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Tutup'))])),child:const Text('Rincian ›'))])
   ])),gap(10)]
  ]);
 });
}
class HistoryCard extends StatelessWidget{
 const HistoryCard({super.key,required this.row});final Json row;
 @override Widget build(BuildContext context)=>Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(row['item_name']),style:const TextStyle(fontWeight:FontWeight.w800)),gap(6),Text('${txt(row['po_no'],txt(row['ref_no']))} • ${row['branch_code']} • ${dateLabel(row['created_at'])}',style:const TextStyle(color:muted,fontSize:11)),gap(6),Row(children:[Expanded(child:Text(txt(row['supplier']))),Tag('Qty: ${row['qty']}')]),if(row['delivery_no']!=null)Text('Surat jalan: '+txt(row['delivery_no']),style:const TextStyle(fontSize:11)),if(row['reason']!=null)Text('Alasan: '+txt(row['reason']),style:const TextStyle(fontSize:11))]));
}
class MorePage extends StatelessWidget{
 const MorePage({super.key,required this.user,required this.branch,required this.onOpen,required this.onLogout});final Json user;final String branch;final OpenPage onOpen;final Future<void> Function() onLogout;
 @override Widget build(BuildContext context){
  final owner=user['role']=='owner';
  return BodyList(children:[
   const SectionTitle('Menu & Pengaturan',subtitle:'Kelola operasional, modul keuangan, dan profil cabang BM'),gap(12),
   Panel(child:Row(children:[const CircleAvatar(backgroundColor:navy,foregroundColor:Colors.white,child:Text('BM')),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(user['name']),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:15)),gap(5),Tag(owner?'Owner / Manajemen':'Kasir & Operasional')])),Tag(branch=='all'?'Semua Cabang':branch)])),gap(14),
   Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('KEUANGAN & ANALITIK',style:TextStyle(color:muted,fontSize:11,fontWeight:FontWeight.bold)),gap(5),
    menu(Icons.trending_up,'Dashboard Penjualan','Laporan omzet & transaksi harian',()=>onOpen(ReportPage(branch:branch))),
    menu(Icons.shopping_bag_outlined,'Dashboard Pembelian','Barang masuk & PO',()=>onOpen(DataPage(title:'Dashboard Pembelian',resource:'receipts',branch:branch,type:'history'))),
    menu(Icons.calendar_month_outlined,'Jatuh Tempo','Piutang penjualan',()=>onOpen(DataPage(title:'Jatuh Tempo',resource:'payables',branch:branch,type:'payables')),color:orange),
    menu(Icons.credit_card,'Pembayaran & Rekonsiliasi','Rekap pembayaran harian',()=>onOpen(ReportPage(branch:branch)),color:green),
   ])),gap(12),
   Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('OPERASIONAL & PELANGGAN',style:TextStyle(color:muted,fontSize:11,fontWeight:FontWeight.bold)),gap(5),
    menu(Icons.engineering_outlined,'Kinerja Teknisi','Rekap item servis teknisi',()=>onOpen(DataPage(title:'Kinerja Teknisi',resource:'performance',branch:branch,type:'performance'))),
    menu(Icons.groups_outlined,'Monitor Customer','Data pelanggan & kendaraan',()=>onOpen(DataPage(title:'Monitor Customer',resource:'customers',branch:branch,type:'customers'))),
    menu(Icons.local_shipping_outlined,'History Masuk Barang','Audit surat jalan & penambahan stok',()=>onOpen(DataPage(title:'History Masuk Barang',resource:'receipts',branch:branch,type:'history'))),
    menu(Icons.assignment_return_outlined,'Return & Garansi','Riwayat retur barang',()=>onOpen(DataPage(title:'Return Barang',resource:'returns',branch:branch,type:'history'))),
    menu(Icons.notifications_active_outlined,'Servis Reminder','Cek jadwal ganti oli enam bulan',()=>onOpen(ReminderPage(branch:branch,owner:owner))),
   ])),gap(12),Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('HARDWARE & SISTEM',style:TextStyle(color:muted,fontSize:11,fontWeight:FontWeight.bold)),gap(8),
    menu(Icons.print_outlined,'Print Harian','Buka laporan PDF untuk dicetak',()=>onOpen(ReportPage(branch:branch))),
    const Divider(),const Text('Environment: Staging / Uji Coba',style:TextStyle(color:muted,fontSize:11)),
    gap(10),OutlinedButton.icon(onPressed:onLogout,icon:const Icon(Icons.logout),label:const Text('Keluar / Logout'))
   ])),gap(12),const Text('Budi Mandiri Workshop System • v0.1.0',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:10))
  ]);
 }
 Widget menu(IconData icon,String title,String subtitle,VoidCallback callback,{Color color=navy})=>Column(children:[ListTile(contentPadding:EdgeInsets.zero,leading:SquareIcon(icon,color:color,bg:color==green?paleGreen:color==orange?paleOrange:paleBlue),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13)),subtitle:Text(subtitle,style:const TextStyle(fontSize:11,color:muted)),trailing:const Icon(Icons.chevron_right,color:muted),onTap:callback),const Divider(height:1,color:Color(0xffedf0f3))]);
}
class DataPage extends StatefulWidget{
 const DataPage({super.key,required this.title,required this.resource,required this.branch,required this.type});final String title,resource,branch,type;
 @override State<DataPage> createState()=>_DataPageState();
}
class _DataPageState extends State<DataPage>{
 late Future<dynamic> data;String search='';
 @override void initState(){super.initState();load();}
 void load()=>data=api.get(widget.resource,{'branch':widget.branch});
 @override Widget build(BuildContext context)=>DetailScaffold(title:widget.title,child:Load<dynamic>(future:data,reload:()=>setState(load),builder:(v){
  final all=rows(v),filtered=all.where((r)=>r.values.join(' ').toLowerCase().contains(search.toLowerCase())).toList();
  return BodyList(children:[SearchBox(hint:'Cari data...',onChanged:(s)=>setState(()=>search=s)),gap(12),Text('${filtered.length} data',style:const TextStyle(color:muted)),gap(9),if(filtered.isEmpty)const EmptyState('Belum ada data'),
   for(final r in filtered)...[if(widget.type=='history')HistoryCard(row:r)
    else if(widget.type=='payables')Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(txt(r['customer_name']),style:const TextStyle(fontWeight:FontWeight.w800))),Tag('PIUTANG',bg:paleRed,fg:red)]),gap(6),Text('${r['branch_code']} • Jatuh tempo '+dateLabel(r['due_on'])),gap(4),Text(rupiah(r['balance']),style:const TextStyle(color:red,fontSize:20,fontWeight:FontWeight.w800))]))
    else if(widget.type=='performance')Panel(child:Row(children:[const SquareIcon(Icons.engineering_outlined),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(r['name']),style:const TextStyle(fontWeight:FontWeight.w800)),Text('${r['branch_code']} • Qty ${r['total_qty']}')])),Text(rupiah(r['total_value']),style:const TextStyle(color:navy,fontWeight:FontWeight.bold))]))
    else Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(r['name']),style:const TextStyle(fontWeight:FontWeight.w800)),Text('WA: '+txt(r['phone'],'Belum tercatat')),for(final car in rows(r['vehicles']??[]))Text('${car['plate']} • ${car['model']}',style:const TextStyle(color:muted))])),gap(10)]
  ]);
 }));
}
class ReportPage extends StatefulWidget{
 const ReportPage({super.key,required this.branch});final String branch;
 @override State<ReportPage> createState()=>_ReportPageState();
}
class _ReportPageState extends State<ReportPage>{
 late Future<dynamic> data;DateTime date=jakartaNow();
 @override void initState(){super.initState();load();}
 void load()=>data=api.get('reports',{'branch':widget.branch,'date':dateKey(date)});
 @override Widget build(BuildContext context)=>DetailScaffold(title:'Laporan Harian',child:Load<dynamic>(future:data,reload:()=>setState(load),builder:(v){
  final obj=jsonMap(v),s=jsonMap(obj['summary']),sales=rows(obj['sales']);
  return BodyList(children:[Row(children:[Expanded(child:SectionTitle('Laporan Penjualan',subtitle:'Cabang: '+(widget.branch=='all'?'Semua':widget.branch))),TextButton.icon(onPressed:()async{final d=await showDatePicker(context:context,firstDate:DateTime(2020),lastDate:DateTime(jakartaNow().year+1),initialDate:date);if(d!=null&&mounted)setState((){date=d;load();});},icon:const Icon(Icons.calendar_today_outlined),label:Text(dateLabel(dateKey(date))))]),gap(10),
   Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Total Omset'),Text(rupiah(s['total']),style:const TextStyle(fontSize:25,fontWeight:FontWeight.w800,color:navy)),gap(13),Row(children:[Expanded(child:AmountTile('Tunai',rupiah(s['cash']),paleGreen,green)),const SizedBox(width:8),Expanded(child:AmountTile('Cashless',rupiah(s['cashless']),paleBlue,navy))]),gap(10),Row(children:[Expanded(child:AmountTile('Jumlah transaksi',txt(s['transactions'],'0'),pageBg,navy)),const SizedBox(width:8),Expanded(child:AmountTile('Piutang',rupiah(s['balance']),paleRed,red))])])),gap(10),
   FilledButton.icon(onPressed:()=>openPDF(context,'report-print',{'branch':widget.branch,'date':dateKey(date)}),icon:const Icon(Icons.print_outlined),label:const Text('Print Laporan Harian (PDF)')),gap(15),const SectionTitle('Transaksi'),gap(8),if(sales.isEmpty)const EmptyState('Tidak ada transaksi pada tanggal ini'),for(final r in sales)...[SaleCard(s:r,branch:widget.branch),gap(10)]]);
 }));
}
class ReminderPage extends StatefulWidget{
 const ReminderPage({super.key,required this.branch,required this.owner});final String branch;final bool owner;
 @override State<ReminderPage> createState()=>_ReminderPageState();
}
class _ReminderPageState extends State<ReminderPage>{
 late Future<dynamic> data;bool busy=false;
 @override void initState(){super.initState();load();}
 void load()=>data=api.get('reminders',{'branch':widget.branch});
 Future<void> simulate()async{
  setState(()=>busy=true);
  try{final d=jsonMap(await api.post('reminders',{}));if(mounted){toast(context,'${d['new_jobs']} job simulasi. Tidak ada WA dikirim.');setState(load);}}
  catch(e){if(mounted)toast(context,e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>DetailScaffold(title:'Servis Reminder',child:Load<dynamic>(future:data,reload:()=>setState(load),builder:(v){
  final list=rows(v);return BodyList(children:[const SectionTitle('Smart Service Reminder',subtitle:'Cek servis ganti oli terakhir lintas cabang + 6 bulan'),gap(10),
    Panel(color:paleRed,child:Row(children:[const Icon(Icons.notifications_active,color:red),const SizedBox(width:8),Expanded(child:Text('${list.length} kendaraan jatuh tempo',style:const TextStyle(fontWeight:FontWeight.w800,color:red)))])),
    gap(10),const Text('Mode pengujian: tidak mengirim pesan WhatsApp asli. Hanya membuat log simulasi jika pelanggan memiliki nomor dan persetujuan.',style:TextStyle(color:muted,fontSize:12)),gap(9),
    if(!widget.owner)FilledButton.icon(onPressed:busy?null:simulate,icon:const Icon(Icons.chat_outlined),label:Text(busy?'Memproses...':'Jalankan simulasi reminder')),
    gap(10),if(list.isEmpty)const EmptyState('Belum ada kendaraan yang jatuh tempo'),
    for(final r in list)...[Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(txt(r['vehicle_plate']),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16))),Tag(txt(r['branch_code']))]),Text(txt(r['customer_name'])),gap(7),Text('Servis terakhir: '+dateLabel(r['sold_at'])),Text('Next servis: '+dateLabel(r['due_on']),style:const TextStyle(color:red,fontWeight:FontWeight.w700)),gap(8),Tag(r['dry_run']==true?'Simulasi tercatat':r['whatsapp_opt_in']==true&&txt(r['phone'],'').isNotEmpty?'Siap simulasi':'Belum ada izin / nomor WA',bg:paleOrange,fg:orange)])),gap(10)]]);
 }));
}
