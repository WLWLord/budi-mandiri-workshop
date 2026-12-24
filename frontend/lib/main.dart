import 'package:flutter/material.dart';
import 'api.dart';
import 'widgets.dart';
import 'pages.dart';
void main()=>runApp(const WorkshopApp());
class WorkshopApp extends StatelessWidget {
 const WorkshopApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(
  title:'BM Workshop',debugShowCheckedModeBanner:false,
  theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:navy,primary:navy),scaffoldBackgroundColor:pageBg,
    textTheme:const TextTheme(bodyMedium:TextStyle(fontSize:13),bodySmall:TextStyle(fontSize:11,color:muted)),
    inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xfff0f2f4),contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:13),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(10),borderSide:BorderSide.none),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(10),borderSide:const BorderSide(color:navy,width:1.3))),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(backgroundColor:navy,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14))),
    appBarTheme:const AppBarTheme(backgroundColor:navy,foregroundColor:Colors.white,elevation:0,centerTitle:false)),
  home:const AuthGate());
}
class AuthGate extends StatefulWidget {const AuthGate({super.key});@override State<AuthGate> createState()=>_AuthGateState();}
class _AuthGateState extends State<AuthGate>{
 Json? user; bool loading=true;String? connectionError;
 @override void initState(){super.initState();check();}
 Future<void> check() async {
  setState((){loading=true;connectionError=null;});
  try {final u=jsonMap(await api.get('me'));if(mounted)setState(()=>user=u);}
  on ApiException catch(e){if(mounted)setState((){user=null;if(e.status!=401)connectionError=e.message;});}
  catch(e){if(mounted)setState(()=>connectionError='Tidak dapat menghubungi API.');}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override Widget build(BuildContext context){
  if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));
  if(connectionError!=null)return Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off,size:48,color:muted),gap(10),Text(connectionError!),gap(),FilledButton(onPressed:check,child:const Text('Coba lagi'))])));
  return user==null?LoginPage(onLogin:(u)=>setState(()=>user=u)):Shell(user:user!,onLogout:()=>setState(()=>user=null));
 }
}
class LoginPage extends StatefulWidget{
 const LoginPage({super.key,required this.onLogin});final ValueChanged<Json> onLogin;
 @override State<LoginPage> createState()=>_LoginPageState();
}
class _LoginPageState extends State<LoginPage>{
 final username=TextEditingController(),password=TextEditingController(); bool busy=false,hidden=true;String? error;
 @override void dispose(){username.dispose();password.dispose();super.dispose();}
 Future<void> login()async{
  if(busy)return;setState((){busy=true;error=null;});
  try{final u=jsonMap(await api.post('login',{'username':username.text.trim(),'password':password.text}));if(mounted)widget.onLogin(u);}
  catch(e){if(mounted)setState(()=>error=e.toString());}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(body:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Container(color:navy,padding:const EdgeInsets.all(24),child:Column(children:[const BMLogo(size:70),gap(16),const Text('Budi Mandiri Workshop',style:TextStyle(fontSize:23,color:Colors.white,fontWeight:FontWeight.bold)),gap(5),const Text('Sistem Operasional Bengkel',style:TextStyle(color:Colors.white70))])),
  Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const Text('Masuk ke aplikasi',style:TextStyle(fontWeight:FontWeight.w700,fontSize:19)),gap(6),const Text('Cabang dipilih otomatis berdasarkan akun.',style:TextStyle(color:muted)),gap(20),
    TextField(controller:username,autofillHints:const [AutofillHints.username],decoration:const InputDecoration(labelText:'Username',prefixIcon:Icon(Icons.person_outline))),
    gap(),TextField(controller:password,obscureText:hidden,autofillHints:const [AutofillHints.password],onSubmitted:(_)=>login(),decoration:InputDecoration(labelText:'Password',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hidden=!hidden),icon:Icon(hidden?Icons.visibility_off:Icons.visibility)))),
    if(error!=null)...[gap(10),Text(error!,style:const TextStyle(color:red))],gap(20),FilledButton(onPressed:busy?null:login,child:busy?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Text('Masuk')),
    gap(10),const Text('Lingkungan uji coba Capstone',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:muted))
  ]))
 ])))));
}
class Shell extends StatefulWidget {
 const Shell({super.key,required this.user,required this.onLogout});final Json user;final VoidCallback onLogout;
 @override State<Shell> createState()=>_ShellState();
}
class _ShellState extends State<Shell>{
 int tab=0,version=0;late String branch; bool get owner=>widget.user['role']=='owner';
 final titles=['Beranda','Sales Kasir','Stok Budi Mandiri','Daftar Harga Jual','Lainnya'];
 @override void initState(){super.initState();branch=owner?'all':txt(widget.user['branch'],'BM1');}
 void update(){setState(()=>version++);}
 void select(int v){setState((){tab=v;version++;});}
 Future<void> push(Widget page)async{await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>page));if(mounted)update();}
 Future<void> logout()async{try{await api.post('logout',{});if(mounted)widget.onLogout();}catch(e){if(mounted)toast(context,e.toString());}}
 @override Widget build(BuildContext context){
  final branchLabel=branch=='all'?'Semua':branch;
  final name=txt(widget.user['name'],'Admin');
  final screen=KeyedSubtree(key:ValueKey('$tab-$version-$branch'),child:switch(tab){
   0=>HomePage(branch:branch,owner:owner,onTab:select,onOpen:push),
   1=>SalesPage(branch:branch,owner:owner,onOpen:push),
   2=>InventoryPage(branch:branch,owner:owner,onOpen:push),
   3=>const PricePage(),
   _=>MorePage(user:widget.user,branch:branch,onOpen:push,onLogout:logout)
  });
  return Scaffold(appBar:PreferredSize(preferredSize:const Size.fromHeight(70),child:SafeArea(bottom:false,child:Container(color:navy,padding:const EdgeInsets.symmetric(horizontal:14,vertical:8),child:Row(children:[
   const BMLogo(size:37),const SizedBox(width:8),if(MediaQuery.sizeOf(context).width>440)const Text('BM Workshop',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w700)),const SizedBox(width:10),
   Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Halo, $name',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w600)),Text(dateLabel(dateKey(jakartaNow()))+' • '+titles[tab],maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white70,fontSize:10))])),
   if(owner)PopupMenuButton<String>(tooltip:'Pilih Cabang',onSelected:(v)=>setState((){branch=v;version++;}),itemBuilder:(_)=>['all','BM1','BM2','BM3'].map((b)=>PopupMenuItem(value:b,child:Text(b=='all'?'Semua':b))).toList(),child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:6),decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(18)),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(branchLabel,style:const TextStyle(color:Colors.white,fontSize:11)),const Icon(Icons.expand_more,color:Colors.white,size:15)])))
   else Container(padding:const EdgeInsets.all(6),decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(12)),child:Text(branchLabel,style:const TextStyle(color:Colors.white,fontSize:11))),
   IconButton(onPressed:update,tooltip:'Sinkronisasi Data',icon:const Icon(Icons.sync,color:Colors.white,size:21)),
   GestureDetector(onTap:()=>select(4),child:const CircleAvatar(radius:14,backgroundColor:deepNavy,child:Icon(Icons.person_outline,color:Colors.white,size:17)))
  ])))),
  body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:850),child:screen)),
  bottomNavigationBar:NavigationBar(height:64,backgroundColor:Colors.white,indicatorColor:paleBlue,selectedIndex:tab,onDestinationSelected:select,labelBehavior:NavigationDestinationLabelBehavior.alwaysShow,destinations:const [
    NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home,color:navy),label:'Beranda'),
    NavigationDestination(icon:Icon(Icons.point_of_sale),label:'Sales'),
    NavigationDestination(icon:Icon(Icons.inventory_2_outlined),selectedIcon:Icon(Icons.inventory_2,color:navy),label:'Stok'),
    NavigationDestination(icon:Icon(Icons.sell_outlined),selectedIcon:Icon(Icons.sell,color:navy),label:'Harga'),
    NavigationDestination(icon:Icon(Icons.grid_view_outlined),selectedIcon:Icon(Icons.grid_view,color:navy),label:'Lainnya')
  ]));
 }
}
