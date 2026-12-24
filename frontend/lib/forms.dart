import 'dart:math';
import 'package:flutter/material.dart';
import 'api.dart';
import 'widgets.dart';

class SaleForm extends StatefulWidget{const SaleForm({super.key});@override State<SaleForm> createState()=>_SaleFormState();}
class _SaleFormState extends State<SaleForm>{
 final name=TextEditingController(),phone=TextEditingController(),plate=TextEditingController(),model=TextEditingController(),discount=TextEditingController(text:'0'),paid=TextEditingController(text:'0'),due=TextEditingController(),notes=TextEditingController();
 final items=<Json>[];
 late Future<List<dynamic>> data;
 String method='cashless',requestKey='';
 bool busy=false,consent=false;
 String? error;
 int get gross=>items.fold<int>(0,(n,i)=>n+intVal(i['qty'])*intVal(jsonMap(i['product'])['price_customer']));
 int get total=>max(0,gross-intVal(discount.text));
 int get balance=>max(0,total-intVal(paid.text));
 String newKey()=>'${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1<<30)}';
 @override void initState(){super.initState();requestKey=newKey();data=Future.wait([api.get('me'),api.get('catalog'),api.get('customers'),api.get('technicians')]);}
 @override void dispose(){for(final c in [name,phone,plate,model,discount,paid,due,notes]){c.dispose();}super.dispose();}
 void reset(){if(busy)return;setState((){for(final c in [name,phone,plate,model,notes,due]){c.clear();}discount.text='0';paid.text='0';items.clear();consent=false;requestKey=newKey();error=null;method='cashless';});}
 Future<void> addItem(List<Json> products,List<Json> techs)async{
  int? prod=products.isEmpty?null:intVal(products.first['id']);int? tech;final qty=TextEditingController(text:'1');
  final result=await showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,ss)=>AlertDialog(title:const Text('Tambah Item'),content:SingleChildScrollView(child:SizedBox(width:340,child:Column(mainAxisSize:MainAxisSize.min,children:[
   DropdownButtonFormField<int>(value:prod,isExpanded:true,decoration:const InputDecoration(labelText:'Barang / Jasa'),items:products.map((p)=>DropdownMenuItem(value:intVal(p['id']),child:Text(txt(p['item_name']),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>ss(()=>prod=v)),
   gap(),TextField(controller:qty,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Qty')),
   gap(),DropdownButtonFormField<int>(value:tech,isExpanded:true,decoration:const InputDecoration(labelText:'Teknisi (opsional)'),items:techs.map((t)=>DropdownMenuItem(value:intVal(t['id']),child:Text(txt(t['name'])))).toList(),onChanged:(v)=>ss(()=>tech=v)),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(c,prod==null?null:{'product':products.firstWhere((p)=>intVal(p['id'])==prod),'qty':intVal(qty.text),'technician_id':tech??0,'technician_name':tech==null?'-':txt(techs.firstWhere((t)=>intVal(t['id'])==tech)['name'])}),child:const Text('Tambah'))])));
  qty.dispose();
  if(result!=null&&mounted){
   if(intVal(result['qty'])<1){toast(context,'Qty harus lebih dari nol.');return;}
   setState((){items.add(result);paid.text=total.toString();});
  }
 }
 Future<void> submit()async{
  if(name.text.trim().isEmpty||items.isEmpty){setState(()=>error='Customer dan minimal satu item wajib diisi.');return;}
  if(intVal(discount.text)>gross||intVal(discount.text)<0||intVal(paid.text)>total||intVal(paid.text)<0){setState(()=>error='Diskon atau jumlah bayar tidak valid.');return;}
  if(balance>0&&due.text.isEmpty){setState(()=>error='Isi tanggal jatuh tempo untuk transaksi belum lunas.');return;}
  if(intVal(discount.text)==0&&discount.text.isNotEmpty&&int.tryParse(discount.text)==null||paid.text.isEmpty||int.tryParse(paid.text)==null){setState(()=>error='Masukkan nominal berupa angka.');return;}
  setState((){busy=true;error=null;});
  try{
   final res=jsonMap(await api.post('sales',{'request_key':requestKey,'customer_name':name.text,'phone':phone.text,'whatsapp_opt_in':consent,'vehicle_plate':plate.text,'vehicle_model':model.text,'payment_method':method,'discount':intVal(discount.text),'paid':intVal(paid.text),'due_on':balance>0?due.text:'','notes':notes.text,'items':items.map((i)=>{'product_id':intVal(jsonMap(i['product'])['id']),'qty':intVal(i['qty']),'technician_id':intVal(i['technician_id'])}).toList()}));
   if(mounted){toast(context,'Transaksi #${res['id']} tersimpan.');Navigator.pop(context,true);}
  }catch(e){if(mounted)setState(()=>error=e.toString());}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>DetailScaffold(title:'Input Penjualan',actions:[TextButton(onPressed:busy?null:reset,child:const Text('Reset',style:TextStyle(color:Colors.white)))],
  child:Load<List<dynamic>>(future:data,builder:(v){
   final me=jsonMap(v[0]),products=rows(v[1]),customers=rows(v[2]),techs=rows(v[3]);
   return BodyList(children:[
    Panel(color:paleBlue,padding:const EdgeInsets.all(10),child:Row(children:[const Icon(Icons.sync,color:navy,size:16),const SizedBox(width:6),Expanded(child:Text('Mode Kasir Online • '+txt(me['branch']),style:const TextStyle(color:navy,fontSize:11))),const Tag('Siap Rekam',bg:paleGreen,fg:green)])),gap(12),
    Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Row(children:[SquareIcon(Icons.directions_car_outlined),SizedBox(width:9),Expanded(child:SectionTitle('Info Customer & Kendaraan',subtitle:'Data pemilik dan identitas unit masuk'))]),
     gap(8),Row(children:[Expanded(child:AmountTile('Tanggal',dateLabel(dateKey(jakartaNow())),pageBg,navy)),const SizedBox(width:8),Expanded(child:AmountTile('Petugas Kasir / Sales',txt(me['name']),pageBg,navy))]),
     labeled('Customer tercatat (opsional)',DropdownButtonFormField<int>(isExpanded:true,decoration:const InputDecoration(hintText:'Pilih pelanggan'),items:customers.map((c)=>DropdownMenuItem(value:intVal(c['id']),child:Text(txt(c['name']),overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(id){if(id==null)return;final c=customers.firstWhere((c)=>intVal(c['id'])==id);setState((){name.text=txt(c['name'],'');phone.text=txt(c['phone'],'');consent=c['whatsapp_opt_in']==true;final cars=rows(c['vehicles']??[]);if(cars.isNotEmpty){plate.text=txt(cars.first['plate'],'');model.text=txt(cars.first['model'],'');}});})),
     labeled('Customer / Pelanggan',TextField(controller:name,enabled:!busy,decoration:const InputDecoration(prefixIcon:Icon(Icons.person_outline),hintText:'Nama customer'))),
     labeled('No HP / WhatsApp (Pelanggan)',TextField(controller:phone,enabled:!busy,keyboardType:TextInputType.phone,decoration:const InputDecoration(prefixIcon:Icon(Icons.call_outlined),hintText:'628... (data dummy untuk uji coba)'))),
     CheckboxListTile(contentPadding:EdgeInsets.zero,title:const Text('Pelanggan mengizinkan reminder WhatsApp',style:TextStyle(fontSize:12)),value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v??false)),
     labeled('Nomor Polisi (Plat)',TextField(controller:plate,enabled:!busy,decoration:const InputDecoration(hintText:'DEMO 001'))),
     labeled('Jenis Kendaraan',TextField(controller:model,enabled:!busy,decoration:const InputDecoration(hintText:'Model kendaraan')))
    ])),gap(12),
    Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[const SquareIcon(Icons.build_outlined),const SizedBox(width:9),const Expanded(child:SectionTitle('Rincian Barang & Jasa')),Tag('${items.length} Item'),IconButton(tooltip:'Tambah Item',onPressed:busy?null:()=>addItem(products,techs),icon:const Icon(Icons.add_circle_outline,color:navy))]),
     gap(8),if(items.isEmpty)const Text('Belum ada item; tambahkan barang atau jasa.',style:TextStyle(color:muted)),
     for(var n=0;n<items.length;n++)...[
      Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:pageBg,borderRadius:BorderRadius.circular(10)),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(jsonMap(items[n]['product'])['item_name']),style:const TextStyle(fontWeight:FontWeight.w700)),Text('Teknisi: '+txt(items[n]['technician_name']),style:const TextStyle(color:muted,fontSize:11)),Text('Qty: ${items[n]['qty']} × '+rupiah(jsonMap(items[n]['product'])['price_customer']))])),IconButton(tooltip:'Hapus Item',onPressed:busy?null:()=>setState((){items.removeAt(n);paid.text=total.toString();}),icon:const Icon(Icons.delete_outline,color:red))])),gap(8)
     ],
     OutlinedButton.icon(onPressed:busy?null:()=>addItem(products,techs),icon:const Icon(Icons.add),label:const Text('Tambah Item')),
     gap(6),Text('Subtotal: '+rupiah(gross),style:const TextStyle(color:navy,fontWeight:FontWeight.bold))
    ])),gap(12),
    Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Row(children:[SquareIcon(Icons.payments_outlined),SizedBox(width:9),Expanded(child:SectionTitle('Pembayaran',subtitle:'Rincian nominal dan kanal bayar'))]),
     labeled('Discount (Rp)',TextField(controller:discount,enabled:!busy,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}))),
     labeled('Total Terbayar (Rp)',TextField(controller:paid,enabled:!busy,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:InputDecoration(suffixIcon:TextButton(onPressed:busy?null:()=>setState(()=>paid.text=total.toString()),child:const Text('Tepat jumlah'))))),
     labeled('Metode Pembayaran',DropdownButtonFormField<String>(value:method,items:const [DropdownMenuItem(value:'cashless',child:Text('Cashless')),DropdownMenuItem(value:'cash',child:Text('Tunai (Cash)')),DropdownMenuItem(value:'transfer',child:Text('Transfer Bank')),DropdownMenuItem(value:'tempo',child:Text('Tempo (Kredit)'))],onChanged:busy?null:(v)=>setState(()=>method=v??method))),
     if(balance>0)labeled('Jatuh Tempo',TextField(controller:due,readOnly:true,onTap:busy?null:()async{final d=await showDatePicker(context:context,firstDate:DateTime.now().subtract(const Duration(days:1)),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:DateTime.now().add(const Duration(days:14)));if(d!=null&&mounted)setState(()=>due.text=dateKey(d));},decoration:const InputDecoration(suffixIcon:Icon(Icons.calendar_today_outlined),hintText:'Pilih tanggal'))),
     labeled('Catatan Customer / Mekanik',TextField(controller:notes,enabled:!busy,maxLines:3,decoration:const InputDecoration(hintText:'Catatan servis...')))
    ])),if(error!=null)...[gap(10),Text(error!,style:const TextStyle(color:red))],gap(15)
   ]);
  }),
  bottom:SafeArea(child:Container(color:Colors.white,padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Total Tagihan',style:TextStyle(color:muted,fontSize:11)),Text(rupiah(total),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800)),Text('Sisa: '+rupiah(balance),style:TextStyle(fontSize:11,color:balance==0?green:red))])),FilledButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.save_outlined),label:Text(busy?'Menyimpan...':'Simpan Transaksi'))]))));
}
class ReceiptForm extends StatefulWidget{const ReceiptForm({super.key});@override State<ReceiptForm> createState()=>_ReceiptFormState();}
class _ReceiptFormState extends State<ReceiptForm>{
 late Future<dynamic> data;final qty=TextEditingController(),delivery=TextEditingController();int? selected;bool busy=false;String? error;
 @override void initState(){super.initState();data=api.get('po');}
 @override void dispose(){qty.dispose();delivery.dispose();super.dispose();}
 Future<void> submit(List<Json> lines)async{
  if(selected==null||intVal(qty.text)<1||delivery.text.trim().isEmpty){setState(()=>error='Pilih PO, isi qty, dan nomor surat jalan.');return;}
  final l=lines[selected!];setState((){busy=true;error=null;});
  try{await api.post('receipts',{'po_no':l['po_no'],'product_id':l['product_id'],'qty':intVal(qty.text),'delivery_no':delivery.text.trim()});if(mounted){toast(context,'Barang masuk tersimpan.');Navigator.pop(context,true);}}
  catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>DetailScaffold(title:'Masuk Barang',child:Load<dynamic>(future:data,builder:(v){
  final lines=rows(v);return BodyList(children:[Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const SectionTitle('Purchase Order',subtitle:'Validasi saldo PO dan cabang'),gap(8),
   if(lines.isEmpty)const EmptyState('Tidak ada PO dengan saldo tersisa')else DropdownButtonFormField<int>(value:selected,isExpanded:true,decoration:const InputDecoration(labelText:'No PO / Item'),items:List.generate(lines.length,(i)=>DropdownMenuItem(value:i,child:Text('${lines[i]['po_no']} • ${lines[i]['item_name']}',overflow:TextOverflow.ellipsis))),onChanged:busy?null:(i)=>setState(()=>selected=i)),
   if(selected!=null)...[gap(8),Tag('Saldo PO: ${lines[selected!]['balance']}'),Text('Supplier: '+txt(lines[selected!]['supplier']))],
   labeled('Nomor Surat Jalan',TextField(controller:delivery,enabled:!busy,decoration:const InputDecoration(hintText:'SJ-DEMO-001'))),
   labeled('Jumlah Masuk',TextField(controller:qty,enabled:!busy,keyboardType:TextInputType.number)),
   if(error!=null)...[gap(),Text(error!,style:const TextStyle(color:red))],gap(16),FilledButton.icon(onPressed:busy||lines.isEmpty?null:()=>submit(lines),icon:const Icon(Icons.save_outlined),label:Text(busy?'Menyimpan...':'Simpan Masuk Barang'))
  ]))]);
 }));
}
class ReturnForm extends StatefulWidget{const ReturnForm({super.key});@override State<ReturnForm> createState()=>_ReturnFormState();}
class _ReturnFormState extends State<ReturnForm>{
 late Future<List<dynamic>> data;final qty=TextEditingController(),ref=TextEditingController(),reason=TextEditingController();int? product,supplier;bool busy=false;String? error;
 @override void initState(){super.initState();data=Future.wait([api.get('catalog'),api.get('suppliers')]);}
 @override void dispose(){qty.dispose();ref.dispose();reason.dispose();super.dispose();}
 Future<void> submit()async{
  if(product==null||supplier==null||intVal(qty.text)<1||ref.text.trim().isEmpty||reason.text.trim().isEmpty){setState(()=>error='Lengkapi data retur.');return;}
  setState((){busy=true;error=null;});
  try{await api.post('returns',{'supplier_id':supplier,'product_id':product,'qty':intVal(qty.text),'ref_no':ref.text.trim(),'reason':reason.text.trim()});if(mounted){toast(context,'Return barang tersimpan.');Navigator.pop(context,true);}}
  catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>DetailScaffold(title:'Return Barang',child:Load<List<dynamic>>(future:data,builder:(v){
  final products=rows(v[0]).where((p)=>p['kind']=='part').toList(),suppliers=rows(v[1]);
  return BodyList(children:[Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const SectionTitle('Retur ke Pemasok',subtitle:'Pengurangan stok cabang dengan alasan retur'),gap(10),
   labeled('Pemasok',DropdownButtonFormField<int>(value:supplier,isExpanded:true,items:suppliers.map((s)=>DropdownMenuItem(value:intVal(s['id']),child:Text(txt(s['name'])))).toList(),onChanged:busy?null:(i)=>setState(()=>supplier=i))),
   labeled('Barang',DropdownButtonFormField<int>(value:product,isExpanded:true,items:products.map((p)=>DropdownMenuItem(value:intVal(p['id']),child:Text(txt(p['item_name']),overflow:TextOverflow.ellipsis))).toList(),onChanged:busy?null:(i)=>setState(()=>product=i))),
   labeled('Jumlah Retur',TextField(controller:qty,enabled:!busy,keyboardType:TextInputType.number)),
   labeled('No Referensi / Surat Jalan',TextField(controller:ref,enabled:!busy)),
   labeled('Alasan Return',TextField(controller:reason,enabled:!busy,maxLines:3)),
   if(error!=null)...[gap(),Text(error!,style:const TextStyle(color:red))],gap(16),
   FilledButton.icon(onPressed:busy?null:submit,icon:const Icon(Icons.save_outlined),label:Text(busy?'Menyimpan...':'Simpan Retur'))
  ]))]);
 }));
}
