import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const Addexpense());
}

class ExpenseApp extends StatelessWidget{
  const ExpenseApp({super.key});

  @override
  Widget build(BuildContext context){
    return MaterialApp(home:const EHome());
  }
}
class EHome extends StatelessWidget{
  const EHome({super.key});

  @override
  Widget build(BuildContext context){
    return Scaffold(appBar:AppBar(title: Text("Expense Tracker")),
    body: Column(children:[Cart(it1:"1.Pencil",it2:"2.Rubber",it3:"3.Sharpner",amt:150),
    Cart(it1:"1.Pipe",it2:"2.Tape",it3:"3.Glue",amt:720),Cart(it1:"1.ram",it2:"2.viswa",it3:"3.danie",amt:720)]), 
    );
  }
}

class Cart extends StatelessWidget {
  final String it1;
  final String it2;
  final String it3;
  final double amt;
  const Cart({
    required this.it1,required this.it2,required this.it3,required this.amt,super.key
    });

  @override
  Widget build(BuildContext context) {
    return Card
    (
      color:const Color.fromARGB(255, 54, 84, 136),
      margin: EdgeInsets.symmetric(vertical: 10,horizontal: 30),
      elevation:5,
      child: Padding(padding: EdgeInsets.all(10),child: Row
      (
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment:CrossAxisAlignment.start,
      children: [
      Column(
        mainAxisSize: MainAxisSize.min,
      children:[Text("Total amount :",style: TextStyle(fontSize: 16,fontWeight: FontWeight.bold,color:Colors.red,fontStyle: FontStyle.italic)),
      SizedBox(height:10),  
      Text(it1),SizedBox(height:5),
      Text(it2),SizedBox(height:5),
      Text(it3)]),
    
      Container(
        child:Text("\$ ${amt.toStringAsFixed(2)}" , style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold,fontSize: 16),),
        decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent),
        borderRadius: BorderRadius.circular(5.0)),
        padding: EdgeInsets.all(5.0),
      ),
    
      ],
    ),
    ) 
    );
  }
}

class Addexpense extends StatelessWidget{
  const Addexpense({super.key});
  @override
  Widget build(BuildContext context){
    return Scaffold(
      appBar:AppBar(title:Text("Expense summary")),
      body: Form(child:Column(children: 
      [TextFormField(decoration:InputDecoration(labelText:"product")),
      TextFormField(keyboardType:TextInputType.number,decoration:InputDecoration(labelText:"amount")),
      ]
        
      ),),
    );
  }
}

