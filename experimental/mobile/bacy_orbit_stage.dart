import 'dart:math' as math;
import 'package:flutter/material.dart';

class BacyOrbitStage extends StatefulWidget {
  const BacyOrbitStage({super.key,this.active=false,this.energy=0});
  final bool active;
  final double energy;
  @override
  State<BacyOrbitStage> createState()=>_BacyOrbitStageState();
}

class _BacyOrbitStageState extends State<BacyOrbitStage> with SingleTickerProviderStateMixin {
  late final AnimationController _time=AnimationController(vsync:this,duration:const Duration(seconds:12));
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    if(MediaQuery.disableAnimationsOf(context)){_time.stop();}
    else if(!_time.isAnimating){_time.repeat();}
  }
  @override
  void dispose(){_time.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>RepaintBoundary(child:AnimatedBuilder(
    animation:_time,builder:(context,_)=>CustomPaint(
      painter:_OrbitPainter(_time.value,widget.active,widget.energy),size:const Size.square(330)),
  ));
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter(this.time,this.active,this.energy);
  final double time,energy;
  final bool active;
  @override
  void paint(Canvas canvas,Size size){
    final r=math.min(size.width,size.height)*.40;
    final t=time*math.pi*2;
    final ctr=Offset(size.width*.5,size.height*.51+math.sin(t)*r*.04);
    final wave=(active?energy.clamp(0,1).toDouble():0.0);
    final ink=Paint()..isAntiAlias=true;
    final field=Rect.fromCircle(center:ctr,radius:r*1.15);
    ink.shader=const RadialGradient(colors:[Color(0x50345DAD),Color(0x00040D21)],stops:[0,1]).createShader(field);
    canvas.drawRect(field,ink);
    ink.shader=null;ink.style=PaintingStyle.stroke;
    for(var ring=0;ring<3;ring++){
      final a=r*(.68+ring*.17);
      canvas.save();
      canvas.translate(ctr.dx,ctr.dy);
      canvas.rotate(-.52+ring*.42+math.sin(t+ring)*.08);
      final bounds=Rect.fromCenter(center:Offset.zero,width:a*2,height:a*1.31);
      ink.color=Color.lerp(const Color(0x597A9EFC),const Color(0xB9A4E7FF),wave)!;
      ink.strokeWidth=1;
      canvas.drawOval(bounds,ink);
      final theta=t+ring*2.09;
      final pt=Offset(a*math.cos(theta),a*.655*math.sin(theta));
      ink.style=PaintingStyle.fill;ink.color=ring==1?const Color(0xFFFFD495):const Color(0xFFA6E9FF);
      canvas.drawCircle(pt,2.1+ring*.35,ink);
      ink.style=PaintingStyle.stroke;
      canvas.restore();
    }
    // A slim angled ribbon, drawn as fine woven filaments rather than a looping GIF.
    for(var i=0;i<19;i++){
      final path=Path();
      final d=(i-9)/19;
      for(var j=0;j<=52;j++){
        final u=j/52;
        final x=ctr.dx+r*(u*1.82-.91);
        final y=ctr.dy+r*(.32-.62*u+math.sin(u*5.8+t)*.18+d*math.sin(math.pi*u)*.30);
        if(j==0){path.moveTo(x,y);}else{path.lineTo(x,y);}
      }
      ink.strokeWidth=.75;ink.color=Color.lerp(const Color(0x5A755DCC),const Color(0x7BA9CBFF),i/18)!;
      canvas.drawPath(path,ink);
    }
    final globe=r*(.26+wave*.07);
    final p=ctr+Offset(math.cos(t)*r*.025,-r*.08);
    final bounds=Rect.fromCircle(center:p,radius:globe);
    ink.style=PaintingStyle.fill;
    ink.shader=RadialGradient(center:Alignment(-.32+math.sin(t)*.17,-.50),radius:.87,
      colors:const [Color(0xFFCFE5FF),Color(0xFF476492),Color(0xFF182640),Color(0xFF07101B)],
      stops:const [0,.19,.51,1]).createShader(bounds);
    canvas.drawCircle(p,globe,ink);
    ink.shader=null;
    ink.style=PaintingStyle.stroke;ink.strokeWidth=1.2;ink.color=const Color(0xB995CDFF);
    canvas.drawArc(bounds.deflate(1.7),.35,1.9,false,ink);
  }
  @override
  bool shouldRepaint(_OrbitPainter old)=>old.time!=time||old.active!=active||old.energy!=energy;
}
