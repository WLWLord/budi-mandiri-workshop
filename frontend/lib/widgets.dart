import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
const navy=Color(0xff253e89),deepNavy=Color(0xff09285e),pageBg=Color(0xfff4f6f8),paleBlue=Color(0xffe9edff);
const green=Color(0xff08783a),paleGreen=Color(0xffd9fae2),red=Color(0xffb91e29),paleRed=Color(0xfffce4e4);
const orange=Color(0xffa9631b),paleOrange=Color(0xffffe8d4),muted=Color(0xff68717d);
Widget gap([double h=12])=>SizedBox(height:h);
class BMLogo extends StatelessWidget {
 const BMLogo({super.key,this.size=42});final double size;
 @override Widget build(BuildContext context)=>Container(width:size,height:size,alignment:Alignment.center,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(10)),child:Text('BM',style:TextStyle(color:navy,fontWeight:FontWeight.w900,fontSize:size*.4,letterSpacing:-1)));
}
class Panel extends StatelessWidget{
 const Panel({super.key,required this.child,this.padding=const EdgeInsets.all(14),this.color=Colors.white});final Widget child;final EdgeInsetsGeometry padding;final Color color;
 @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:padding,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xffe9ebef)),boxShadow:const [BoxShadow(color:Color(0x07000000),offset:Offset(0,2),blurRadius:5)]),child:child);
}
class Tag extends StatelessWidget {
 const Tag(this.text,{super.key,this.bg=paleBlue,this.fg=navy,this.icon});final String text;final Color bg,fg;final IconData? icon;
 @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(18)),child:Row(mainAxisSize:MainAxisSize.min,children:[if(icon!=null)...[Icon(icon,size:12,color:fg),const SizedBox(width:4)],Text(text,style:TextStyle(fontSize:10,color:fg,fontWeight:FontWeight.w600))]));
}
class SquareIcon extends StatelessWidget{
 const SquareIcon(this.icon,{super.key,this.bg=paleBlue,this.color=navy,this.size=38});final IconData icon;final Color bg,color;final double size;
 @override Widget build(BuildContext context)=>Container(width:size,height:size,decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(10)),alignment:Alignment.center,child:Icon(icon,color:color,size:size*.48));
}
class SectionTitle extends StatelessWidget{
 const SectionTitle(this.title,{super.key,this.trailing,this.subtitle});final String title;final Widget? trailing;final String? subtitle;
 @override Widget build(BuildContext context)=>Row(crossAxisAlignment:CrossAxisAlignment.center,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,letterSpacing:-.5)),if(subtitle!=null)Text(subtitle!,style:const TextStyle(color:muted,fontSize:11))])),if(trailing!=null)trailing!]);
}
class Load<T> extends StatelessWidget{
 const Load({super.key,required this.future,required this.builder,this.reload});final Future<T> future;final Widget Function(T) builder;final VoidCallback? reload;
 @override Widget build(BuildContext context)=>FutureBuilder<T>(future:future,builder:(c,s){
  if(s.connectionState!=ConnectionState.done)return const Padding(padding:EdgeInsets.all(36),child:Center(child:CircularProgressIndicator()));
  if(s.hasError)return Padding(padding:const EdgeInsets.all(16),child:Panel(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.error_outline,color:red),gap(8),Text(s.error.toString(),textAlign:TextAlign.center),if(reload!=null)TextButton(onPressed:reload,child:const Text('Coba lagi'))])));
  if(!s.hasData)return const Center(child:Text('Data tidak tersedia'));
  return builder(s.data as T);
 });
}
class EmptyState extends StatelessWidget{const EmptyState(this.text,{super.key});final String text;
 @override Widget build(BuildContext context)=>Panel(child:Column(children:[const Icon(Icons.inbox_outlined,size:32,color:muted),gap(8),Text(text,style:const TextStyle(color:muted))]));
}
void toast(BuildContext c,String s)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s),behavior:SnackBarBehavior.floating));
Future<void> openPDF(BuildContext c,String path,Map<String,String> params) async {
 try{if(!await launchUrl(api.url(path,params),webOnlyWindowName:'_blank') && c.mounted)toast(c,'Tidak dapat membuka PDF.');}catch(e){if(c.mounted)toast(c,e.toString());}
}
class BodyList extends StatelessWidget{const BodyList({super.key,required this.children});final List<Widget> children;
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.fromLTRB(16,12,16,24),children:children);}
class AmountTile extends StatelessWidget{
 const AmountTile(this.label,this.value,this.bg,this.fg,{super.key});final String label,value;final Color bg,fg;
 @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(10)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:TextStyle(fontSize:11,color:fg)),gap(4),Text(value,style:TextStyle(fontWeight:FontWeight.w800,color:fg,fontSize:15))]));
}
class QtyTile extends StatelessWidget{
 const QtyTile(this.label,this.value,this.icon,this.bg,this.fg,{super.key});final String label;final dynamic value;final IconData icon;final Color bg,fg;
 @override Widget build(BuildContext context)=>Expanded(child:Panel(padding:const EdgeInsets.symmetric(vertical:9,horizontal:3),child:Column(children:[SquareIcon(icon,bg:bg,color:fg,size:32),gap(5),Text(intVal(value).toString(),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:19)),Text(label,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10,color:muted))])));
}
class SearchBox extends StatelessWidget{const SearchBox({super.key,required this.hint,required this.onChanged});final String hint;final ValueChanged<String> onChanged;
 @override Widget build(BuildContext context)=>TextField(onChanged:onChanged,decoration:InputDecoration(hintText:hint,prefixIcon:const Icon(Icons.search),fillColor:Colors.white));}
class FilterStrip extends StatelessWidget{
 const FilterStrip({super.key,required this.options,required this.selected,required this.onSelect});final List<String> options;final String selected;final ValueChanged<String> onSelect;
 @override Widget build(BuildContext context)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:options.map((e)=>Padding(padding:const EdgeInsets.only(right:6),child:ChoiceChip(showCheckmark:false,label:Text(e,style:TextStyle(color:e==selected?Colors.white:muted,fontSize:11,fontWeight:FontWeight.w600)),selectedColor:navy,backgroundColor:Colors.white,side:BorderSide.none,selected:e==selected,onSelected:(_)=>onSelect(e)))).toList()));
}
class DetailScaffold extends StatelessWidget{
 const DetailScaffold({super.key,required this.title,required this.child,this.actions,this.bottom});final String title;final Widget child;final List<Widget>? actions;final Widget? bottom;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w700)),actions:actions),body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:800),child:child)),bottomNavigationBar:bottom);
}
Widget labeled(String label,Widget child)=>Padding(padding:const EdgeInsets.only(top:9,bottom:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontWeight:FontWeight.w600,fontSize:12)),gap(5),child]));
